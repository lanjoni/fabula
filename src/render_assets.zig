const std = @import("std");
const fbl = @import("fbl.zig");
const gltf_nodes = @import("gltf_nodes.zig");

// Asset store behind fbl.render/load-gltf + gltf-nodes (docs/protocol.md
// render/). Pure module: GPU loading is delegated to a host loader hook
// (the raylib harness), so the handle/node surface is testable without a
// renderer and the engine module stays raylib-free.
//
// Handles are engine-allocated integers. Entities attach handles via
// fbl.ent properties; refcounts release on entity teardown and the GPU
// side frees through the unload hook when the last user disappears —
// the implementable reading of the protocol's "GPU resources are freed
// by origin teardown" for shared assets.

pub const Loader = struct {
    ctx: *anyopaque,
    // False on failure: the store drops the entry and the cfun raises.
    load: *const fn (ctx: *anyopaque, handle: u32, path: [:0]const u8) bool,
    unload: *const fn (ctx: *anyopaque, handle: u32) void,
};

// Skinned-asset animations (protocol render/, agent fill flagged for
// veto): the host loads the ModelAnimations at load time and applies
// poses; the engine only validates handles and forwards.
pub const AnimHooks = struct {
    ctx: *anyopaque,
    // 0 when the asset has no animations.
    count: *const fn (ctx: *anyopaque, handle: u32) callconv(.c) c_int,
    // Applies a pose; `frame` may be any count-up value — the host
    // wraps it modulo the animation's keyframe count (the demo
    // semantics).
    frame: *const fn (ctx: *anyopaque, handle: u32, anim: c_int, frame: c_int) callconv(.c) void,
};

pub const Entry = struct {
    doc: gltf_nodes.Doc,
    refs: u32 = 0,
};

pub const LoadError = error{ LoadFailed, ParseFailed, OutOfMemory };

pub const State = struct {
    allocator: std.mem.Allocator,
    next_handle: u32 = 1,
    entries: std.AutoHashMapUnmanaged(u32, Entry) = .empty,
    loader: ?Loader = null,
    anims: ?AnimHooks = null,

    pub fn init(allocator: std.mem.Allocator) State {
        return .{ .allocator = allocator };
    }

    pub fn deinit(self: *State) void {
        var it = self.entries.iterator();
        while (it.next()) |kv| {
            var entry = kv.value_ptr.*;
            if (entry.refs > 0) {
                if (self.loader) |l| l.unload(l.ctx, kv.key_ptr.*);
            }
            entry.doc.deinit();
        }
        self.entries.deinit(self.allocator);
        self.* = undefined;
    }

    pub fn setLoader(self: *State, l: Loader) void {
        self.loader = l;
    }

    pub fn setAnimHooks(self: *State, a: AnimHooks) void {
        self.anims = a;
    }

    // Parses node data and pulls the GPU side through the loader hook.
    pub fn load(self: *State, path: []const u8) LoadError!u32 {
        const bytes = fbl.readFile(self.allocator, path) catch |err| switch (err) {
            error.OutOfMemory => return error.OutOfMemory,
            else => return error.LoadFailed,
        };
        defer self.allocator.free(bytes);
        var doc = try gltf_nodes.parse(self.allocator, bytes);
        errdefer doc.deinit();

        const handle = self.next_handle;
        self.next_handle += 1;
        if (self.loader) |l| {
            var pbuf: [1024]u8 = undefined;
            const zpath = std.fmt.bufPrintZ(&pbuf, "{s}", .{path}) catch return error.OutOfMemory;
            if (!l.load(l.ctx, handle, zpath)) return error.LoadFailed;
        }
        try self.entries.put(self.allocator, handle, .{ .doc = doc, .refs = 0 });
        return handle;
    }

    pub fn exists(self: *const State, handle: u32) bool {
        return self.entries.contains(handle);
    }

    pub fn docOf(self: *const State, handle: u32) ?*const gltf_nodes.Doc {
        if (self.entries.getPtr(handle)) |e| return &e.doc;
        return null;
    }

    pub fn retain(self: *State, handle: u32) void {
        if (self.entries.getPtr(handle)) |e| e.refs += 1;
    }

    // Frees the GPU side through the hook when the last reference goes.
    pub fn release(self: *State, handle: u32) void {
        const e = self.entries.getPtr(handle) orelse return;
        if (e.refs > 0) e.refs -= 1;
        if (e.refs == 0) {
            if (self.loader) |l| l.unload(l.ctx, handle);
            var entry = self.entries.get(handle).?;
            entry.doc.deinit();
            _ = self.entries.remove(handle);
        }
    }
};

test "load parses nodes, retains and releases through hooks" {
    const H = struct {
        fn load(_: *anyopaque, handle: u32, path: [:0]const u8) bool {
            _ = handle;
            _ = path;
            return true;
        }
        fn unload(_: *anyopaque, handle: u32) void {
            _ = handle;
        }
    };
    var st = State.init(std.testing.allocator);
    defer st.deinit();
    st.setLoader(.{ .ctx = @ptrCast(&st), .load = H.load, .unload = H.unload });

    const h = try st.load("assets/test/croctile/waterfallGuide18.gltf");
    try std.testing.expect(st.exists(h));
    const doc = st.docOf(h).?;
    try std.testing.expectEqual(@as(usize, 33), doc.nodes.len);

    st.retain(h);
    st.retain(h);
    st.release(h); // one ref left
    try std.testing.expect(st.exists(h));
    st.release(h); // gone
    try std.testing.expect(!st.exists(h));
}
