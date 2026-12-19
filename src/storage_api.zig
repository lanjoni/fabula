const std = @import("std");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");
const storage = @import("storage.zig");

// The fbl.storage/ cfuns (docs/protocol.md storage/): byte-string values
// behind a key. Native files live under the host save directory; wasm
// maps the keys onto browser storage through host hooks.

var registered: ?*storage.State = null;

pub fn register(env: [*c]j.JanetTable, s: *storage.State) fbl.Error!void {
    registered = s;
    const mod = try fbl.module(env, "storage");
    j.janet_def(mod, "write!", j.janet_wrap_cfunction(&cfunWrite), "(fbl.storage/write! key value)\n\nStore a byte string under a string key. Keys are 1-128 bytes without path separators or control characters. Native builds write a file in the save directory; web builds use browser storage.");
    j.janet_def(mod, "read", j.janet_wrap_cfunction(&cfunRead), "(fbl.storage/read key) -> string or nil\n\nRead a stored value by key, or nil when the key is missing.");
    j.janet_def(mod, "delete!", j.janet_wrap_cfunction(&cfunDelete), "(fbl.storage/delete! key) -> bool\n\nDelete a key. Returns true when a value existed.");
    j.janet_def(mod, "has?", j.janet_wrap_cfunction(&cfunHas), "(fbl.storage/has? key) -> bool\n\nTrue when a value exists for the key.");
    try fbl.merge(env, "storage");
}

pub fn clearRegistered(s: *storage.State) void {
    if (registered == s) registered = null;
}

var msg_buf: [256]u8 = undefined;

fn state() *storage.State {
    return registered orelse j.janet_panic("storage state not initialized");
}

fn keyOf(v: j.Janet, comptime fname: []const u8) []const u8 {
    if (j.janet_checktype(v, j.JANET_STRING) == 0)
        fbl.panicFmt(&msg_buf, "fbl.storage/{s}: key must be a string", .{fname});
    const ptr = j.janet_unwrap_string(v);
    const len: usize = @intCast(j.janet_string_head(ptr).*.length);
    const key = ptr[0..len];
    if (!storage.validKey(key))
        fbl.panicFmt(&msg_buf, "fbl.storage/{s}: invalid key (use 1-128 bytes, no /, \\ or control characters)", .{fname});
    return key;
}

fn valueOf(v: j.Janet) []const u8 {
    if (j.janet_checktype(v, j.JANET_STRING) == 0)
        j.janet_panic("fbl.storage/write!: value must be a string");
    const ptr = j.janet_unwrap_string(v);
    const len: usize = @intCast(j.janet_string_head(ptr).*.length);
    return ptr[0..len];
}

fn fail(err: storage.Error, comptime fname: []const u8) noreturn {
    switch (err) {
        error.InvalidKey => fbl.panicFmt(&msg_buf, "fbl.storage/{s}: invalid key (use 1-128 bytes, no /, \\ or control characters)", .{fname}),
        error.BackendFailed => fbl.panicFmt(&msg_buf, "fbl.storage/{s}: storage write or read failed", .{fname}),
        error.OutOfMemory => fbl.panicFmt(&msg_buf, "fbl.storage/{s}: out of memory", .{fname}),
    }
}

fn cfunWrite(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const st = state();
    const key = keyOf(argv[0], "write!");
    const data = valueOf(argv[1]);
    st.write(key, data) catch |err| fail(err, "write!");
    return j.janet_wrap_nil();
}

fn cfunRead(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = state();
    const key = keyOf(argv[0], "read");
    const maybe = st.read(key) catch |err| fail(err, "read");
    const bytes = maybe orelse return j.janet_wrap_nil();
    defer st.allocator.free(bytes);
    const len = std.math.cast(i32, bytes.len) orelse
        j.janet_panic("fbl.storage/read: value is too large");
    return j.janet_wrap_string(j.janet_string(bytes.ptr, len));
}

fn cfunDelete(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = state();
    const key = keyOf(argv[0], "delete!");
    const removed = st.remove(key) catch |err| fail(err, "delete!");
    return j.janet_wrap_boolean(@intFromBool(removed));
}

fn cfunHas(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = state();
    const key = keyOf(argv[0], "has?");
    const present = st.has(key) catch |err| fail(err, "has?");
    return j.janet_wrap_boolean(@intFromBool(present));
}

// --- tests ---

const testing = std.testing;

const Fake = struct {
    map: std.StringHashMapUnmanaged([]u8) = .empty,
    read_ok: bool = true,
    write_ok: bool = true,

    fn deinit(self: *Fake) void {
        var it = self.map.iterator();
        while (it.next()) |entry| {
            testing.allocator.free(entry.key_ptr.*);
            testing.allocator.free(entry.value_ptr.*);
        }
        self.map.deinit(testing.allocator);
        self.* = undefined;
    }
    fn size(ctx: *anyopaque, key: []const u8) i64 {
        const self: *Fake = @ptrCast(@alignCast(ctx));
        if (!self.read_ok) return -1;
        const v = self.map.get(key) orelse return -1;
        return @intCast(v.len);
    }
    fn read(ctx: *anyopaque, key: []const u8, out: []u8) i64 {
        const self: *Fake = @ptrCast(@alignCast(ctx));
        const v = self.map.get(key) orelse return -1;
        if (out.len < v.len) return -1;
        @memcpy(out[0..v.len], v);
        return @intCast(v.len);
    }
    fn write(ctx: *anyopaque, key: []const u8, data: []const u8) bool {
        const self: *Fake = @ptrCast(@alignCast(ctx));
        if (!self.write_ok) return false;
        const k = testing.allocator.dupe(u8, key) catch return false;
        errdefer testing.allocator.free(k);
        const v = testing.allocator.dupe(u8, data) catch return false;
        if (self.map.fetchPut(testing.allocator, k, v) catch return false) |old| {
            testing.allocator.free(old.key);
            testing.allocator.free(old.value);
        }
        return true;
    }
    fn remove(ctx: *anyopaque, key: []const u8) bool {
        const self: *Fake = @ptrCast(@alignCast(ctx));
        if (self.map.fetchRemove(key)) |old| {
            testing.allocator.free(old.key);
            testing.allocator.free(old.value);
            return true;
        }
        return false;
    }
    fn hooks(self: *Fake) storage.Hooks {
        return .{ .ctx = @ptrCast(self), .size = size, .read = read, .write = write, .remove = remove };
    }
};

test "storage cfuns round trip values through hooks" {
    var fake = Fake{};
    defer fake.deinit();
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    engine.storage.setHooks(fake.hooks());

    try testing.expectError(error.EvalFailed, engine.eval("(fbl.storage/write! 1 \"a\")"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.storage/write! \"bad/key\" \"a\")"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.storage/write! \"slot\" 5)"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.storage/read \"..\")"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.storage/has? :slot)"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.storage/delete! \"\")"));

    try testing.expect(!try engine.evalBoolean("(fbl.storage/has? \"slot\")"));
    try testing.expect(try engine.evalBoolean("(nil? (fbl.storage/read \"slot\"))"));
    _ = try engine.eval("(fbl.storage/write! \"slot\" (string \"hello\" (string/from-bytes 0) \"bytes\"))");
    try testing.expect(try engine.evalBoolean("(fbl.storage/has? \"slot\")"));
    try testing.expect(try engine.evalBoolean("(= (fbl.storage/read \"slot\") (string \"hello\" (string/from-bytes 0) \"bytes\"))"));
    try testing.expect(try engine.evalBoolean("(fbl.storage/delete! \"slot\")"));
    try testing.expect(!try engine.evalBoolean("(fbl.storage/delete! \"slot\")"));
    try testing.expect(try engine.evalBoolean("(nil? (fbl.storage/read \"slot\"))"));

    fake.write_ok = false;
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.storage/write! \"slot\" \"x\")"));
    fake.write_ok = true;
}

test "storage cfuns keep the byte string intact" {
    var fake = Fake{};
    defer fake.deinit();
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    engine.storage.setHooks(fake.hooks());
    _ = try engine.eval("(fbl.storage/write! \"slot\" (string/from-bytes 0 1 2 255))");
    try testing.expect(try engine.evalBoolean("(= (fbl.storage/read \"slot\") (string/from-bytes 0 1 2 255))"));
}

test "save-demo script persists through fbl.storage" {
    var fake = Fake{};
    defer fake.deinit();
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    engine.storage.setHooks(fake.hooks());
    _ = try engine.evalFile("examples/save-demo/scripts/main.janet");
    try engine.runFrame(1.0 / 60.0);
    engine.input.endFrame();

    try testing.expect(try engine.evalBoolean("(= score 0)"));
    var keys_add = [_]u32{32};
    engine.input.poll(.{ .keys = &keys_add });
    try engine.runFrame(1.0 / 60.0);
    engine.input.endFrame();
    engine.input.poll(.{ .keys = &.{} });
    try engine.runFrame(1.0 / 60.0);
    engine.input.endFrame();
    try testing.expect(try engine.evalBoolean("(= score 1)"));
    try testing.expect(try engine.evalBoolean("(= best 1)"));

    var keys_save = [_]u32{83};
    engine.input.poll(.{ .keys = &keys_save });
    try engine.runFrame(1.0 / 60.0);
    engine.input.endFrame();
    engine.input.poll(.{ .keys = &.{} });
    try engine.runFrame(1.0 / 60.0);
    engine.input.endFrame();
    try testing.expect(try engine.evalBoolean("(fbl.storage/has? \"slot-1\")"));
    try testing.expect(try engine.evalBoolean("(= (get (unmarshal (fbl.storage/read \"slot-1\")) :score) 1)"));

    // Change state, then load the saved slot back.
    engine.input.poll(.{ .keys = &keys_add });
    try engine.runFrame(1.0 / 60.0);
    engine.input.endFrame();
    engine.input.poll(.{ .keys = &.{} });
    try engine.runFrame(1.0 / 60.0);
    engine.input.endFrame();
    try testing.expect(try engine.evalBoolean("(= score 2)"));
    var keys_load = [_]u32{76};
    engine.input.poll(.{ .keys = &keys_load });
    try engine.runFrame(1.0 / 60.0);
    engine.input.endFrame();
    engine.input.poll(.{ .keys = &.{} });
    try engine.runFrame(1.0 / 60.0);
    engine.input.endFrame();
    try testing.expect(try engine.evalBoolean("(= score 1)"));

    var keys_delete = [_]u32{68};
    engine.input.poll(.{ .keys = &keys_delete });
    try engine.runFrame(1.0 / 60.0);
    engine.input.endFrame();
    engine.input.poll(.{ .keys = &.{} });
    try engine.runFrame(1.0 / 60.0);
    engine.input.endFrame();
    try testing.expect(try engine.evalBoolean("(not (fbl.storage/has? \"slot-1\"))"));
}

test "save-demo handles a missing or unreadable slot" {
    var fake = Fake{};
    defer fake.deinit();
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    engine.storage.setHooks(fake.hooks());

    _ = try engine.evalFile("examples/save-demo/scripts/main.janet");
    try engine.runFrame(1.0 / 60.0);
    engine.input.endFrame();
    try testing.expect(try engine.evalBoolean("(= score 0)"));
    try testing.expect(try engine.evalBoolean("(string/find \"new game\" status)"));

    _ = try engine.eval("(fbl.storage/write! \"slot-1\" \"not a save\")");
    _ = try engine.eval("(fbl.scene/switch! :world)");
    try engine.runFrame(1.0 / 60.0);
    engine.input.endFrame();
    try engine.runFrame(1.0 / 60.0);
    engine.input.endFrame();
    try testing.expect(try engine.evalBoolean("(= score 0)"));
    try testing.expect(try engine.evalBoolean("(string/find \"unreadable\" status)"));
}
