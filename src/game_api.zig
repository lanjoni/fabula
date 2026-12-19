const std = @import("std");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");

// The fbl.game/ loop cfuns (docs/protocol.md game/): the single
// per-frame hook runs with the raw frame delta (scene delta factors do
// not apply); frame exposes the engine frame counter; quit asks the
// host to stop the loop.
//
// Like the scene callbacks, the hook runs outside any Janet frame and
// goes through janet_pcall.

var registered: ?*State = null;

pub fn register(env: [*c]j.JanetTable, s: *State) fbl.Error!void {
    registered = s;
    const mod = try fbl.module(env, "game");
    j.janet_def(
        mod,
        "set-update!",
        j.janet_wrap_cfunction(&cfunSetUpdate),
        "(fbl.game/set-update! fn)\n\nInstall the per-frame hook. fn runs every frame with {:frame n :delta dt} (dt = global time-scaled frame delta; scene delta factors do not apply to this hook). Called before the active scenes' updates.",
    );
    j.janet_def(
        mod,
        "set-time-scale!",
        j.janet_wrap_cfunction(&cfunSetTimeScale),
        "(fbl.game/set-time-scale! factor)\n\nScale engine time for the next frame. Use 0 to pause, 0.5 for slow motion, or 1 for normal speed. The same scaled delta reaches the game hook, scene updates, physics, camera damping, and animation playback. Input, drawing, and the frame counter keep running.",
    );
    j.janet_def(
        mod,
        "time-scale",
        j.janet_wrap_cfunction(&cfunTimeScale),
        "(fbl.game/time-scale) -> n\n\nCurrent global time scale (default 1).",
    );
    j.janet_def(
        mod,
        "frame",
        j.janet_wrap_cfunction(&cfunFrame),
        "(fbl.game/frame)\n\nCurrent engine frame counter.",
    );
    j.janet_def(
        mod,
        "quit",
        j.janet_wrap_cfunction(&cfunQuit),
        "(fbl.game/quit)\n\nAsk the host to stop the game loop (takes effect after the current frame).",
    );
    // Re-merge so the merged prefix bindings see the cfuns just bound.
    try fbl.merge(env, "game");
}

pub fn clearRegistered(s: *State) void {
    if (registered == s) registered = null;
}

pub const State = struct {
    allocator: std.mem.Allocator,
    // GC-rooted hook fn (nil when unset).
    update_fn: ?j.Janet = null,
    frame: i64 = 0,
    quit: bool = false,
    time_scale: f64 = 1.0,
    // Effective delta used for the last frame (raw delta times the time
    // scale); the host reuses it for camera ticks and animation playback.
    last_delta: f64 = 0,

    pub fn init(allocator: std.mem.Allocator) State {
        return .{ .allocator = allocator };
    }

    pub fn deinit(self: *State) void {
        self.clearUpdate();
        self.* = undefined;
    }

    pub fn clearUpdate(self: *State) void {
        if (self.update_fn) |v| _ = j.janet_gcunroot(v);
        self.update_fn = null;
    }

    // Called by the engine loop before the scene updates.
    pub fn tick(self: *State, frame: i64, dt_raw: f64) fbl.Error!void {
        self.frame = frame;
        var out: j.Janet = undefined;
        if (self.update_fn) |fnv| {
            const arg = tickArg(frame, dt_raw);
            j.janet_gcroot(arg);
            defer _ = j.janet_gcunroot(arg);
            const argv = [_]j.Janet{arg};
            const fun = j.janet_unwrap_function(fnv);
            const sig = j.janet_pcall(fun, 1, &argv, &out, null);
            if (sig != @as(j.JanetSignal, @intCast(j.JANET_SIGNAL_OK))) {
                fbl.logError("game update hook", out);
                return error.EvalFailed;
            }
        }
    }

    pub fn shouldQuit(self: *const State) bool {
        return self.quit;
    }

    pub fn scaleDeltaRaw(self: *const State, raw: f64) f64 {
        return raw * self.time_scale;
    }

    pub fn scaleDelta(self: *State, raw: f64) f64 {
        self.last_delta = self.scaleDeltaRaw(raw);
        return self.last_delta;
    }
};

fn tickArg(frame: i64, delta: f64) j.Janet {
    const kf = j.janet_ckeywordv("frame");
    const kd = j.janet_ckeywordv("delta");
    const s = j.janet_struct_begin(2);
    j.janet_struct_put(s, kf, j.janet_wrap_integer(@intCast(@min(frame, std.math.maxInt(i32)))));
    j.janet_struct_put(s, kd, j.janet_wrap_number(delta));
    return j.janet_wrap_struct(j.janet_struct_end(s));
}

fn cfunSetUpdate(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = registered orelse j.janet_panic("game state not initialized");
    if (j.janet_checktype(argv[0], j.JANET_FUNCTION) == 0)
        j.janet_panic("fbl.game/set-update! expects a function");
    st.clearUpdate();
    j.janet_gcroot(argv[0]);
    st.update_fn = argv[0];
    return j.janet_wrap_nil();
}

fn cfunFrame(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    _ = argc;
    _ = argv;
    const st = registered orelse j.janet_panic("game state not initialized");
    return j.janet_wrap_number(@floatFromInt(st.frame));
}

fn cfunQuit(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    _ = argc;
    _ = argv;
    const st = registered orelse j.janet_panic("game state not initialized");
    st.quit = true;
    return j.janet_wrap_nil();
}

fn cfunSetTimeScale(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = registered orelse j.janet_panic("game state not initialized");
    if (j.janet_checktype(argv[0], j.JANET_NUMBER) == 0)
        j.janet_panic("fbl.game/set-time-scale! expects a number");
    const factor = j.janet_unwrap_number(argv[0]);
    if (!(std.math.isFinite(factor) and factor >= 0))
        j.janet_panic("fbl.game/set-time-scale!: factor must be a finite number >= 0");
    st.time_scale = factor;
    return j.janet_wrap_nil();
}

fn cfunTimeScale(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    _ = argc;
    _ = argv;
    const st = registered orelse j.janet_panic("game state not initialized");
    return j.janet_wrap_number(st.time_scale);
}

test "game hook ticks with raw delta; quit flips the flag" {
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.game/set-update! 5)"));

    var last: struct { frame: i64 = 0, delta: f64 = 0 } = .{};
    _ = &last;
    engine.define("t/note", note, "(t/note frame delta)\n\nTest spy.");
    var noted = Note{ .frame = 0, .delta = 0 };
    noted_ptr = &noted;
    _ = try engine.eval("(fbl.game/set-update! (fn [a] (t/note (a :frame) (a :delta))))");
    try engine.game.tick(7, 0.25);
    try std.testing.expectEqual(@as(i64, 7), engine.game.frame);
    try std.testing.expectEqual(@as(i64, 7), noted.frame);
    try std.testing.expect(noted.delta > 0.249 and noted.delta < 0.251);
    try std.testing.expect(engine.evalBoolean("(fbl.game/frame)") catch false);

    _ = try engine.eval("(fbl.game/quit)");
    try std.testing.expect(engine.game.shouldQuit());
}

const Note = struct { frame: i64, delta: f64 };
var noted_ptr: ?*Note = null;

fn note(v: j.Janet, w: j.Janet) void {
    if (noted_ptr) |p| {
        p.frame = @intFromFloat(j.janet_unwrap_number(v));
        p.delta = j.janet_unwrap_number(w);
    }
}

test "global time scale coordinates hook, scenes, physics, and host delta" {
    const testing = std.testing;
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    _ = try engine.eval(
        \\(fbl.phys/set-gravity! [0 0 0])
        \\(def body (fbl.phys/body-add! {:origin :body :shape {:kind :sphere :size [0.5]}}))
        \\(fbl.phys/set-velocity! body [2 0 0])
        \\(def seen @{:game 0 :scene 0})
        \\(fbl.game/set-update! (fn [a] (put seen :game (a :delta))))
        \\(fbl.scene/register! {:s {:update (fn [a] (put seen :scene (a :delta)))}} {:start-only [:s]})
    );
    try testing.expect(try engine.evalBoolean("(= (fbl.game/time-scale) 1)"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.game/set-time-scale! -1)"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.game/set-time-scale! :fast)"));
    _ = try engine.eval("(fbl.game/set-time-scale! 0.5)");

    // First frame boots the scene at the end; the hook and physics see
    // the scaled delta from the start.
    try engine.runFrame(0.1);
    try testing.expectApproxEqAbs(@as(f64, 0.05), engine.lastDelta(), 1e-9);
    try testing.expect(try engine.evalBoolean("(< (math/abs (- (seen :game) 0.05)) 1e-9)"));
    try testing.expect(try engine.evalBoolean("(= (seen :scene) 0)"));
    const moved_after_first = try engine.eval("(get (fbl.phys/body-pos body) 0)");
    try testing.expect(c_unwrap_number(moved_after_first) > 0.05);

    // Second frame: scenes receive the scaled delta too, and physics
    // advances by the same amount of scaled time.
    try engine.runFrame(0.1);
    try testing.expect(try engine.evalBoolean("(< (math/abs (- (seen :scene) 0.05)) 1e-9)"));
    const moved_after_second = try engine.eval("(get (fbl.phys/body-pos body) 0)");
    try testing.expect(c_unwrap_number(moved_after_second) > c_unwrap_number(moved_after_first));

    // Pause: deltas become zero, physics stops, frames still advance.
    _ = try engine.eval("(fbl.game/set-time-scale! 0)");
    try engine.runFrame(0.1);
    try engine.runFrame(0.1);
    try testing.expectEqual(@as(f64, 0), engine.lastDelta());
    try testing.expect(try engine.evalBoolean("(= (seen :game) 0)"));
    try testing.expect(try engine.evalBoolean("(= (seen :scene) 0)"));
    const paused_x = try engine.eval("(get (fbl.phys/body-pos body) 0)");
    try testing.expectApproxEqAbs(c_unwrap_number(moved_after_second), c_unwrap_number(paused_x), 1e-6);
    const frame = try engine.eval("(fbl.game/frame)");
    try testing.expect(c_unwrap_number(frame) >= 4);

    // Fast-forward also reaches physics.
    _ = try engine.eval("(fbl.game/set-time-scale! 2)");
    try engine.runFrame(0.05);
    try testing.expectApproxEqAbs(@as(f64, 0.1), engine.lastDelta(), 1e-9);
    const fast_x = try engine.eval("(get (fbl.phys/body-pos body) 0)");
    try testing.expect(c_unwrap_number(fast_x) > c_unwrap_number(paused_x));
}

fn c_unwrap_number(v: j.Janet) f64 {
    return j.janet_unwrap_number(v);
}
