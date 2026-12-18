// NetREPL server in-process: TCP on native,
// non-blocking, polled once per engine frame. Never blocks; eval
// failures reply from the engine's captured lastError.
//
// Two wire dialects, auto-detected per connection from the first bytes:
//
// - Line protocol (netcat/telnet debugging): `form + \n` in, one line
//   out — "= result" or "E error".
// - Spork netrepl framing (Conjure's janet-netrepl client): a 4-byte
//   little-endian length + payload (spork msg.janet). Per eval cycle
//   the client sends [0xFF code, 0xFE "source path", code] and reads
//   chunks FIFO against its callback queue; the eval callback binds to
//   the 4th chunk of a cycle, so the server replies per cycle exactly
//   like spork's server does: [0xFF reply, "" flush, prompt, RESULT,
//   prompt] where RESULT = captured print output + the pretty-printed
//   value (that merge is what makes `(doc ...)` reach Conjure).
//
// Implemented over raw Linux syscalls: std networking moved behind the
// std.Io surface, which the engine does not carry; Linux is the primary
// platform (architecture.md) and web gets the WebSocket bridge in step
// 9. Builds without the server code entirely when features.netrepl is
// off (game releases; the engine repo builds are dev builds).
const std = @import("std");
const j = @import("janet_h.zig");
const eng = @import("engine.zig");

// 9365 = spork netrepl / Conjure's client default, so :ConjureConnect
// binds with zero config.
pub const default_port: u16 = 9365;

const is_web = @import("builtin").cpu.arch.isWasm();

// Off the 9365 default: a stray listener there (stale crashed test
// binary, human's own server) must fail these tests loudly, not skip
// them silently.
const test_port: u16 = 9366;

pub const Server = if (is_web) WasmServer else LinuxServer;

// Wasm carries only this stub: engine boot starts the server on native
// alone, so the Linux code below is never analyzed there.
pub const WasmServer = struct {
    pub const Error = error{Unsupported};

    pub fn start(_: std.mem.Allocator, _: u16) Error!WasmServer {
        return error.Unsupported;
    }
    pub fn deinit(_: *WasmServer) void {}
    pub fn poll(_: *WasmServer, _: anytype) void {}
};

pub const LinuxServer = struct {
    const linux = std.os.linux;
    const Self = @This();

    const sockaddr_in = extern struct {
        family: u16 = linux.AF.INET,
        port: u16,
        addr: u32,
        zero: [8]u8 = @splat(0),
    };

    // Guard against corrupt length prefixes from foreign clients.
    const max_frame: usize = 8 * 1024 * 1024;

    pub const Conn = struct {
        fd: i32,
        buf: std.ArrayListUnmanaged(u8) = .empty,
        output: std.ArrayListUnmanaged(u8) = .empty,
        read_closed: bool = false,
        failed: bool = false,

        // Dialect: still undecided until the first bytes decide. Text
        // lines cannot look like spork frames (their byte 1..3 are
        // ASCII, a frame's are zero).
        framed: ?bool = null,
        // Framed mode: the first bare payload is the client name
        // (spork step 1); later bare payloads are code.
        named: bool = false,

        fn deinit(self: *Conn, allocator: std.mem.Allocator) void {
            _ = linux.close(self.fd);
            self.buf.deinit(allocator);
            self.output.deinit(allocator);
        }
    };

    alloc: std.mem.Allocator,
    fd: i32,
    conns: std.ArrayListUnmanaged(Conn) = .empty,

    fn errOf(rc: usize) bool {
        return @as(isize, @bitCast(rc)) < 0;
    }

    pub fn start(alloc: std.mem.Allocator, port: u16) !Self {
        const fd_result = linux.socket(linux.AF.INET, linux.SOCK.STREAM | linux.SOCK.NONBLOCK, linux.IPPROTO.TCP);
        if (errOf(fd_result)) return error.SocketFailed;
        const fd: i32 = @intCast(fd_result);
        errdefer _ = linux.close(fd);
        // Rebind while old connections sit in TIME_WAIT.
        _ = linux.setsockopt(fd, linux.SOL.SOCKET, linux.SO.REUSEADDR, @ptrCast(&@as(c_int, 1)), 4);
        const sa = sockaddr_in{ .port = @byteSwap(port), .addr = 0x0100007f };
        if (errOf(linux.bind(fd, @ptrCast(&sa), @sizeOf(sockaddr_in)))) return error.BindFailed;
        if (errOf(linux.listen(fd, 8))) return error.ListenFailed;
        return .{ .alloc = alloc, .fd = fd };
    }

    pub fn deinit(self: *Self) void {
        for (self.conns.items) |*c| c.deinit(self.alloc);
        self.conns.deinit(self.alloc);
        _ = linux.close(self.fd);
    }

    // One per-frame poll: accept, drain readable bytes, process
    // complete lines / frames.
    pub fn poll(self: *Self, e: eng.Engine) void {
        self.accept();
        var i: usize = 0;
        while (i < self.conns.items.len) {
            const c = &self.conns.items[i];
            if (!c.read_closed) self.read(c);
            if (c.framed == null) c.framed = detectDialect(c.buf.items);
            if (!c.failed) {
                if (c.framed) |framed| {
                    if (framed) self.drainFramed(e, c) else self.drainLines(e, c);
                }
            }
            if (!c.failed) flush(c);
            if (c.failed or (c.read_closed and c.output.items.len == 0)) {
                c.deinit(self.alloc);
                _ = self.conns.swapRemove(i);
                continue;
            }
            i += 1;
        }
    }

    fn read(self: *Self, c: *Conn) void {
        var chunk: [4096]u8 = undefined;
        while (true) {
            const rc = linux.read(c.fd, &chunk, chunk.len);
            switch (linux.errno(rc)) {
                .INTR => continue,
                .AGAIN => return,
                .SUCCESS => {
                    if (rc == 0) {
                        c.read_closed = true;
                    } else {
                        c.buf.appendSlice(self.alloc, chunk[0..rc]) catch {
                            c.failed = true;
                        };
                    }
                },
                else => c.failed = true,
            }
            return;
        }
    }

    fn consume(buffer: *std.ArrayListUnmanaged(u8), count: usize) void {
        const tail = buffer.items[count..];
        @memmove(buffer.items[0..tail.len], tail);
        buffer.shrinkRetainingCapacity(tail.len);
    }

    // Framed iff the first four bytes are a sane spork length prefix:
    // bytes 1..3 of the length word are zero (ASCII never is) and the
    // low byte is a positive, plausible length. A newline before four
    // bytes decides for the line dialect; fewer than four bytes without
    // a newline stay undecided.
    fn detectDialect(b: []const u8) ?bool {
        if (std.mem.indexOfScalar(u8, b[0..@min(b.len, 4)], '\n') != null) return false;
        if (b.len < 4) return null;
        const plen: u32 = @as(u32, b[0]) | (@as(u32, b[1]) << 8) |
            (@as(u32, b[2]) << 16) | (@as(u32, b[3]) << 24);
        return b[1] == 0 and b[2] == 0 and b[3] == 0 and
            plen > 0 and plen <= max_frame;
    }

    fn accept(self: *Self) void {
        while (true) {
            const rc = linux.accept4(self.fd, null, null, linux.SOCK.NONBLOCK);
            if (@as(isize, @bitCast(rc)) < 0) return;

            self.conns.append(self.alloc, .{ .fd = @intCast(rc) }) catch {
                _ = linux.close(@intCast(rc));
                return;
            };
        }
    }

    // --- line mode (netcat) ---

    fn drainLines(self: *Self, e: eng.Engine, c: *Conn) void {
        while (!c.failed) {
            const nl = std.mem.indexOfScalar(u8, c.buf.items, '\n') orelse break;
            var line_buf: [1025]u8 = undefined;
            if (nl < line_buf.len) {
                const line = std.mem.trim(u8, c.buf.items[0..nl], " \r\t");
                @memcpy(line_buf[0..line.len], line);
                line_buf[line.len] = 0;
                self.evalLine(e, c, line_buf[0..line.len :0]);
            } else {
                self.queueReply(c, "E form too long (max 1024 bytes)\n");
            }
            consume(&c.buf, nl + 1);
        }
        if (c.buf.items.len > max_frame) c.failed = true;
    }

    fn evalLine(self: *Self, e: eng.Engine, c: *Conn, line: [:0]const u8) void {
        if (line.len == 0) return;
        var reply: [560]u8 = undefined;
        const result = e.eval(line) catch {
            const last = eng.lastError() orelse "unknown error";
            reply[0] = 'E';
            reply[1] = ' ';
            const n = @min(last.len, reply.len - 3);
            @memcpy(reply[2 .. 2 + n], last[0..n]);
            reply[2 + n] = '\n';
            self.queueReply(c, reply[0 .. 3 + n]);
            return;
        };
        // Janet's own pretty printer (what the REPL shows): structs/
        // tables print their contents instead of heap pointers.
        var b: *j.JanetBuffer = j.janet_buffer(128);
        j.janet_buffer_push_u8(b, '=');
        j.janet_buffer_push_u8(b, ' ');
        _ = j.janet_pretty(b, 4, j.JANET_PRETTY_ONELINE | j.JANET_PRETTY_NOTRUNC, result);
        j.janet_buffer_push_u8(b, '\n');
        self.queueReply(c, b.data[0..@intCast(b.count)]);
    }

    // --- spork framing (Conjure) ---

    fn drainFramed(self: *Self, e: eng.Engine, c: *Conn) void {
        while (!c.failed and c.buf.items.len >= 4) {
            const bytes = c.buf.items;
            const len = std.mem.readInt(u32, bytes[0..4], .little);
            if (len > max_frame) {
                c.failed = true;
                return;
            }
            if (bytes.len < 4 + len) return;
            self.handleFrame(e, c, bytes[4 .. 4 + len]);
            consume(&c.buf, 4 + len);
        }
    }

    // Spork netrepl protocol (netrepl.janet "NETREPL Protocol").
    // 0xFF payload: code evaluated out of band (reply chunk keeps
    // Conjure's queue aligned; its slot is decorative). 0xFE payload:
    // meta command (source path / :cancel — we do not track the parser
    // context, but the two alignment chunks its cycle expects still go
    // out). Bare payload: the client name on connect, then code.
    fn handleFrame(self: *Self, e: eng.Engine, c: *Conn, payload: []const u8) void {
        if (payload.len == 0) return;
        switch (payload[0]) {
            0xFF => {
                const code = std.mem.trim(u8, payload[1..], " \r\t\n");
                const reply = self.evalWrapped(e, code);
                defer self.alloc.free(reply);
                self.sendFrame(c, reply);
            },
            0xFE => {
                // The outbuf flush (empty here) + the next prompt: the
                // two chunks Conjure's queue expects for this cycle.
                self.sendFrame(c, "");
                self.sendFrame(c, "fbl> ");
            },
            else => {
                if (!c.named) {
                    c.named = true;
                    self.sendFrame(c, "fbl> ");
                    return;
                }
                const reply = self.evalWrapped(e, std.mem.trim(u8, payload, " \r\t\n"));
                defer self.alloc.free(reply);
                self.sendFrame(c, reply);
                self.sendFrame(c, "fbl> ");
            },
        }
    }

    // Evaluates code and renders the reply chunk: captured print
    // output + the pretty-printed result (spork merges dyn :out into
    // outbuf; same here so `(doc ...)` reaches Conjure). The code is
    // parsed and each top-level form compiled+run against the env —
    // spork REPL semantics: top-level def/var/set mutate the engine env
    // the game shares (eval() would land defs in a throwaway child env).
    // protect + compile's error struct keep failures in Janet, so
    // replies carry the message and Zig-side stderr logging stays quiet
    // (every Conjure eval sends an out-of-band 0xFF form that errors
    // here). Caller frees.
    fn evalWrapped(self: *Self, e: eng.Engine, code: []const u8) []u8 {
        if (code.len == 0) return self.alloc.dupe(u8, "") catch @panic("netrepl oom");
        const lit = self.janetStringLiteral(code);
        defer self.alloc.free(lit);
        const wrap = self.alloc.allocSentinel(u8, lit.len + 1280, 0) catch @panic("netrepl oom");
        defer self.alloc.free(wrap);
        const pieces = [_][]const u8{
            "(do (def _out @\"\") (def _env (curenv))",
            "(def _prevout (get _env :out)) (def _preverr (get _env :err))",
            "(put _env :out _out) (put _env :err _out)",
            "(var _last [true nil]) (def _p (parser/new))",
            "(parser/consume _p ",
            lit,
            ") (parser/eof _p)",
            "(def _pe (parser/error _p))",
            "(if _pe (set _last [false (string \"parse error: \" _pe)])",
            "(while (var _f (parser/produce _p))",
            // Tuning rewrite: a top-level (var sym v) / (def sym v) on an
            // already-var-bound symbol is rewritten to (set sym v) —
            // the user retunes the compiled cell the game reads.
            "(if (and (tuple? _f) (>= (length _f) 3)",
            "(or (= (get _f 0) (quote def)) (= (get _f 0) (quote var)))",
            "(symbol? (get _f 1)) (get (get _env (get _f 1)) :ref))",
            "(set _f (tuple (quote set) (get _f 1) (last _f))))",
            "(def _thunk (compile _f _env \"netrepl\"))",
            "(set _last (if (function? _thunk)",
            "(do (def _fb (fiber/new _thunk :e)) (fiber/setenv _fb _env)",
            "(def _res (resume _fb))",
            "(if (= :error (fiber/status _fb)) [false _res] [true _res]))",
            "[false (string \"compile error: \" (get _thunk :error))]))",
            "(unless (_last 0) (break))))",
            "(put _env :out _prevout) (put _env :err _preverr)",
            "[_last _out])",
        };
        var wl: usize = 0;
        for (pieces) |piece| {
            if (wl + piece.len + 1 > wrap.len) return self.alloc.dupe(u8, "out of memory") catch @panic("netrepl oom");
            @memcpy(wrap[wl..][0..piece.len], piece);
            wl += piece.len;
        }
        wrap[wl] = 0; // dostring scans for NUL

        const result = e.eval(wrap[0..wl :0]) catch {
            const last = eng.lastError() orelse "unknown error";
            return self.alloc.dupe(u8, last) catch @panic("netrepl oom");
        };
        var b: *j.JanetBuffer = j.janet_buffer(128);
        // The wrapper returns [_last, captured outbuf];
        // _last = [true value] or [false message].
        if (j.janet_checktype(result, j.JANET_TUPLE) != 0) {
            const pair = j.janet_unwrap_tuple(result);
            const head = j.janet_tuple_head(pair);
            if (head.*.length == 2 and j.janet_checktype(pair[1], j.JANET_BUFFER) != 0 and
                j.janet_checktype(pair[0], j.JANET_TUPLE) != 0)
            {
                const pb = j.janet_unwrap_buffer(pair[1]);
                if (pb.*.count > 0)
                    j.janet_buffer_push_bytes(b, pb.*.data, pb.*.count);
                const inner = j.janet_unwrap_tuple(pair[0]);
                if (j.janet_truthy(inner[0]) != 0) {
                    _ = j.janet_pretty(b, 4, j.JANET_PRETTY_ONELINE | j.JANET_PRETTY_NOTRUNC, inner[1]);
                } else {
                    const text = j.janet_to_string(inner[1]);
                    const tlen = j.janet_string_head(text).*.length;
                    j.janet_buffer_push_bytes(b, text, @intCast(tlen));
                }
                return self.alloc.dupe(u8, b.data[0..@intCast(b.count)]) catch @panic("netrepl oom");
            }
        }
        // Not the wrapper's output (foreign environment changes): plain pretty.
        _ = j.janet_pretty(b, 4, j.JANET_PRETTY_ONELINE | j.JANET_PRETTY_NOTRUNC, result);
        return self.alloc.dupe(u8, b.data[0..@intCast(b.count)]) catch @panic("netrepl oom");
    }

    // Janet-escapes code bytes into a string literal body (\xHH for
    // control bytes, so any chunk content survives the embed).
    fn janetStringLiteral(self: *Self, bytes: []const u8) []u8 {
        const buf = self.alloc.alloc(u8, 4 * bytes.len + 2) catch @panic("netrepl oom");
        var w: usize = 0;
        buf[w] = '"';
        w += 1;
        const hex = "0123456789abcdef";
        for (bytes) |b| {
            if (b == '"' or b == 0x5c) {
                buf[w] = 0x5c;
                buf[w + 1] = b;
                w += 2;
            } else if (b < 0x20 or b >= 0x7f) {
                buf[w] = 0x5c;
                buf[w + 1] = 'x';
                buf[w + 2] = hex[b >> 4];
                buf[w + 3] = hex[b & 15];
                w += 4;
            } else {
                buf[w] = b;
                w += 1;
            }
        }
        buf[w] = '"';
        return buf[0 .. w + 1];
    }

    // --- low-level IO ---

    fn sendFrame(self: *Self, c: *Conn, payload: []const u8) void {
        if (payload.len > max_frame) {
            c.failed = true;
            return;
        }
        var header: [4]u8 = undefined;
        std.mem.writeInt(u32, &header, @intCast(payload.len), .little);
        self.queueReply(c, &header);
        self.queueReply(c, payload);
    }

    fn queueReply(self: *Self, c: *Conn, bytes: []const u8) void {
        if (c.failed) return;
        if (bytes.len > 2 * max_frame - c.output.items.len) {
            c.failed = true;
            return;
        }
        c.output.appendSlice(self.alloc, bytes) catch {
            c.failed = true;
        };
    }

    fn flush(c: *Conn) void {
        var sent: usize = 0;
        while (sent < c.output.items.len) {
            const bytes = c.output.items[sent..];
            const rc = linux.sendto(c.fd, bytes.ptr, bytes.len, linux.MSG.NOSIGNAL, null, 0);
            switch (linux.errno(rc)) {
                .INTR => continue,
                .AGAIN => break,
                .SUCCESS => {
                    if (rc == 0) break;
                    sent += rc;
                },
                else => {
                    c.failed = true;
                    break;
                },
            }
        }
        if (sent > 0) consume(&c.output, sent);
    }
};

test "netrepl keeps pending replies across nonblocking writes" {
    if (is_web) return error.SkipZigTest;
    const linux = LinuxServer.linux;
    var fds: [2]i32 = undefined;
    try std.testing.expectEqual(linux.E.SUCCESS, linux.errno(linux.socketpair(linux.AF.UNIX, linux.SOCK.STREAM | linux.SOCK.NONBLOCK, 0, &fds)));
    defer _ = linux.close(fds[1]);
    var conn: LinuxServer.Conn = .{ .fd = fds[0] };
    defer conn.deinit(std.testing.allocator);
    const line = "A reply stays in order across writes.\n";
    const reply = comptime blk: {
        @setEvalBranchQuota(20000);
        var buf: [line.len * 4096]u8 = undefined;
        for (0..4096) |i| @memcpy(buf[i * line.len ..][0..line.len], line);
        break :blk buf;
    };
    const send_buffer: c_int = 4096;
    try std.testing.expectEqual(linux.E.SUCCESS, linux.errno(linux.setsockopt(fds[0], linux.SOL.SOCKET, linux.SO.SNDBUF, @ptrCast(&send_buffer), @sizeOf(c_int))));
    try conn.output.appendSlice(std.testing.allocator, reply[0..]);
    LinuxServer.flush(&conn);
    try std.testing.expect(conn.output.items.len > 0);
    var received: usize = 0;
    var buf: [8192]u8 = undefined;
    while (received < reply.len) {
        const n = linux.read(fds[1], &buf, buf.len);
        try std.testing.expect(linux.errno(n) == .SUCCESS and n > 0);
        try std.testing.expectEqualSlices(u8, reply[received..][0..n], buf[0..n]);
        received += n;
        LinuxServer.flush(&conn);
    }
    try std.testing.expectEqual(@as(usize, 0), conn.output.items.len);
}

test "netrepl line round-trip: connect, eval, error, result" {
    if (is_web) return error.SkipZigTest;
    const engine = try eng.Engine.boot(.{ .repl_port = test_port });
    defer engine.shutdown();
    const srv = engine.repl orelse return error.SkipZigTest;
    const linux = LinuxServer.linux;

    const cfd = connectDefault();
    try std.testing.expect(cfd >= 0);

    var buf: [256]u8 = undefined;
    var got: usize = 0;

    // Result path.
    _ = linux.write(cfd, "(+ 40 2)\n".ptr, 9);
    var polls: usize = 0;
    while (got == 0 and polls < 2_000) : (polls += 1) {
        srv.poll(engine);
        const rc = linux.read(cfd, &buf, buf.len);
        if (@as(isize, @bitCast(rc)) > 0) got = @intCast(rc);
    }
    try std.testing.expect(got > 0);
    try std.testing.expect(buf[0] == '=');
    try std.testing.expect(std.mem.indexOf(u8, buf[0..got], "42") != null);

    // Error path: E + the captured message.
    _ = linux.write(cfd, "(error \"replboom\")\n".ptr, 19);
    got = 0;
    polls = 0;
    while (got == 0 and polls < 2_000) : (polls += 1) {
        srv.poll(engine);
        const rc = linux.read(cfd, &buf, buf.len);
        if (@as(isize, @bitCast(rc)) > 0) got = @intCast(rc);
    }
    try std.testing.expect(got > 0);
    try std.testing.expect(buf[0] == 'E');
    try std.testing.expect(std.mem.indexOf(u8, buf[0..got], "replboom") != null);

    // The connection stays usable across replies.
    _ = linux.write(cfd, "(+ 1 1)\n".ptr, 8);
    got = 0;
    polls = 0;
    while (got == 0 and polls < 2_000) : (polls += 1) {
        srv.poll(engine);
        const rc = linux.read(cfd, &buf, buf.len);
        if (@as(isize, @bitCast(rc)) > 0) got = @intCast(rc);
    }
    try std.testing.expect(got > 0);
    try std.testing.expect(std.mem.indexOf(u8, buf[0..got], "2") != null);
    _ = linux.close(cfd);
}

const linux_sys = LinuxServer.linux;

extern "c" fn nanosleep(req: *const timespec, rem: *timespec) c_int;
const timespec = struct { tv_sec: i64, tv_nsec: i64 };

fn connectDefault() i32 {
    return connectPort(test_port);
}

fn connectPort(port2: u16) i32 {
    // Non-blocking client: the poll/read loops below are bounded, and a
    // blocking read here would stall the test runner once it catches up
    // with the server.
    const cfd: i32 = @intCast(linux_sys.socket(linux_sys.AF.INET, linux_sys.SOCK.STREAM | linux_sys.SOCK.NONBLOCK, linux_sys.IPPROTO.TCP));
    // TCP_NODELAY (real clients like libuv set it): back-to-back small
    // writes otherwise stall in Nagle until the delayed ACK fires.
    const on: c_int = 1;
    _ = linux_sys.setsockopt(cfd, linux_sys.IPPROTO.TCP, 1, @ptrCast(&on), 4);
    const sa = LinuxServer.sockaddr_in{
        .port = @byteSwap(port2),
        .addr = 0x0100007f, // 127.0.0.1 network byte order
    };
    _ = linux_sys.connect(cfd, @ptrCast(&sa), @sizeOf(LinuxServer.sockaddr_in));
    return cfd;
}

// Conjure client emulation over the spork framing: the same frames in
// the same order as fnl/conjure/client/janet/netrepl.fnl, and the same
// FIFO slot-pops as fnl/conjure/remote/netrepl.fnl (a chunk pops the
// oldest slot; the eval's callback is the 4th slot of each cycle).
const Conjure = struct {
    fd: i32,
    alloc: std.mem.Allocator,
    queue: std.ArrayListUnmanaged(bool) = .empty,
    pending: std.ArrayListUnmanaged(u8) = .empty,
    // The chunk the eval callback last saw (what Conjure displays).
    last_cb: std.ArrayListUnmanaged(u8) = .empty,

    fn sendFrame(fd: i32, payload: []const u8) void {
        var header: [4]u8 = .{
            @truncate(payload.len),
            @truncate(payload.len >> 8),
            @truncate(payload.len >> 16),
            @truncate(payload.len >> 24),
        };
        _ = linux_sys.write(fd, &header, 4);
        _ = linux_sys.write(fd, payload.ptr, payload.len);
    }

    // remote/netrepl.fnl send + queue bookkeeping.
    fn send(self: *Conjure, alloc: std.mem.Allocator, payload: []const u8, eval_cb: bool, prompt: bool) void {
        self.queue.insert(alloc, 0, eval_cb) catch {};
        if (prompt) self.queue.insert(alloc, 0, false) catch {};
        sendFrame(self.fd, payload);
    }

    // client/janet/netrepl.fnl send for one eval.
    fn evalStr(self: *Conjure, alloc: std.mem.Allocator, code: []const u8) void {
        self.send(alloc, "\xFF(parser/where (dyn :parser) 1 1)", false, false);
        self.send(alloc, "\xFEsource \"/tmp/probe.janet\"", false, true);
        var buf: std.ArrayListUnmanaged(u8) = .empty;
        defer buf.deinit(alloc);
        buf.appendSlice(alloc, code) catch {};
        buf.append(alloc, '\n') catch {};
        self.send(alloc, buf.items, true, true);
    }

    // Every decoded server chunk pops the oldest slot; returns true
    // when it was the eval callback's slot (what Conjure displays).
    fn pop(self: *Conjure) bool {
        const slot = self.queue.pop() orelse false;
        return slot;
    }

    // Reads everything the server currently sends; splits into framed
    // chunks and returns the number of chunks the eval callback saw.
    fn pump(self: *Conjure, srv: *Server, e: eng.Engine, alloc: std.mem.Allocator) !usize {
        var found: usize = 0;
        var chunk: [4096]u8 = undefined;

        var polls: usize = 0;
        while (polls < 200) : (polls += 1) {
            srv.poll(e);
            const rc = linux_sys.read(self.fd, &chunk, chunk.len);
            if (rc == 0) break; // peer closed
            const sc: isize = @bitCast(rc);
            if (sc == -11) {
                // 1 ms breather; the loop's 200 polls budget ~200 ms.
                const req: timespec = .{ .tv_sec = 0, .tv_nsec = 1_000_000 };
                var rem: timespec = undefined;
                _ = nanosleep(&req, &rem);
                continue;
            }
            try self.pending.appendSlice(alloc, chunk[0..rc]);
            // Decode frames (transport decode); complete frames drain
            // from the front, the remainder stays for the next pump.
            while (self.pending.items.len >= 4) {
                const b = self.pending.items;
                const plen: usize = @as(usize, b[0]) | (@as(usize, b[1]) << 8) |
                    (@as(usize, b[2]) << 16) | (@as(usize, b[3]) << 24);
                if (self.pending.items.len < 4 + plen) break;
                const is_eval_cb = self.pop();
                const payload = self.alloc.dupe(u8, b[4 .. 4 + plen]) catch break;
                self.pending.replaceRange(alloc, 0, 4 + plen, &.{}) catch {};
                if (is_eval_cb) {
                    self.last_cb.clearRetainingCapacity();
                    self.last_cb.appendSlice(alloc, payload[0..@min(plen, 200)]) catch {};
                    found += 1;
                }
                self.alloc.free(payload);
            }
        }

        return found;
    }
};

test "netrepl framed round-trip speaks Conjure's spork protocol" {
    if (is_web) return error.SkipZigTest;
    const engine = try eng.Engine.boot(.{ .repl_port = test_port });
    defer engine.shutdown();
    const srv = engine.repl orelse return error.SkipZigTest;
    const alloc = std.testing.allocator;
    const linux = linux_sys;

    var conj = Conjure{ .fd = connectDefault(), .alloc = alloc };
    defer {
        _ = linux.close(conj.fd);
        conj.queue.deinit(alloc);
        conj.pending.deinit(alloc);
        conj.last_cb.deinit(alloc);
    }

    // Connect: client name (no callback slot bound to its prompt).
    conj.send(alloc, "Conjure", false, false);

    // One eval cycle: chunks arrive [0xFF reply, "", prompt, RESULT,
    // prompt] and the eval callback (4th slot) must bind to RESULT.
    conj.evalStr(alloc, "(+ 40 2)");
    try std.testing.expectEqual(@as(usize, 1), try conj.pump(srv, engine, alloc));

    // A second cycle must drift by nothing.
    conj.evalStr(alloc, "(+ 2 2)");
    try std.testing.expectEqual(@as(usize, 1), try conj.pump(srv, engine, alloc));
    try std.testing.expectEqualStrings("4", conj.last_cb.items);

    // Errors reach the callback as the message text.
    conj.evalStr(alloc, "(error \"replboom\")");
    try std.testing.expectEqual(@as(usize, 1), try conj.pump(srv, engine, alloc));
    try std.testing.expect(std.mem.indexOf(u8, conj.last_cb.items, "replboom") != null);

    // Printed output merges into the callback chunk ((doc x) path).
    conj.evalStr(alloc, "(print \"captured-line\")");
    try std.testing.expectEqual(@as(usize, 1), try conj.pump(srv, engine, alloc));
    try std.testing.expectEqualStrings("captured-line\nnil", conj.last_cb.items);

    // Top-level var/def from the REPL mutates the engine env the game
    // loop reads (the user's re-def/tune workflow, spork REPL
    // semantics), and re-defs replace the value.
    conj.evalStr(alloc, "(var rp-speed 10)");
    try std.testing.expectEqual(@as(usize, 1), try conj.pump(srv, engine, alloc));
    conj.evalStr(alloc, "(set rp-speed 20)");
    try std.testing.expectEqual(@as(usize, 1), try conj.pump(srv, engine, alloc));
    conj.evalStr(alloc, "rp-speed");
    try std.testing.expectEqual(@as(usize, 1), try conj.pump(srv, engine, alloc));
    try std.testing.expectEqualStrings("20", conj.last_cb.items);
    conj.evalStr(alloc, "(def rp-speed 30)");
    try std.testing.expectEqual(@as(usize, 1), try conj.pump(srv, engine, alloc));
    conj.evalStr(alloc, "rp-speed");
    try std.testing.expectEqual(@as(usize, 1), try conj.pump(srv, engine, alloc));
    try std.testing.expectEqualStrings("30", conj.last_cb.items);
    // A REPL (var sym v) on an existing var retunes it too (def/var
    // both rewrite to set against the var's :ref cell).
    conj.evalStr(alloc, "(var rp-speed 12)");
    try std.testing.expectEqual(@as(usize, 1), try conj.pump(srv, engine, alloc));
    conj.evalStr(alloc, "rp-speed");
    try std.testing.expectEqual(@as(usize, 1), try conj.pump(srv, engine, alloc));
    try std.testing.expectEqualStrings("12", conj.last_cb.items);
}
