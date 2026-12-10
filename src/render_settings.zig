// Internal render resolution + FPS cap behind fbl.render/set-resolution!
// and set-fps-cap! (docs/protocol.md render/). Pure module: the host
// renderer applies the values through a hook (the render_assets pattern),
// so the engine module stays raylib-free and this stays testable.
//
// Render resolution is separate from viewport size: the host renders the
// 3D scene at the requested resolution and scales it back onto the
// viewport; fbl.input/fbl.draw/fbl.camera keep viewport pixels. The
// resolution tracks the viewport (zero-cost direct rendering) until a
// script locks it explicitly.
const std = @import("std");

pub const Settings = struct {
    viewport: [2]u32,
    resolution: [2]u32,
    fps_cap: i32,
};

pub const max_resolution: u32 = 8192;

pub const Hooks = struct {
    ctx: *anyopaque,
    // Null on failure, otherwise the actually applied [w h]: the host
    // may adjust the height (kept for the viewport aspect), so the
    // readback state records reality, not the request.
    setResolution: *const fn (ctx: *anyopaque, w: u32, h: u32) ?[2]u32,
    setFpsCap: *const fn (ctx: *anyopaque, fps: i32) void,
};

pub const State = struct {
    hooks: ?Hooks = null,
    viewport: [2]u32 = .{ 960, 600 },
    resolution: [2]u32 = .{ 960, 600 },
    fps_cap: i32 = 60,
    resolution_locked: bool = false,

    pub fn setHooks(self: *State, h: Hooks) void {
        self.hooks = h;
    }

    // Per-frame host feed (window size). An unlocked resolution follows.
    pub fn setViewport(self: *State, w: u32, h: u32) void {
        self.viewport = .{ w, h };
        if (!self.resolution_locked) self.resolution = self.viewport;
    }

    pub fn setResolution(self: *State, w: u32, h: u32) bool {
        const hook = self.hooks orelse return false;
        const applied = hook.setResolution(hook.ctx, w, h) orelse return false;
        self.resolution = applied;
        self.resolution_locked = true;
        return true;
    }

    pub fn setFpsCap(self: *State, fps: i32) void {
        if (self.hooks) |hook| hook.setFpsCap(hook.ctx, fps);
        self.fps_cap = fps;
    }

    pub fn snapshot(self: *const State) Settings {
        return .{
            .viewport = self.viewport,
            .resolution = self.resolution,
            .fps_cap = self.fps_cap,
        };
    }
};

test "resolution tracks the viewport until locked" {
    var recorded: [2]u32 = .{ 0, 0 };
    var st = State{};
    st.setHooks(.{
        .ctx = &recorded,
        .setResolution = struct {
            fn f(ctx: *anyopaque, w: u32, h: u32) ?[2]u32 {
                const r: *[2]u32 = @ptrCast(@alignCast(ctx));
                // The host keeps the requested width, adjusts the height.
                const applied: [2]u32 = .{ w, h / 2 };
                r.* = applied;
                return applied;
            }
        }.f,
        .setFpsCap = struct {
            fn f(ctx: *anyopaque, fps: i32) void {
                _ = ctx;
                _ = fps;
            }
        }.f,
    });

    st.setViewport(1280, 720);
    try std.testing.expectEqual([2]u32{ 1280, 720 }, st.snapshot().resolution);
    try std.testing.expect(!st.resolution_locked);

    try std.testing.expect(st.setResolution(320, 180));
    try std.testing.expectEqual([2]u32{ 320, 90 }, recorded);
    try std.testing.expect(st.resolution_locked);
    try std.testing.expectEqual([2]u32{ 320, 90 }, st.snapshot().resolution);

    // Locked: the viewport grows, the render resolution stays.
    st.setViewport(1920, 1080);
    try std.testing.expectEqual([2]u32{ 1920, 1080 }, st.snapshot().viewport);
    try std.testing.expectEqual([2]u32{ 320, 90 }, st.snapshot().resolution);
}

test "setFpsCap records even without a hook" {
    var st = State{};
    st.setFpsCap(30);
    try std.testing.expectEqual(@as(i32, 30), st.snapshot().fps_cap);
}
