const std = @import("std");
// Generated with `zig translate-c vendor/janet/janet.h` (pinned janet 1.43.1).
const c = @import("janet_h.zig");

pub const ecs = @import("ecs.zig");
pub const input = @import("input.zig");
pub const input_api = @import("input_api.zig");
pub const render_stats = @import("render_stats.zig");
pub const render_stats_api = @import("render_stats_api.zig");
pub const lighting = @import("lighting.zig");
pub const camera = @import("camera.zig");
pub const systems = @import("systems.zig");
pub const render_batch = @import("render_batch.zig");
pub const render_shadow = @import("render_shadow.zig");
pub const physics = @import("physics.zig");
pub const nav = @import("nav.zig");

// Keep all engine-module decls (and their tests) compiled into the test
// build even when unreferenced.
test {
    std.testing.refAllDecls(@This());
}

pub const Error = error{ JanetInitFailed, EvalFailed, OutOfMemory };

pub const Engine = struct {
    env: [*c]c.JanetTable,
    // Owned by the engine; cfuns reach them through *_api.
    input: *input.State,
    render: *render_stats.State,

    pub fn boot() Error!Engine {
        if (c.janet_init() != 0) return error.JanetInitFailed;
        errdefer c.janet_deinit();
        const env = c.janet_core_env(null) orelse return error.JanetInitFailed;
        const st = std.heap.c_allocator.create(input.State) catch return error.OutOfMemory;
        st.* = input.State.init(std.heap.c_allocator);
        const rs = std.heap.c_allocator.create(render_stats.State) catch return error.OutOfMemory;
        rs.* = .{};
        input_api.register(env, st);
        render_stats_api.register(env, rs);
        return .{ .env = env, .input = st, .render = rs };
    }

    pub fn shutdown(self: Engine) void {
        input_api.clearRegistered(self.input);
        self.input.deinit();
        std.heap.c_allocator.destroy(self.input);
        render_stats_api.clearRegistered(self.render);
        std.heap.c_allocator.destroy(self.render);
        c.janet_deinit();
    }

    pub fn eval(self: Engine, source: []const u8) Error!c.Janet {
        var out: c.Janet = undefined;
        if (c.janet_dostring(self.env, source.ptr, "eval", &out) != 0) {
            return error.EvalFailed;
        }
        return out;
    }

    pub fn evalBoolean(self: Engine, source: []const u8) Error!bool {
        return c.janet_truthy(try self.eval(source)) != 0;
    }
};

pub const janet_version = c.JANET_VERSION;

test "boot evaluates expressions" {
    const engine = try Engine.boot();
    defer engine.shutdown();
    const result = try engine.eval("(+ 40 2)");
    try std.testing.expectEqual(@as(c_int, 42), c.janet_unwrap_integer(result));
}

test "input cfuns configure bindings and query actions" {
    const engine = try Engine.boot();
    defer engine.shutdown();
    _ = try engine.eval(
        "(input/configure {:key->action {87 :forward 71 :toggle} :button->action {1 :fire} :axis-index->action {5 :fire}})",
    );

    const none = try engine.eval("(tuple (input/pressed? :forward) (input/just-pressed? :forward))");
    try std.testing.expectEqual(@as(c_int, 0), c.janet_truthy(c.janet_unwrap_tuple(none)[0]));
    try std.testing.expectEqual(@as(c_int, 0), c.janet_truthy(c.janet_unwrap_tuple(none)[1]));

    // The device feed is engine-internal (the renderer adapter); games
    // only see the action queries from the repl-side, plus configure
    // invalid-state errors below.
    engine.input.poll(.{ .keys = &.{87} });
    const on = try engine.eval("(tuple (input/pressed? :forward) (input/just-pressed? :forward))");
    try std.testing.expectEqual(@as(c_int, 1), c.janet_truthy(c.janet_unwrap_tuple(on)[0]));
    try std.testing.expectEqual(@as(c_int, 1), c.janet_truthy(c.janet_unwrap_tuple(on)[1]));
    engine.input.endFrame();
    const after = try engine.eval("(input/just-pressed? :forward)");
    try std.testing.expectEqual(@as(c_int, 0), c.janet_truthy(after));
}

test "render cfun returns the last published frame snapshot" {
    const engine = try Engine.boot();
    defer engine.shutdown();

    const empty = try engine.eval("(length (render/stats))");
    try std.testing.expectEqual(@as(c_int, 4), c.janet_unwrap_integer(empty));

    engine.render.setMeshes(2);
    engine.render.beginFrame();
    engine.render.recordMesh(85152);
    // Pre-publication queries see the previous (empty) snapshot.
    const before = try engine.eval("((render/stats) :draw-calls)");
    try std.testing.expectEqual(@as(c_int, 0), c.janet_unwrap_integer(before));
    engine.render.endFrame(1239);

    const stats = try engine.eval("(render/stats)");
    try std.testing.expectEqual(@as(c_int, 1239), c.janet_unwrap_integer(c.janet_get(stats, c.janet_ckeywordv("fps"))));
    try std.testing.expectEqual(@as(c_int, 1), c.janet_unwrap_integer(c.janet_get(stats, c.janet_ckeywordv("draw-calls"))));
    try std.testing.expectEqual(@as(c_int, 85152), c.janet_unwrap_integer(c.janet_get(stats, c.janet_ckeywordv("triangles"))));
    try std.testing.expectEqual(@as(c_int, 2), c.janet_unwrap_integer(c.janet_get(stats, c.janet_ckeywordv("meshes"))));
}

test "input cfuns reject invalid configs and unknown actions" {
    const engine = try Engine.boot();
    defer engine.shutdown();
    try std.testing.expectError(error.EvalFailed, engine.eval("(input/configure {:button->action {1 :fire}})"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(input/configure {:key->action {87 :fire :a 87}})"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(config :bad :key->action)"));
    _ = try engine.eval("(input/configure {:key->action {87 :forward}})");
    try std.testing.expectError(error.EvalFailed, engine.eval("(input/pressed? :missing)"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(input/configure {:key->action {87 1}})"));
}
