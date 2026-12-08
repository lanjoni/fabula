// NetREPL server in-process (roadmap Phase 4 step 7): non-blocking,
// polled once per engine frame. Never blocks; eval failures reply from
// the engine's captured lastError.
//
// Transports (step 9 added the web half):
// - native: a TCP listener on 9365, one session per connection
// - web: ONE emscripten WebSocket OUT to the dev bridge
//   (tools/repl-bridge.py), which pipes editor TCP clients (Conjure,
//   netcat, spork) to the browser page byte-transparently; the engine
//   reconnects with backoff while the bridge is away and resets the
//   session per connection exactly like a native one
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
// Implemented over raw Linux syscalls on native: std networking moved
// behind the std.Io surface, which the engine does not carry. Builds
// without the server code entirely when features.netrepl is off (game
// releases; the engine repo builds are dev builds).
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

// --- shared wire protocol (both transports) ---

// Guard against corrupt length prefixes from foreign clients.
const max_frame: usize = 8 * 1024 * 1024;

// One connection's dialect + buffer state. The sender is a type with
// `send(bytes: []const u8) bool` — native writes to the connection fd,
// web emits a WebSocket binary message. Reply bytes are exactly the
// wire bytes the native TCP connection would carry, so the web bridge
// can stay byte-transparent.
const Session = struct {
    alloc: std.mem.Allocator,
    buf: std.ArrayListUnmanaged(u8) = .empty,
    // Dialect: still undecided until the first bytes decide. Text
    // lines cannot look like spork frames (their byte 1..3 are ASCII,
    // a frame's are zero).
    framed: ?bool = null,
    // Framed mode: the first bare payload is the client name (spork
    // step 1); later bare payloads are code.
    named: bool = false,
    // Protocol-level failure (OOM, corrupt stream): drop the session.
    closed: bool = false,

    fn deinit(self: *Session) void {
        self.buf.deinit(self.alloc);
    }

    // Per-connection identity resets: the web transport reuses the
    // same session struct across reconnections.
    fn reset(self: *Session) void {
        self.buf.clearRetainingCapacity();
        self.framed = null;
        self.named = false;
        self.closed = false;
    }

    fn append(self: *Session, chunk: []const u8) void {
        self.buf.appendSlice(self.alloc, chunk) catch {
            self.closed = true;
        };
    }

    // Dialect detection needs the first four bytes (or a newline);
    // shorter undecided prefixes stay buffered until the next feed.
    fn process(self: *Session, e: eng.Engine, out: anytype) void {
        if (self.framed == null) {
            if (detectDialect(self.buf.items)) |framed| self.framed = framed;
        }
        if (self.framed == null) return;
        self.closed = if (self.framed.?)
            self.drainFramed(e, out)
        else
            self.drainLines(e, out);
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

    // --- line mode (netcat) ---

    fn drainLines(self: *Session, e: eng.Engine, out: anytype) bool {
        while (std.mem.indexOfScalar(u8, self.buf.items, '\n')) |nl| {
            var line_buf: [1025]u8 = undefined;
            if (nl <= line_buf.len - 1) {
                @memcpy(line_buf[0..nl], self.buf.items[0..nl]);
                line_buf[nl] = 0; // janet_dostring scans for NUL
                const line = std.mem.trim(u8, line_buf[0..nl :0], " \r\t");
                evalLine(e, line_buf[0..line.len :0], out);
            } else {
                // Oversized form: reject instead of stalling.
                _ = out.send("E form too long (max 1024 bytes)\n");
            }
            const tail = self.alloc.dupe(u8, self.buf.items[nl + 1 ..]) catch return true;
            self.buf.clearRetainingCapacity();
            self.buf.appendSlice(self.alloc, tail) catch {};
            self.alloc.free(tail);
        }
        return false;
    }

    fn evalLine(e: eng.Engine, line: [:0]const u8, out: anytype) void {
        if (line.len == 0) return;
        var reply: [560]u8 = undefined;
        const result = e.eval(line) catch {
            const last = eng.lastError() orelse "unknown error";
            reply[0] = 'E';
            reply[1] = ' ';
            const n = @min(last.len, reply.len - 3);
            @memcpy(reply[2 .. 2 + n], last[0..n]);
            reply[2 + n] = '\n';
            _ = out.send(reply[0 .. 3 + n]);
            return;
        };
        // Janet's own pretty printer (what the REPL shows): structs/
        // tables print their contents instead of heap pointers.
        var b: *j.JanetBuffer = j.janet_buffer(128);
        j.janet_buffer_push_u8(b, '=');
        j.janet_buffer_push_u8(b, ' ');
        _ = j.janet_pretty(b, 4, j.JANET_PRETTY_ONELINE | j.JANET_PRETTY_NOTRUNC, result);
        j.janet_buffer_push_u8(b, '\n');
        _ = out.send(b.data[0..@intCast(b.count)]);
    }

    // --- spork framing (Conjure) ---

    fn drainFramed(self: *Session, e: eng.Engine, out: anytype) bool {
        while (self.buf.items.len >= 4) {
            const b = self.buf.items;
            const plen: u32 = @as(u32, b[0]) | (@as(u32, b[1]) << 8) |
                (@as(u32, b[2]) << 16) | (@as(u32, b[3]) << 24);
            if (plen > max_frame) return true; // corrupt stream: drop
            if (b.len < 4 + plen) break; // incomplete frame
            const payload = self.alloc.dupe(u8, b[4 .. 4 + plen]) catch return true;
            const tail = self.alloc.dupe(u8, b[4 + plen ..]) catch {
                self.alloc.free(payload);
                return true;
            };
            // Spork-sized payloads drain by hand: a range-free clear on
            // the live buffer leaves it un-drained.
            self.buf.clearRetainingCapacity();
            self.buf.appendSlice(self.alloc, tail) catch {};
            self.alloc.free(tail);
            self.handleFrame(e, payload, out);
            self.alloc.free(payload);
        }
        return false;
    }

    // Spork netrepl protocol (netrepl.janet "NETREPL Protocol").
    // 0xFF payload: code evaluated out of band (reply chunk keeps
    // Conjure's queue aligned; its slot is decorative). 0xFE payload:
    // meta command (source path / :cancel — we do not track the parser
    // context, but the two alignment chunks its cycle expects still go
    // out). Bare payload: the client name on connect, then code.
    fn handleFrame(self: *Session, e: eng.Engine, payload: []const u8, out: anytype) void {
        if (payload.len == 0) return;
        switch (payload[0]) {
            0xFF => {
                const code = std.mem.trim(u8, payload[1..], " \r\t\n");
                const reply = self.evalWrapped(e, code);
                defer self.alloc.free(reply);
                sendFrame(out, reply);
            },
            0xFE => {
                // The outbuf flush (empty here) + the next prompt: the
                // two chunks Conjure's queue expects for this cycle.
                sendFrame(out, "");
                sendFrame(out, "fbl> ");
            },
            else => {
                if (!self.named) {
                    self.named = true;
                    sendFrame(out, "fbl> ");
                    return;
                }
                const reply = self.evalWrapped(e, std.mem.trim(u8, payload, " \r\t\n"));
                defer self.alloc.free(reply);
                sendFrame(out, reply);
                sendFrame(out, "fbl> ");
            },
        }
    }

    // 4-byte little-endian length + payload (spork msg.janet), split
    // across two send calls like the native fd writes.
    fn sendFrame(out: anytype, payload: []const u8) void {
        var header: [4]u8 = undefined;
        header[0] = @truncate(payload.len);
        header[1] = @truncate(payload.len >> 8);
        header[2] = @truncate(payload.len >> 16);
        header[3] = @truncate(payload.len >> 24);
        _ = out.send(&header);
        _ = out.send(payload);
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
    fn evalWrapped(self: *Session, e: eng.Engine, code: []const u8) []u8 {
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
    fn janetStringLiteral(self: *Session, bytes: []const u8) []u8 {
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
};

// --- native transport: raw Linux TCP listener ---

pub const LinuxServer = struct {
    const linux = std.os.linux;
    const Self = @This();

    const sockaddr_in = extern struct {
        family: u16 = linux.AF.INET,
        port: u16,
        addr: u32,
        zero: [8]u8 = @splat(0),
    };

    pub const Conn = struct {
        fd: i32,
        session: Session,
    };

    // Reply sink for one native connection.
    const FdSender = struct {
        fd: i32,
        fn send(self: @This(), bytes: []const u8) bool {
            sendAll(self.fd, bytes);
            return true;
        }
    };

    alloc: std.mem.Allocator,
    fd: i32,
    conns: std.ArrayListUnmanaged(Conn) = .empty,

    fn errOf(rc: usize) bool {
        return @as(isize, @bitCast(rc)) < 0;
    }

    pub fn start(alloc: std.mem.Allocator, port: u16) !Self {
        const fd: i32 = @intCast(linux.socket(linux.AF.INET, linux.SOCK.STREAM | linux.SOCK.NONBLOCK, linux.IPPROTO.TCP));
        if (fd < 0) return error.SocketFailed;
        // Rebind while old connections sit in TIME_WAIT.
        _ = linux.setsockopt(fd, linux.SOL.SOCKET, linux.SO.REUSEADDR, @ptrCast(&@as(c_int, 1)), 4);
        const sa = sockaddr_in{ .port = @byteSwap(port), .addr = 0x0100007f };
        if (errOf(linux.bind(fd, @ptrCast(&sa), @sizeOf(sockaddr_in)))) return error.BindFailed;
        if (errOf(linux.listen(fd, 8))) {
            _ = linux.close(fd);
            return error.ListenFailed;
        }
        return .{ .alloc = alloc, .fd = fd };
    }

    pub fn deinit(self: *Self) void {
        for (self.conns.items) |c| {
            _ = linux.close(c.fd);
            var s = c.session;
            s.deinit();
        }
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
            var closed = false;
            var chunk: [4096]u8 = undefined;
            while (true) {
                const rc = linux.read(c.fd, &chunk, chunk.len);
                const sc: isize = @bitCast(rc);

                if (sc < 0) {
                    // -EAGAIN: no data this frame; other errors drop.
                    if (sc == -11) break;
                    closed = true;
                    break;
                }
                if (rc == 0) {
                    closed = true;
                    break;
                }
                c.session.append(chunk[0..rc]);
                if (c.session.closed) {
                    closed = true;
                    break;
                }
                // Undecided connections wait for four prefix bytes or a
                // newline; decided connections drain until EAGAIN (a
                // frame may span socket reads across polls otherwise).
                if (c.session.framed == null and c.session.buf.items.len < 4 and
                    std.mem.indexOfScalar(u8, c.session.buf.items, '\n') == null) continue;
                break;
            }
            if (!closed) {
                c.session.process(e, FdSender{ .fd = c.fd });
                closed = c.session.closed;
            }
            if (closed) {
                _ = linux.close(c.fd);
                var s = c.session;
                s.deinit();
                _ = self.conns.swapRemove(i);
                continue;
            }
            i += 1;
        }
    }

    fn accept(self: *Self) void {
        while (true) {
            const rc = linux.accept4(self.fd, null, null, linux.SOCK.NONBLOCK);
            if (@as(isize, @bitCast(rc)) < 0) return;

            self.conns.append(self.alloc, .{ .fd = @intCast(rc), .session = .{ .alloc = self.alloc } }) catch {
                _ = linux.close(@intCast(rc));
                return;
            };
        }
    }

    // --- low-level IO ---

    fn sendAll(fd: i32, bytes: []const u8) void {
        var off: usize = 0;
        while (off < bytes.len) {
            const rc = linux.write(fd, bytes.ptr + off, bytes.len - off);
            const sc: isize = @bitCast(rc);
            if (sc <= 0) return; // RST / other: drop the reply
            off += rc;
        }
    }
};

// --- web transport: one WebSocket out to the dev bridge ---

// Native semantics mapped onto browsers: the engine holds ONE
// connection, reconnects with backoff while the bridge (tools/repl-
// bridge.py) is away, and resets the session per connection so a new
// editor client re-decides the dialect. Emscripten's websocket.h
// surface (hand-written externs: translate-c committed headers only
// cover janet/raylib/raymath).
pub const WasmServer = struct {
    const Self = @This();
    pub const Error = error{OutOfMemory};

    const calling_thread: usize = 0x2; // EM_CALLBACK_THREAD_CONTEXT_CALLING_THREAD
    const ws_open: u16 = 1;

    const Ws = struct {
        const Attributes = extern struct {
            url: [*:0]const u8,
            protocols: ?[*:0]const u8 = null,
            create_on_main_thread: bool = false,
        };
        const MessageEvent = extern struct {
            socket: c_int,
            data: ?[*]const u8,
            num_bytes: c_uint,
            is_text: bool,
        };
        const OpenEvent = extern struct { socket: c_int };
        const CloseEvent = extern struct {
            socket: c_int,
            was_clean: bool,
            code: u16,
            reason: [512]u8,
        };
        const ErrorEvent = extern struct { socket: c_int };

        extern fn emscripten_websocket_new(attrs: *Attributes) c_int;
        extern fn emscripten_websocket_send_binary(socket: c_int, data: [*]const u8, len: c_uint) c_int;
        extern fn emscripten_websocket_get_ready_state(socket: c_int, state: *u16) c_int;
        extern fn emscripten_websocket_delete(socket: c_int) c_int;
        extern fn emscripten_websocket_set_onopen_callback_on_thread(socket: c_int, userData: ?*anyopaque, cb: *const fn (c_int, *const OpenEvent, ?*anyopaque) callconv(.c) bool, thread: usize) c_int;
        extern fn emscripten_websocket_set_onmessage_callback_on_thread(socket: c_int, userData: ?*anyopaque, cb: *const fn (c_int, *const MessageEvent, ?*anyopaque) callconv(.c) bool, thread: usize) c_int;
        extern fn emscripten_websocket_set_onerror_callback_on_thread(socket: c_int, userData: ?*anyopaque, cb: *const fn (c_int, *const ErrorEvent, ?*anyopaque) callconv(.c) bool, thread: usize) c_int;
        extern fn emscripten_websocket_set_onclose_callback_on_thread(socket: c_int, userData: ?*anyopaque, cb: *const fn (c_int, *const CloseEvent, ?*anyopaque) callconv(.c) bool, thread: usize) c_int;
    };

    alloc: std.mem.Allocator,
    session: Session,
    port: u16,
    url_buf: [24]u8 = undefined,
    ws: c_int = 0,
    open: bool = false,
    // frames until the next connect attempt (boot connects on frame 1;
    // absent bridge and silent handshakes retry with backoff)
    retry_in: u32 = 0,
    attempts: u32 = 0,
    fail_logged: bool = false,
    gave_up: bool = false,

    // Bounded retries: the browser logs a console error per refused
    // WebSocket attempt (not rate-limitable from wasm), so retrying
    // forever would spam e.g. Firefox's console. Six attempts cover a
    // bridge started within ~18 s of the page booting; after that the
    // give-up line tells the user to reload.
    const max_attempts: u32 = 6;

    pub fn start(alloc: std.mem.Allocator, port: u16) Error!Self {
        var self = Self{ .alloc = alloc, .session = .{ .alloc = alloc }, .port = port };
        // The URL lives in self.url_buf; it is read fresh at every
        // connect (start's result is value-copied into Engine.repl).
        _ = std.fmt.bufPrintZ(&self.url_buf, "ws://127.0.0.1:{d}/", .{port}) catch unreachable;
        return self;
    }

    pub fn deinit(self: *Self) void {
        if (self.ws != 0) {
            _ = Ws.emscripten_websocket_delete(self.ws);
            self.ws = 0;
        }
        self.session.deinit();
    }

    pub fn poll(self: *Self, e: eng.Engine) void {
        if (self.open) {
            self.session.process(e, WsSender{ .ws = self.ws });
            if (self.session.closed) {
                // Protocol-level drop: the socket survives (unlike
                // native), a fresh dialect detection on the same client
                // stream is accepted as-is (match native by resetting
                // only on reconnection; this keeps a live client live).
                self.session.reset();
                eng.fbl.logLine("fabula: netrepl session dropped\n");
            }
            return;
        }
        if (self.gave_up) return;
        if (self.retry_in > 0) self.retry_in -= 1;
        if (self.retry_in == 0) self.connect();
    }

    // Registered on the first poll: by then Engine.boot has installed
    // the server at its final address, which the callbacks capture.
    fn connect(self: *Self) void {
        self.attempts += 1;
        if (self.attempts > max_attempts) {
            self.gave_up = true;
            var msg_buf: [192]u8 = undefined;
            const msg = std.fmt.bufPrintZ(&msg_buf, "fabula: netrepl: giving up on {s} after {d} attempts (start tools/repl-bridge.py and reload the page)\n", .{ std.mem.sliceTo(&self.url_buf, 0), self.attempts - 1 }) catch return;
            eng.fbl.logLine(msg);
            return;
        }
        self.session.reset();
        if (self.ws != 0) {
            _ = Ws.emscripten_websocket_delete(self.ws);
            self.ws = 0;
        }
        var attrs = Ws.Attributes{ .url = @ptrCast(&self.url_buf) };
        const ws = Ws.emscripten_websocket_new(&attrs);
        if (ws < 0) {
            self.logUnavailable();
            self.retry_in = self.backoff();
            return;
        }
        self.ws = ws;
        const ctx: ?*anyopaque = @ptrCast(self);
        _ = Ws.emscripten_websocket_set_onopen_callback_on_thread(ws, ctx, onOpen, calling_thread);
        _ = Ws.emscripten_websocket_set_onmessage_callback_on_thread(ws, ctx, onMessage, calling_thread);
        _ = Ws.emscripten_websocket_set_onerror_callback_on_thread(ws, ctx, onError, calling_thread);
        _ = Ws.emscripten_websocket_set_onclose_callback_on_thread(ws, ctx, onClose, calling_thread);
        // Watchdog: a handshake that neither opens nor errors retries.
        self.retry_in = 300;
    }

    fn backoff(self: *Self) u32 {
        // attempts 0/1 share the fast lane (post-open reconnects).
        // Cap at 5 s: a bridge started minutes later should attach
        // quickly, and a refused TCP connect is cheap.
        const n: u32 = if (self.attempts == 0) 0 else self.attempts - 1;
        const frames: u32 = @as(u32, 30) << @as(u5, @intCast(@min(n, 3)));
        return @min(frames, 300);
    }

    fn logUnavailable(self: *Self) void {
        if (self.fail_logged) return;
        self.fail_logged = true;
        var msg_buf: [176]u8 = undefined;
        const msg = std.fmt.bufPrintZ(&msg_buf, "fabula: netrepl: no bridge at {s} (tools/repl-bridge.py; FABULA_REPL=0 disables)\n", .{std.mem.sliceTo(&self.url_buf, 0)}) catch return;
        eng.fbl.logLine(msg);
    }

    fn onOpen(_: c_int, _: *const Ws.OpenEvent, userData: ?*anyopaque) callconv(.c) bool {
        const self: *Self = @ptrCast(@alignCast(userData.?));
        self.open = true;
        self.retry_in = 0;
        // Post-open closures (bridge restart) get a fresh retry budget
        // and one fresh "no bridge" log.
        self.attempts = 0;
        self.fail_logged = false;
        eng.fbl.logLine("fabula: netrepl attached\n");
        return true;
    }

    fn onMessage(_: c_int, ev: *const Ws.MessageEvent, userData: ?*anyopaque) callconv(.c) bool {
        const self: *Self = @ptrCast(@alignCast(userData.?));
        if (ev.is_text) return true; // the bridge sends binary only
        const data = ev.data orelse return true;
        self.session.append(data[0..ev.num_bytes]);
        return true;
    }

    fn onError(_: c_int, _: *const Ws.ErrorEvent, userData: ?*anyopaque) callconv(.c) bool {
        const self: *Self = @ptrCast(@alignCast(userData.?));
        self.open = false;
        self.logUnavailable();
        self.retry_in = self.backoff();
        return true;
    }

    fn onClose(_: c_int, _: *const Ws.CloseEvent, userData: ?*anyopaque) callconv(.c) bool {
        const self: *Self = @ptrCast(@alignCast(userData.?));
        const was_open = self.open;
        self.open = false;
        self.session.reset();
        // Bridge restarts reconnect from the fast lane; repeated failed
        // boots back off per attempt.
        if (was_open) self.attempts = 0;
        self.retry_in = self.backoff();
        return true;
    }

    const WsSender = struct {
        ws: c_int,
        fn send(self: @This(), bytes: []const u8) bool {
            // Not OPEN throws in the browser; the reply is dropped like
            // a native RST.
            var state: u16 = 0;
            if (Ws.emscripten_websocket_get_ready_state(self.ws, &state) < 0) return false;
            if (state != ws_open) return false;
            return Ws.emscripten_websocket_send_binary(self.ws, bytes.ptr, @intCast(bytes.len)) == 0;
        }
    };
};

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
