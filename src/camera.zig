// Engine-side camera types (docs/protocol.md has no camera/ namespace yet;
// this is the minimal orbit/default camera that apps currently build
// themselves out of). Pure math; render adapters map it onto raylib.

const std = @import("std");

pub const Vec3 = [3]f32;

pub const Orbit = struct {
    target: Vec3 = .{ 0, 0, 0 },
    yaw: f32 = 0.7,
    pitch: f32 = 0.45,
    dist: f32 = 20,
    min_dist: f32 = 2,
    max_dist: f32 = 160,

    pub fn position(self: Orbit) Vec3 {
        const cp = @cos(self.pitch);
        return .{
            self.target[0] + self.dist * cp * @sin(self.yaw),
            self.target[1] + self.dist * @sin(self.pitch),
            self.target[2] + self.dist * cp * @cos(self.yaw),
        };
    }

    // Drag deltas in screen pixels; radians-per-pixel keeps orbit speed
    // resolution-independent.
    pub fn rotate(self: *Orbit, dx: f32, dy: f32) void {
        self.yaw -= dx * 0.007;
        self.pitch = std.math.clamp(self.pitch - dy * 0.007, -1.3, 1.3);
    }

    pub fn zoom(self: *Orbit, wheel: f32) void {
        if (wheel == 0) return;
        self.dist = std.math.clamp(self.dist * @exp(-wheel * 0.15), self.min_dist, self.max_dist);
    }

    pub fn frame(self: *Orbit, center: Vec3, size: f32) void {
        // Frame a scene of `size` world units around `center`.
        self.target = center;
        self.dist = size * 2.1;
        self.min_dist = size * 0.3;
        self.max_dist = size * 8.0;
    }
};

fn expectNear(expected: f32, actual: f32) !void {
    try std.testing.expectApproxEqAbs(@as(f32, 0.0001), expected, actual);
}

test "frame sets distance and clamp bounds around target" {
    var o = Orbit{};
    o.frame(.{ 1, 2, 3 }, 10);
    var pos = o.position();
    const cp: f32 = @cos(0.45);
    const sy: f32 = @sin(0.7);
    try expectNear(1 + 21 * cp * sy, pos[0]);
    try expectNear(2 + 21 * @sin(0.45), pos[1]);
    var i: usize = 0;
    while (i < 200) : (i += 1) {
        o.zoom(1);
        try std.testing.expect(o.dist >= 10 * 0.3);
        try std.testing.expect(o.dist <= 10 * 8.0);
    }
    i = 0;
    while (i < 400) : (i += 1) o.zoom(1);
    pos = o.position();
    try std.testing.expect(o.dist == 10 * 0.3);
    // Pitch clamp keeps the camera above/below horizon limits.
    o.rotate(0, 1000);
    try std.testing.expect(o.pitch <= 1.3);
    o.rotate(0, -2000);
    try std.testing.expect(o.pitch >= -1.3);
    _ = &expectNear;
}
