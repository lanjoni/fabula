const std = @import("std");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");

// Minimal fbl.camera/ surface (docs/protocol.md camera/): pos and target
// are engine-published state that the host harness feeds each frame from
// its orbit camera, so scripts can derive the camera basis (the physics
// port moves camera-relative). Mode cfuns (set-mode!/update!/orbit-*),
// follow/first-person and framing land with the camera session.

var registered: ?*State = null;

pub fn register(env: [*c]j.JanetTable, s: *State) fbl.Error!void {
    registered = s;
    const mod = try fbl.module(env, "camera");
    j.janet_def(mod, "pos", j.janet_wrap_cfunction(&cfunPos), "(fbl.camera/pos) -> [x y z]\n\nThe active camera position, published by the host each frame.");
    j.janet_def(mod, "target", j.janet_wrap_cfunction(&cfunTarget), "(fbl.camera/target) -> [x y z]\n\nThe point the active camera looks at, published by the host each frame.");
    try fbl.merge(env, "camera");
}

pub fn clearRegistered(s: *State) void {
    if (registered == s) registered = null;
}

pub const State = struct {
    pos: [3]f32 = .{ 0, 0, 0 },
    target: [3]f32 = .{ 0, 0, 0 },

    pub fn deinit(self: *State) void {
        self.* = undefined;
    }
};

fn state() *State {
    return registered orelse j.janet_panic("camera state not initialized");
}

fn tuple3(v: [3]f32) j.Janet {
    const tuple = j.janet_tuple_begin(3);
    inline for (0..3) |i| tuple[@intCast(i)] = j.janet_wrap_number(v[i]);
    return j.janet_wrap_tuple(j.janet_tuple_end(tuple));
}

fn cfunPos(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    _ = argc;
    _ = argv;
    return tuple3(state().pos);
}

fn cfunTarget(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    _ = argc;
    _ = argv;
    return tuple3(state().target);
}
