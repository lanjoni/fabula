// Live render counters behind the render/stats cfun. The app's render
// adapter (raylib-side, like input's poll adapter) feeds the frame; game
// code reads the numbers from Janet only.
const std = @import("std");

pub const Snapshot = struct {
    fps: u32 = 0,
    draw_calls: u32 = 0,
    triangles: u32 = 0,
    meshes: u32 = 0,
};

pub const State = struct {
    // Published at endFrame; the cfun reads this.
    snapshot: Snapshot = .{},
    frame: Snapshot = .{},

    pub fn beginFrame(self: *State) void {
        self.frame.draw_calls = 0;
        self.frame.triangles = 0;
    }

    pub fn recordMesh(self: *State, triangles: u32) void {
        self.frame.draw_calls += 1;
        self.frame.triangles += triangles;
    }

    pub fn setMeshes(self: *State, n: u32) void {
        self.frame.meshes = n;
    }

    pub fn endFrame(self: *State, fps: u32) void {
        self.frame.fps = fps;
        self.snapshot = self.frame;
    }

    pub fn read(self: *const State) Snapshot {
        return self.snapshot;
    }
};

test "frame counters accumulate per frame and publish at end" {
    var st = State{};
    st.setMeshes(33);
    st.beginFrame();
    st.recordMesh(1200);
    st.recordMesh(400);
    st.endFrame(60);
    try std.testing.expectEqual(Snapshot{
        .fps = 60,
        .draw_calls = 2,
        .triangles = 1600,
        .meshes = 33,
    }, st.read());

    st.beginFrame();
    try std.testing.expectEqual(@as(u32, 0), st.frame.draw_calls);
    // Snapshot survives until the next endFrame: repl queries between
    // endFrames read stale-but-valid numbers.
    try std.testing.expectEqual(@as(u32, 2), st.read().draw_calls);
}

test "setMeshes counts GPU-visible meshes, not draw calls" {
    var st = State{};
    st.setMeshes(2);
    st.beginFrame();
    st.recordMesh(85152);
    st.endFrame(120);
    try std.testing.expectEqual(Snapshot{ .fps = 120, .draw_calls = 1, .triangles = 85152, .meshes = 2 }, st.read());
}
