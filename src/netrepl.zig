// NetREPL server in-process (roadmap Phase 4 step 7): TCP on native,
// non-blocking, polled once per engine frame. REPL-friendliness first
// (netcat/telnet clients): a line of Janet form + \n in, one line out —
// "= result" or "E error message". Implemented over raw Linux syscalls:
// std networking moved behind the std.Io surface, which the engine does
// not carry; Linux is the primary platform (architecture.md) and web
// gets the WebSocket bridge in step 9.
//
// Builds without the server code entirely when features.netrepl is off
// (game releases; the engine repo builds are dev builds).
const std = @import("std");
const j = @import("janet_h.zig");
const eng = @import("engine.zig");

pub const default_port: u16 = 9360;

const is_web = @import("builtin").cpu.arch.isWasm();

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
        zero: [8]u8 = .{0} ** 8,
    };

    pub const Conn = struct {
        fd: i32,
        buf: std.ArrayListUnmanaged(u8) = .empty,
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
        for (self.conns.items) |c| _ = linux.close(c.fd);
        self.conns.deinit(self.alloc);
        _ = linux.close(self.fd);
    }

    // One per-frame poll: accept, drain readable bytes, eval complete
    // lines. Never blocks; eval failures reply from the engine's
    // captured lastError.
    pub fn poll(self: *Self, e: eng.Engine) void {
        self.accept();
        var i: usize = 0;
        while (i < self.conns.items.len) {
            const c = &self.conns.items[i];
            var closed = false;
            var chunk: [1024]u8 = undefined;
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
                c.buf.appendSlice(self.alloc, chunk[0..rc]) catch {
                    closed = true;
                    break;
                };
                if (std.mem.indexOfScalar(u8, c.buf.items, '\n') != null) break;
            }
            if (closed) {
                _ = linux.close(c.fd);
                _ = self.conns.swapRemove(i);
                continue;
            }
            if (std.mem.indexOfScalar(u8, c.buf.items, '\n')) |nl| {
                // Copy the line out first, then drain the buffer by
                // hand (an empty replacement range leaves it
                // un-drained).
                var line_buf: [1025]u8 = undefined;
                if (nl <= line_buf.len - 1) {
                    @memcpy(line_buf[0..nl], c.buf.items[0..nl]);
                    line_buf[nl] = 0; // janet_dostring scans for NUL
                    const sentineled = line_buf[0..nl :0];
                    const trimmed = std.mem.trim(u8, sentineled, " \r\t");
                    const tail = self.alloc.dupe(u8, c.buf.items[nl + 1 ..]) catch {
                        closed = true;
                        break;
                    };
                    c.buf.clearRetainingCapacity();
                    c.buf.appendSlice(self.alloc, tail) catch {};
                    self.alloc.free(tail);
                    // Re-base the trimmed line (it may overlap its
                    // source; the forwards copy handles that) and
                    // re-terminate for Engine.eval's sentinel slice.
                    std.mem.copyForwards(u8, line_buf[0..trimmed.len], trimmed);
                    line_buf[trimmed.len] = 0;
                    self.evalLine(e, c.fd, line_buf[0..trimmed.len :0]);
                } else {
                    // Oversized form: reject instead of stalling.
                    _ = self.send(c.fd, "E form too long (max 1024 bytes)\n");
                    c.buf.clearRetainingCapacity();
                }
            }
            i += 1;
        }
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

    fn evalLine(self: *Self, e: eng.Engine, fd: i32, line: [:0]const u8) void {
        if (line.len == 0) return;
        const result = e.eval(line) catch {
            var reply: [560]u8 = undefined;
            const last = eng.lastError() orelse "unknown error";
            reply[0] = 'E';
            reply[1] = ' ';
            const n = @min(last.len, reply.len - 3);
            @memcpy(reply[2 .. 2 + n], last[0..n]);
            reply[2 + n] = '\n';
            _ = self.send(fd, reply[0 .. 3 + n]);
            return;
        };
        // Janet's own pretty printer (what the REPL shows): structs/
        // tables print their contents instead of heap pointers. The
        // buffer is GC-managed; the send copies bytes out before any
        // further evaluation.
        var b: *j.JanetBuffer = j.janet_buffer(128);
        j.janet_buffer_push_u8(b, '=');
        j.janet_buffer_push_u8(b, ' ');
        _ = j.janet_pretty(b, 4, j.JANET_PRETTY_ONELINE | j.JANET_PRETTY_NOTRUNC, result);
        j.janet_buffer_push_u8(b, '\n');
        _ = self.send(fd, b.data[0..@intCast(b.count)]);
    }

    fn send(_: *Self, fd: i32, bytes: []const u8) bool {
        _ = linux.write(fd, bytes.ptr, bytes.len);
        return true;
    }
};

test "netrepl round-trip: connect, eval, error, result" {
    if (is_web) return error.SkipZigTest;
    const engine = try eng.Engine.boot(.{});
    defer engine.shutdown();
    const srv = engine.repl orelse return error.SkipZigTest;

    const cfd: i32 = @intCast(LinuxServer.linux.socket(LinuxServer.linux.AF.INET, LinuxServer.linux.SOCK.STREAM, LinuxServer.linux.IPPROTO.TCP));
    try std.testing.expect(cfd >= 0);
    const sa = LinuxServer.sockaddr_in{
        .port = @byteSwap(default_port),
        .addr = 0x0100007f, // 127.0.0.1 network byte order
    };
    try std.testing.expect(@as(isize, @bitCast(LinuxServer.linux.connect(cfd, @ptrCast(&sa), @sizeOf(LinuxServer.sockaddr_in)))) >= 0);

    var buf: [256]u8 = undefined;
    var got: usize = 0;

    // Result path.
    _ = LinuxServer.linux.write(cfd, "(+ 40 2)\n".ptr, 9);
    var polls: usize = 0;
    while (got == 0 and polls < 2_000) : (polls += 1) {
        srv.poll(engine);
        const rc = LinuxServer.linux.read(cfd, &buf, buf.len);
        if (@as(isize, @bitCast(rc)) > 0) got = @intCast(rc);
    }
    try std.testing.expect(got > 0);
    try std.testing.expect(buf[0] == '=');
    try std.testing.expect(std.mem.indexOf(u8, buf[0..got], "42") != null);

    // Error path: E + the captured message.
    _ = LinuxServer.linux.write(cfd, "(error \"replboom\")\n".ptr, 19);
    got = 0;
    polls = 0;
    while (got == 0 and polls < 2_000) : (polls += 1) {
        srv.poll(engine);
        const rc = LinuxServer.linux.read(cfd, &buf, buf.len);
        if (@as(isize, @bitCast(rc)) > 0) got = @intCast(rc);
    }
    try std.testing.expect(got > 0);
    try std.testing.expect(buf[0] == 'E');
    try std.testing.expect(std.mem.indexOf(u8, buf[0..got], "replboom") != null);

    // The connection stays usable across replies.
    _ = LinuxServer.linux.write(cfd, "(+ 1 1)\n".ptr, 8);
    got = 0;
    polls = 0;
    while (got == 0 and polls < 2_000) : (polls += 1) {
        srv.poll(engine);
        const rc = LinuxServer.linux.read(cfd, &buf, buf.len);
        if (@as(isize, @bitCast(rc)) > 0) got = @intCast(rc);
    }
    try std.testing.expect(got > 0);
    try std.testing.expect(std.mem.indexOf(u8, buf[0..got], "2") != null);
    _ = LinuxServer.linux.close(cfd);
}
