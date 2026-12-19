const std = @import("std");
const render_assets = @import("render_assets.zig");

// Per-entity animation instances (docs/protocol.md ent/): playback state
// lives on the entity, clips can crossfade, markers fire events, speed is
// per instance, and morph weights ride along for the host draw pass. The
// host supplies clip metadata and uploads poses; this module owns the
// clock and the event/weight state so it is testable without a renderer.

pub const Track = struct {
    anim: usize,
    loop: bool,
    time: f64 = 0,
    duration: f64,
    pose_duration: f64,
    done: bool = false,
};

pub const Instance = struct {
    handle: u32,
    active: ?Track = null,
    previous: ?Track = null,
    fade_remaining: f64 = 0,
    fade_duration: f64 = 0,
    speed: f64 = 1,
    weights: []f32 = &.{},
    queue: std.ArrayListUnmanaged([]u8) = .empty,
};

pub const PlayOptions = struct {
    loop: bool = false,
    speed: ?f64 = null,
    fade: f64 = 0,
    start: f64 = 0,
};

pub const PlayError = error{ UnknownClip, OutOfMemory };

pub const Pose = struct {
    a_anim: usize,
    a_frame: f32,
    b_anim: ?usize = null,
    b_frame: f32 = 0,
    blend: f32 = 0,
};

pub const State = struct {
    allocator: std.mem.Allocator,
    instances: std.AutoHashMapUnmanaged(u32, Instance) = .empty,

    pub fn init(allocator: std.mem.Allocator) State {
        return .{ .allocator = allocator };
    }

    pub fn deinit(self: *State) void {
        var it = self.instances.valueIterator();
        while (it.next()) |inst| self.freeInstance(inst);
        self.instances.deinit(self.allocator);
        self.* = undefined;
    }

    fn freeInstance(self: *State, inst: *Instance) void {
        if (inst.weights.len > 0) self.allocator.free(inst.weights);
        for (inst.queue.items) |name| self.allocator.free(name);
        inst.queue.deinit(self.allocator);
        inst.weights = &.{};
    }

    fn getOrCreate(self: *State, entity: u32, handle: u32) !*Instance {
        const gop = try self.instances.getOrPut(self.allocator, entity);
        if (!gop.found_existing) gop.value_ptr.* = .{ .handle = handle };
        const inst = gop.value_ptr;
        if (inst.handle != handle) {
            if (inst.weights.len > 0) self.allocator.free(inst.weights);
            inst.weights = &.{};
            inst.active = null;
            inst.previous = null;
            inst.fade_remaining = 0;
            inst.fade_duration = 0;
            inst.handle = handle;
        }
        return inst;
    }

    pub fn play(
        self: *State,
        entity: u32,
        handle: u32,
        clip: usize,
        opts: PlayOptions,
        assets: *render_assets.State,
    ) PlayError!void {
        const info = assets.animClipInfo(handle, clip) orelse return error.UnknownClip;
        const inst = try self.getOrCreate(entity, handle);
        if (opts.speed) |speed| inst.speed = speed;
        if (opts.fade > 0 and inst.active != null) {
            inst.previous = inst.active;
            inst.fade_duration = opts.fade;
            inst.fade_remaining = opts.fade;
        } else {
            inst.previous = null;
            inst.fade_duration = 0;
            inst.fade_remaining = 0;
        }
        const start = std.math.clamp(opts.start, 0, if (info.duration > 0) info.duration else 0);
        inst.active = .{
            .anim = clip,
            .loop = opts.loop,
            .time = start,
            .duration = info.duration,
            .pose_duration = info.pose_duration,
            .done = !opts.loop and info.duration > 0 and start >= info.duration,
        };
        if (start <= 0) self.fireAtZero(inst, assets, handle, clip);
    }

    pub fn stop(self: *State, entity: u32) void {
        const inst = self.instances.getPtr(entity) orelse return;
        inst.active = null;
        inst.previous = null;
        inst.fade_remaining = 0;
        inst.fade_duration = 0;
    }

    pub fn setSpeed(self: *State, entity: u32, handle: u32, speed: f64) !void {
        const inst = try self.getOrCreate(entity, handle);
        inst.speed = speed;
    }

    pub fn setWeights(self: *State, entity: u32, handle: u32, weights: []const f32) !void {
        const inst = try self.getOrCreate(entity, handle);
        if (inst.weights.len == weights.len) {
            @memcpy(inst.weights, weights);
            return;
        }
        const owned = try self.allocator.dupe(f32, weights);
        if (inst.weights.len > 0) self.allocator.free(inst.weights);
        inst.weights = owned;
    }

    pub fn weightsOf(self: *const State, entity: u32) ?[]const f32 {
        const inst = self.instances.getPtr(entity) orelse return null;
        return if (inst.weights.len > 0) inst.weights else null;
    }

    pub fn morphFor(self: *const State, entity: u32) ?[]const f32 {
        return self.weightsOf(entity);
    }

    pub fn timeOf(self: *const State, entity: u32) ?f64 {
        const inst = self.instances.getPtr(entity) orelse return null;
        const active = inst.active orelse return null;
        return active.time;
    }

    pub fn clipOf(self: *const State, entity: u32) ?usize {
        const inst = self.instances.getPtr(entity) orelse return null;
        const active = inst.active orelse return null;
        return active.anim;
    }

    pub fn speedOf(self: *const State, entity: u32) ?f64 {
        const inst = self.instances.getPtr(entity) orelse return null;
        return inst.speed;
    }

    pub fn poseFor(self: *const State, entity: u32) ?Pose {
        const inst = self.instances.getPtr(entity) orelse return null;
        const active = inst.active orelse return null;
        const a_frame = frameAt(active.time, active.pose_duration);
        if (inst.previous) |prev| {
            if (inst.fade_duration > 0 and inst.fade_remaining > 0) {
                const blend = std.math.clamp(1.0 - inst.fade_remaining / inst.fade_duration, 0.0, 1.0);
                return .{
                    .a_anim = prev.anim,
                    .a_frame = @floatCast(frameAt(prev.time, prev.pose_duration)),
                    .b_anim = active.anim,
                    .b_frame = @floatCast(a_frame),
                    .blend = @floatCast(blend),
                };
            }
        }
        return .{ .a_anim = active.anim, .a_frame = @floatCast(a_frame) };
    }

    pub fn eventsOf(self: *const State, entity: u32) []const []u8 {
        const inst = self.instances.getPtr(entity) orelse return &.{};
        return inst.queue.items;
    }

    pub fn clearEvents(self: *State, entity: u32) void {
        const inst = self.instances.getPtr(entity) orelse return;
        for (inst.queue.items) |name| self.allocator.free(name);
        inst.queue.clearRetainingCapacity();
    }

    pub fn remove(self: *State, entity: u32) void {
        if (self.instances.fetchRemove(entity)) |kv| {
            var inst = kv.value;
            self.freeInstance(&inst);
        }
    }

    pub fn step(self: *State, assets: *render_assets.State, dt: f64) void {
        var it = self.instances.valueIterator();
        while (it.next()) |inst| {
            if (inst.active) |*track| self.advanceWithEvents(inst, assets, track, dt);
            if (inst.previous) |*prev| advanceSilent(prev, dt * inst.speed);
            if (inst.fade_remaining > 0) {
                inst.fade_remaining -= dt;
                if (inst.fade_remaining <= 0) {
                    inst.fade_remaining = 0;
                    inst.previous = null;
                }
            }
        }
    }

    fn advanceWithEvents(self: *State, inst: *Instance, assets: *render_assets.State, track: *Track, dt: f64) void {
        if (track.done or dt <= 0 or inst.speed <= 0) return;
        if (track.duration <= 0) {
            track.time = 0;
            track.done = true;
            return;
        }
        var remaining = dt * inst.speed;
        if (!track.loop) {
            const old = track.time;
            const next = @min(old + remaining, track.duration);
            self.fireRange(inst, assets, inst.handle, track.anim, old, next);
            track.time = next;
            if (next >= track.duration) track.done = true;
            return;
        }
        var guard: usize = 0;
        while (remaining > 1e-9 and guard < 100000) : (guard += 1) {
            const old = track.time;
            const room = track.duration - old;
            if (room <= 1e-9) {
                track.time = 0;
                self.fireAtZero(inst, assets, inst.handle, track.anim);
                continue;
            }
            const take = @min(remaining, room);
            const next = old + take;
            self.fireRange(inst, assets, inst.handle, track.anim, old, next);
            remaining -= take;
            if (next >= track.duration - 1e-9) {
                track.time = 0;
                self.fireAtZero(inst, assets, inst.handle, track.anim);
            } else {
                track.time = next;
            }
        }
    }

    fn advanceSilent(track: *Track, delta: f64) void {
        if (track.done or delta <= 0) return;
        if (track.duration <= 0) {
            track.time = 0;
            track.done = true;
            return;
        }
        var remaining = delta;
        if (!track.loop) {
            track.time = @min(track.time + remaining, track.duration);
            if (track.time >= track.duration) track.done = true;
            return;
        }
        var guard: usize = 0;
        while (remaining > 1e-9 and guard < 100000) : (guard += 1) {
            const room = track.duration - track.time;
            if (room <= 1e-9) {
                track.time = 0;
                continue;
            }
            const take = @min(remaining, room);
            track.time += take;
            remaining -= take;
            if (track.time >= track.duration - 1e-9) track.time = 0;
        }
    }

    fn fireAtZero(self: *State, inst: *Instance, assets: *render_assets.State, handle: u32, anim: usize) void {
        for (assets.animEvents(handle, anim)) |marker| {
            if (marker.time <= 0) self.enqueue(inst, marker.name);
        }
    }

    fn fireRange(
        self: *State,
        inst: *Instance,
        assets: *render_assets.State,
        handle: u32,
        anim: usize,
        lo: f64,
        hi: f64,
    ) void {
        if (hi <= lo) return;
        for (assets.animEvents(handle, anim)) |marker| {
            if (marker.time > lo and marker.time <= hi) self.enqueue(inst, marker.name);
        }
    }

    fn enqueue(self: *State, inst: *Instance, name: []const u8) void {
        const copy = self.allocator.dupe(u8, name) catch return;
        inst.queue.append(self.allocator, copy) catch self.allocator.free(copy);
    }
};

// Maps clip time to raylib's whole/fractional keyframe space, matching
// the legacy handle Playback endpoint handling.
pub fn frameAt(time: f64, pose_duration: f64) f64 {
    if (pose_duration == 0) return 0;
    const end_frame: f64 = @as(f32, @floatCast(pose_duration)) * 60.0;
    const whole = @floor(end_frame);
    const clamped = @min(time, pose_duration);
    const frame = (clamped / pose_duration) * end_frame;
    if (frame > whole) return whole + (frame - whole) / (end_frame - whole);
    return frame;
}

const TestHooks = struct {
    var infos: [4]render_assets.ClipInfo = .{
        .{ .duration = 1.0, .pose_duration = 1.0 },
        .{ .duration = 2.0, .pose_duration = 2.0 },
        .{ .duration = 0.5, .pose_duration = 0.5 },
        .{ .duration = 0, .pose_duration = 0 },
    };

    fn count(_: *anyopaque, handle: u32) callconv(.c) c_int {
        return if (handle == 1) 4 else 0;
    }

    fn frame(_: *anyopaque, _: u32, _: c_int, _: f64) callconv(.c) void {}

    fn info(_: *anyopaque, handle: u32, anim: c_int, out: *render_assets.ClipInfo) bool {
        if (handle != 1 or anim < 0 or anim >= infos.len) return false;
        out.* = infos[@intCast(anim)];
        return true;
    }

    fn hooks() render_assets.AnimHooks {
        return .{
            .ctx = @ptrCast(&infos),
            .count = count,
            .frame = frame,
            .info = info,
        };
    }
};

fn testEnv() struct { st: *render_assets.State, anim: State } {
    const st = std.testing.allocator.create(render_assets.State) catch unreachable;
    st.* = render_assets.State.init(std.testing.allocator);
    return .{ .st = st, .anim = State.init(std.testing.allocator) };
}

test "playback speed, loop wrap, and one-shot hold" {
    const env = testEnv();
    defer std.testing.allocator.destroy(env.st);
    var st = env.st;
    defer st.deinit();
    var anim = env.anim;
    defer anim.deinit();
    st.setAnimHooks(TestHooks.hooks());

    try anim.play(1, 1, 1, .{ .loop = true }, st);
    try anim.play(2, 1, 0, .{ .loop = false, .speed = 2 }, st);
    try std.testing.expectEqual(@as(?usize, 1), anim.clipOf(1));
    try std.testing.expectApproxEqAbs(@as(f64, 2.0), anim.speedOf(2).?, 1e-9);
    anim.step(st, 0.5);
    try std.testing.expectApproxEqAbs(@as(f64, 0.5), anim.timeOf(1).?, 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 1.0), anim.timeOf(2).?, 1e-9);
    // One-shot clamps at duration and holds it.
    anim.step(st, 2.0);
    try std.testing.expectApproxEqAbs(@as(f64, 1.0), anim.timeOf(2).?, 1e-9);
    try std.testing.expect(anim.poseFor(2).?.a_frame > 0);
    // Loop wraps (2.0 duration).
    try std.testing.expectApproxEqAbs(@as(f64, 0.5), anim.timeOf(1).?, 1e-9);
}

test "crossfade blends previous into active clip" {
    const env = testEnv();
    defer std.testing.allocator.destroy(env.st);
    var st = env.st;
    defer st.deinit();
    var anim = env.anim;
    defer anim.deinit();
    st.setAnimHooks(TestHooks.hooks());

    try anim.play(1, 1, 0, .{ .loop = true }, st);
    anim.step(st, 0.25);
    try anim.play(1, 1, 1, .{ .loop = true, .fade = 1.0 }, st);
    // At start of fade: pure previous clip at its own time.
    {
        const p = anim.poseFor(1).?;
        try std.testing.expectEqual(@as(usize, 0), p.a_anim);
        try std.testing.expectEqual(@as(?usize, 1), p.b_anim);
        try std.testing.expectApproxEqAbs(@as(f32, 0), p.blend, 1e-6);
    }
    anim.step(st, 0.5);
    {
        const p = anim.poseFor(1).?;
        try std.testing.expectApproxEqAbs(@as(f32, 0.5), p.blend, 1e-6);
        try std.testing.expectApproxEqAbs(@as(f32, 30.0), p.b_frame, 0.05);
    }
    // Fade finishes: single active clip.
    anim.step(st, 0.5);
    const p = anim.poseFor(1).?;
    try std.testing.expectEqual(@as(?usize, null), p.b_anim);
    try std.testing.expectEqual(@as(usize, 1), p.a_anim);
}

test "animation events fire on crossing, wrap, and drain" {
    const env = testEnv();
    defer std.testing.allocator.destroy(env.st);
    var st = env.st;
    defer st.deinit();
    var anim = env.anim;
    defer anim.deinit();
    st.setAnimHooks(TestHooks.hooks());
    try st.setAnimEvents(1, 0, &.{
        .{ .time = 0.0, .name = "start" },
        .{ .time = 0.25, .name = "step" },
        .{ .time = 0.75, .name = "step" },
    });

    try anim.play(1, 1, 0, .{ .loop = true }, st);
    try std.testing.expectEqual(@as(usize, 1), anim.eventsOf(1).len);
    try std.testing.expectEqualStrings("start", anim.eventsOf(1)[0]);
    anim.clearEvents(1);
    anim.step(st, 0.30);
    try std.testing.expectEqual(@as(usize, 1), anim.eventsOf(1).len);
    try std.testing.expectEqualStrings("step", anim.eventsOf(1)[0]);
    anim.clearEvents(1);
    // Cross .75 and wrap through 0 in one step.
    anim.step(st, 0.75);
    try std.testing.expectEqual(@as(usize, 2), anim.eventsOf(1).len);
    try std.testing.expectEqualStrings("step", anim.eventsOf(1)[0]);
    try std.testing.expectEqualStrings("start", anim.eventsOf(1)[1]);
    anim.clearEvents(1);
    // Events are per entity: entity 2 has its own queue.
    try anim.play(2, 1, 0, .{ .loop = true }, st);
    try std.testing.expectEqual(@as(usize, 1), anim.eventsOf(2).len);
    try std.testing.expectEqual(@as(usize, 0), anim.eventsOf(1).len);
    // Fading-out clip does not fire events.
    anim.clearEvents(2);
    try anim.play(2, 1, 1, .{ .loop = true, .fade = 1.0 }, st);
    try std.testing.expectEqual(@as(usize, 0), anim.eventsOf(2).len);
}

test "morph weights and per-entity cleanup" {
    const env = testEnv();
    defer std.testing.allocator.destroy(env.st);
    var st = env.st;
    defer st.deinit();
    var anim = env.anim;
    defer anim.deinit();
    st.setAnimHooks(TestHooks.hooks());

    try anim.setWeights(7, 1, &.{ 0.25, 0.75 });
    try std.testing.expectEqualSlices(f32, &.{ 0.25, 0.75 }, anim.morphFor(7).?);
    try anim.setSpeed(7, 1, 0.5);
    try anim.play(7, 1, 0, .{ .loop = true }, st);
    try std.testing.expectApproxEqAbs(@as(f64, 0.5), anim.speedOf(7).?, 1e-9);
    anim.remove(7);
    try std.testing.expect(anim.morphFor(7) == null);
    try std.testing.expect(anim.clipOf(7) == null);
}

test "frameAt matches the legacy endpoint mapping" {
    const duration = 57.5 / 60.0;
    try std.testing.expectApproxEqAbs(@as(f64, 57.5), frameAt(57.25 / 60.0, duration), 1e-9);
    try std.testing.expectApproxEqAbs(@as(f64, 58), frameAt(duration, duration), 1e-9);
    try std.testing.expectEqual(@as(f64, 0), frameAt(2, 0));
}
