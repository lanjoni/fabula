const std = @import("std");

// Key/value save storage behind the fbl.storage cfuns (docs/protocol.md).
// Native builds write files under a save directory; the wasm host installs
// hooks that map the same keys onto browser storage. Engine stays free of
// raylib; file I/O goes through libc stdio like fbl.readFile.

pub const Error = error{ InvalidKey, BackendFailed, OutOfMemory };

pub const Hooks = struct {
    ctx: *anyopaque,
    size: *const fn (ctx: *anyopaque, key: []const u8) i64,
    read: *const fn (ctx: *anyopaque, key: []const u8, out: []u8) i64,
    write: *const fn (ctx: *anyopaque, key: []const u8, data: []const u8) bool,
    remove: *const fn (ctx: *anyopaque, key: []const u8) bool,
};

pub fn validKey(key: []const u8) bool {
    if (key.len == 0 or key.len > 128) return false;
    if (std.mem.eql(u8, key, ".") or std.mem.eql(u8, key, "..")) return false;
    for (key) |ch| {
        if (ch < 0x20 or ch == 0x7f or ch == '/' or ch == '\\') return false;
    }
    return true;
}

extern fn fopen(path: [*:0]const u8, mode: [*:0]const u8) ?*anyopaque;
extern fn fread(ptr: [*]u8, size: usize, n: usize, stream: *anyopaque) usize;
extern fn fwrite(ptr: [*]const u8, size: usize, n: usize, stream: *anyopaque) usize;
extern fn fseek(stream: *anyopaque, offset: c_long, whence: c_int) c_int;
extern fn ftell(stream: *anyopaque) c_long;
extern fn fclose(stream: *anyopaque) c_int;
const c_remove = @extern(*const fn (path: [*:0]const u8) callconv(.c) c_int, .{ .name = "remove" });
extern fn mkdir(path: [*:0]const u8, mode: c_uint) c_int;
const seek_end = 2;

pub const State = struct {
    allocator: std.mem.Allocator,
    dir: [:0]u8,
    hooks: ?Hooks = null,

    pub fn init(allocator: std.mem.Allocator) std.mem.Allocator.Error!State {
        const dir = try allocator.allocSentinel(u8, "save".len, 0);
        @memcpy(dir[0.."save".len], "save");
        return .{ .allocator = allocator, .dir = dir };
    }

    pub fn deinit(self: *State) void {
        self.allocator.free(self.dir);
        self.* = undefined;
    }

    pub fn setDir(self: *State, dir: []const u8) std.mem.Allocator.Error!void {
        const next = try self.allocator.allocSentinel(u8, dir.len, 0);
        @memcpy(next[0..dir.len], dir);
        self.allocator.free(self.dir);
        self.dir = next;
    }

    pub fn setHooks(self: *State, hooks: Hooks) void {
        self.hooks = hooks;
    }

    fn pathOf(self: *const State, key: []const u8, buf: []u8) ?[:0]const u8 {
        return std.mem.printSentinel(buf, "{s}/{s}", .{ self.dir, key }, 0) catch null;
    }

    fn dirZ(self: *const State) [:0]const u8 {
        return self.dir;
    }

    fn backendSize(self: *const State, key: []const u8) i64 {
        if (self.hooks) |h| return h.size(h.ctx, key);
        var buf: [2048]u8 = undefined;
        const path = self.pathOf(key, &buf) orelse return -1;
        const f = fopen(path.ptr, "rb") orelse return -1;
        defer _ = fclose(f);
        if (fseek(f, 0, seek_end) != 0) return -1;
        const size = ftell(f);
        return if (size < 0) -1 else @intCast(size);
    }

    fn backendRead(self: *const State, key: []const u8, out: []u8) i64 {
        if (self.hooks) |h| return h.read(h.ctx, key, out);
        var buf: [2048]u8 = undefined;
        const path = self.pathOf(key, &buf) orelse return -1;
        const f = fopen(path.ptr, "rb") orelse return -1;
        defer _ = fclose(f);
        if (out.len == 0) return 0;
        const n = fread(out.ptr, 1, out.len, f);
        return @intCast(n);
    }

    fn backendWrite(self: *const State, key: []const u8, data: []const u8) bool {
        if (self.hooks) |h| return h.write(h.ctx, key, data);
        _ = mkdir(self.dirZ().ptr, 0o755);
        var buf: [2048]u8 = undefined;
        const path = self.pathOf(key, &buf) orelse return false;
        const f = fopen(path.ptr, "wb") orelse return false;
        const written = if (data.len == 0) 0 else fwrite(data.ptr, 1, data.len, f);
        const closed = fclose(f);
        return written == data.len and closed == 0;
    }

    fn backendRemove(self: *const State, key: []const u8) bool {
        if (self.hooks) |h| return h.remove(h.ctx, key);
        var buf: [2048]u8 = undefined;
        const path = self.pathOf(key, &buf) orelse return false;
        return c_remove(path.ptr) == 0;
    }

    pub fn has(self: *const State, key: []const u8) Error!bool {
        if (!validKey(key)) return error.InvalidKey;
        return self.backendSize(key) >= 0;
    }

    pub fn read(self: *const State, key: []const u8) Error!?[]u8 {
        if (!validKey(key)) return error.InvalidKey;
        const size = self.backendSize(key);
        if (size < 0) return null;
        const bytes = try self.allocator.alloc(u8, @intCast(size));
        errdefer self.allocator.free(bytes);
        const got = self.backendRead(key, bytes);
        if (got != size) return error.BackendFailed;
        return bytes;
    }

    pub fn write(self: *const State, key: []const u8, data: []const u8) Error!void {
        if (!validKey(key)) return error.InvalidKey;
        if (!self.backendWrite(key, data)) return error.BackendFailed;
    }

    pub fn remove(self: *const State, key: []const u8) Error!bool {
        if (!validKey(key)) return error.InvalidKey;
        return self.backendRemove(key);
    }
};

test "file backend round trips binary data and deletes" {
    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    var root_buf: [128]u8 = undefined;
    const root = try std.fmt.bufPrint(&root_buf, ".zig-cache/tmp/{s}/saves", .{tmp.sub_path});

    var st = try State.init(std.testing.allocator);
    defer st.deinit();
    try st.setDir(root);

    try std.testing.expect(!try st.has("slot-1"));
    try std.testing.expect((try st.read("slot-1")) == null);

    const data = [_]u8{ 0, 1, 2, 255, 'a', 'b' };
    try st.write("slot-1", &data);
    try std.testing.expect(try st.has("slot-1"));
    const got = (try st.read("slot-1")).?;
    defer std.testing.allocator.free(got);
    try std.testing.expectEqualSlices(u8, &data, got);

    try st.write("empty", "");
    const empty = (try st.read("empty")).?;
    defer std.testing.allocator.free(empty);
    try std.testing.expectEqual(@as(usize, 0), empty.len);

    try std.testing.expect(try st.remove("slot-1"));
    try std.testing.expect(!try st.remove("slot-1"));
    try std.testing.expect(!try st.has("slot-1"));
}

test "storage rejects unsafe keys" {
    var st = try State.init(std.testing.allocator);
    defer st.deinit();
    const bad = [_][]const u8{ "", ".", "..", "a/b", "a\\b", "bad\nkey", "tab\tkey" };
    for (bad) |key| {
        try std.testing.expect(!validKey(key));
        try std.testing.expectError(error.InvalidKey, st.write(key, "x"));
        try std.testing.expectError(error.InvalidKey, st.read(key));
        try std.testing.expectError(error.InvalidKey, st.has(key));
        try std.testing.expectError(error.InvalidKey, st.remove(key));
    }
    var long: [129]u8 = @splat('a');
    try std.testing.expect(!validKey(&long));
    long = @splat('a');
    try std.testing.expect(validKey(long[0..128]));
    try std.testing.expect(validKey("slot.1 with spaces"));
}

test "hooks override the file backend" {
    const Fake = struct {
        var has_value = false;
        var buffer: [64]u8 = undefined;
        var len: usize = 0;
        fn size(_: *anyopaque, _: []const u8) i64 {
            return if (has_value) @intCast(len) else -1;
        }
        fn read(_: *anyopaque, _: []const u8, out: []u8) i64 {
            if (out.len < len) return -1;
            @memcpy(out[0..len], buffer[0..len]);
            return @intCast(len);
        }
        fn write(_: *anyopaque, _: []const u8, data: []const u8) bool {
            if (data.len > buffer.len) return false;
            @memcpy(buffer[0..data.len], data);
            len = data.len;
            has_value = true;
            return true;
        }
        fn remove(_: *anyopaque, _: []const u8) bool {
            const had = has_value;
            has_value = false;
            len = 0;
            return had;
        }
    };
    Fake.has_value = false;
    var st = try State.init(std.testing.allocator);
    defer st.deinit();
    st.setHooks(.{ .ctx = &st, .size = Fake.size, .read = Fake.read, .write = Fake.write, .remove = Fake.remove });
    try st.write("k", "value");
    try std.testing.expect(try st.has("k"));
    const got = (try st.read("k")).?;
    defer std.testing.allocator.free(got);
    try std.testing.expectEqualStrings("value", got);
    try std.testing.expect(try st.remove("k"));
    try std.testing.expect(!try st.has("k"));
}
