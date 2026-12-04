const std = @import("std");
// Generated with `zig translate-c vendor/janet/janet.h` (pinned janet 1.43.1).
const j = @import("janet_h.zig");
const c = j;

pub const ecs = @import("ecs.zig");
pub const fbl = @import("fbl.zig");
pub const janet = @import("janet_h.zig");
pub const jz = @import("jz.zig");
pub const input = @import("input.zig");
pub const input_api = @import("input_api.zig");
pub const render_stats = @import("render_stats.zig");
pub const render_stats_api = @import("render_stats_api.zig");
pub const scene_graph = @import("scene_graph.zig");
pub const scene_api = @import("scene_api.zig");
pub const render_assets = @import("render_assets.zig");
pub const render_assets_api = @import("render_assets_api.zig");
pub const ent_api = @import("ent_api.zig");
pub const draw = @import("draw.zig");
pub const draw_api = @import("draw_api.zig");
pub const game_api = @import("game_api.zig");
pub const lighting = @import("lighting.zig");
pub const lit_shader = @import("lit_shader.zig");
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

pub const BootOpts = struct {
    // Engine-owned editor stubs for the fbl.<ns> tree (vendored engine
    // files, not game scripts); overridable so games control the layout.
    fbl_lib: []const u8 = "scripts/lib",
};

pub const Engine = struct {
    env: [*c]c.JanetTable,
    // Owned by the engine; cfuns reach them through *_api.
    input: *input.State,
    render: *render_stats.State,
    scene: *scene_api.State,
    draw: *draw.Queue,
    game: *game_api.State,
    ent: *ent_api.State,
    assets: *render_assets.State,

    pub fn boot(opts: BootOpts) Error!Engine {
        if (c.janet_init() != 0) return error.JanetInitFailed;
        errdefer c.janet_deinit();
        const env = c.janet_core_env(null) orelse return error.JanetInitFailed;
        const st = fbl.allocator.create(input.State) catch return error.OutOfMemory;
        st.* = input.State.init(fbl.allocator);
        const rs = fbl.allocator.create(render_stats.State) catch return error.OutOfMemory;
        rs.* = .{};
        const sc = fbl.allocator.create(scene_api.State) catch return error.OutOfMemory;
        sc.* = scene_api.State.init(fbl.allocator);
        const dq = fbl.allocator.create(draw.Queue) catch return error.OutOfMemory;
        dq.* = draw.Queue.init(fbl.allocator);
        const gm = fbl.allocator.create(game_api.State) catch return error.OutOfMemory;
        gm.* = game_api.State.init(fbl.allocator);
        // Assets before entities: new! wires mesh handles into the store.
        const ra = fbl.allocator.create(render_assets.State) catch return error.OutOfMemory;
        ra.* = render_assets.State.init(fbl.allocator);
        const en = fbl.allocator.create(ent_api.State) catch return error.OutOfMemory;
        en.* = ent_api.State.init(fbl.allocator, ra);
        // The fbl.<ns> stubs must be importable before the api modules
        // bind the real cfuns into them.
        try fbl.importAll(env, opts.fbl_lib);
        try input_api.register(env, st);
        try render_stats_api.register(env, rs);
        try scene_api.register(env, sc);
        try draw_api.register(env, dq);
        try game_api.register(env, gm);
        try ent_api.register(env, en);
        try render_assets_api.register(env, ra);
        return .{ .env = env, .input = st, .render = rs, .scene = sc, .draw = dq, .game = gm, .ent = en, .assets = ra };
    }

    pub fn shutdown(self: Engine) void {
        input_api.clearRegistered(self.input);
        self.input.deinit();
        fbl.allocator.destroy(self.input);
        render_stats_api.clearRegistered(self.render);
        fbl.allocator.destroy(self.render);
        scene_api.clearRegistered(self.scene);
        self.scene.deinit();
        fbl.allocator.destroy(self.scene);
        draw_api.clearRegistered(self.draw);
        self.draw.deinit();
        fbl.allocator.destroy(self.draw);
        game_api.clearRegistered(self.game);
        self.game.deinit();
        fbl.allocator.destroy(self.game);
        // Entities release mesh handles first; remaining assets free via
        // the loader's unload hook (host-side raylib models).
        ent_api.clearRegistered(self.ent);
        self.ent.deinit();
        fbl.allocator.destroy(self.ent);
        render_assets_api.clearRegistered(self.assets);
        self.assets.deinit();
        fbl.allocator.destroy(self.assets);
        c.janet_deinit();
    }

    // Engine loop step (fixed-timestep physics lands with the phys
    // session): the game hook ticks with the raw delta, then active
    // scenes update with their delta factors and the deferred scene
    // transition applies. Script errors surface as eval errors.
    pub fn runFrame(self: Engine, dt_raw: f64) Error!void {
        self.game.frame += 1;
        try self.game.tick(self.game.frame, dt_raw);
        try self.scene.step(self.game.frame, dt_raw);
    }

    pub fn shouldQuit(self: Engine) bool {
        return self.game.shouldQuit();
    }

    pub fn eval(self: Engine, source: [:0]const u8) Error!c.Janet {
        var out: c.Janet = undefined;
        if (c.janet_dostring(self.env, source.ptr, "eval", &out) != 0) {
            fbl.logError(source, out);
            return error.EvalFailed;
        }
        return out;
    }

    // Thin main contract: hosts evaluate scripts/<main>.janet at boot.
    // Janet's slurp reads the file so the same call works on the web
    // build (emscripten virtual FS) and native.
    pub fn evalFile(self: Engine, path: []const u8) Error!c.Janet {
        var buf: [1024]u8 = undefined;
        const src = std.fmt.bufPrintZ(&buf, "(slurp \"{s}\")", .{path}) catch return error.OutOfMemory;
        const raw = try self.eval(src);
        // janet's slurp gives a mutable buffer; convert once.
        const text = c.janet_to_string(raw);
        var pbuf: [1024]u8 = undefined;
        const zpath = std.fmt.bufPrintZ(&pbuf, "{s}", .{path}) catch return error.OutOfMemory;
        var out: c.Janet = undefined;
        if (c.janet_dostring(self.env, text, zpath.ptr, &out) != 0) {
            fbl.logError(path, out);
            return error.EvalFailed;
        }
        return out;
    }

    pub fn evalBoolean(self: Engine, source: [:0]const u8) Error!bool {
        return c.janet_truthy(try self.eval(source)) != 0;
    }

    // Hosts extend the env with game cfuns in their setup hook; members
    // of a dotted name bind as one symbol (the game's own tree, no fbl.*).
    // func is a plain Zig fn marshaled via jz.cfun; engine internals bind
    // raw cfuns with janet_def directly.
    //
    // jz.cfun limits (see src/jz.zig):
    //   params:  []const u8 (any value as bytes), f64, i32, bool;
    //            compound data ([x y z], tables) needs j.Janet passthrough
    //   returns: void (nil), bool, i32, f64; structs/strings need j.Janet
    //   arity:   fixed to the param count (no optional/variadic/kwargs)
    //   errors:  no error returns — panic with janet_panic or return data;
    //            janet_panic longjmps past pending defers
    //   slices:  extracted bytes are janet-GC-owned; copy if kept past
    //            the call
    pub fn define(self: Engine, comptime name: [:0]const u8, comptime func: anytype, doc: [:0]const u8) void {
        j.janet_def(self.env, name, j.janet_wrap_cfunction(jz.cfun(name, func)), doc);
    }
};

pub const janet_version = c.JANET_VERSION;

test "hosts define game cfuns through the setup hook surface" {
    const engine = try Engine.boot(.{});
    defer engine.shutdown();
    engine.define("hello/double", double, "(hello/double n)\n\nDoubles a number.");
    const r = try engine.eval("(hello/double 21)");
    try std.testing.expectEqual(@as(c_int, 42), c.janet_unwrap_integer(r));
}

fn double(n: i32) i32 {
    return n * 2;
}

fn silent(v: []const u8) void {
    _ = v;
}

test "boot evaluates expressions" {
    const engine = try Engine.boot(.{});
    defer engine.shutdown();
    const result = try engine.eval("(+ 40 2)");
    try std.testing.expectEqual(@as(c_int, 42), c.janet_unwrap_integer(result));
}

test "input cfuns configure bindings and query actions" {
    const engine = try Engine.boot(.{});
    defer engine.shutdown();
    _ = try engine.eval(
        "(fbl.input/configure {:key->action {87 :forward 71 :toggle} :button->action {1 :fire} :axis-index->action {5 :fire}})",
    );

    const none = try engine.eval("(tuple (fbl.input/pressed? :forward) (fbl.input/just-pressed? :forward))");
    try std.testing.expectEqual(@as(c_int, 0), c.janet_truthy(c.janet_unwrap_tuple(none)[0]));
    try std.testing.expectEqual(@as(c_int, 0), c.janet_truthy(c.janet_unwrap_tuple(none)[1]));

    // The device feed is engine-internal (the renderer adapter); games
    // only see the action queries from the repl-side, plus configure
    // invalid-state errors below.
    engine.input.poll(.{ .keys = &.{87} });
    const on = try engine.eval("(tuple (fbl.input/pressed? :forward) (fbl.input/just-pressed? :forward))");
    try std.testing.expectEqual(@as(c_int, 1), c.janet_truthy(c.janet_unwrap_tuple(on)[0]));
    try std.testing.expectEqual(@as(c_int, 1), c.janet_truthy(c.janet_unwrap_tuple(on)[1]));
    engine.input.endFrame();
    const after = try engine.eval("(fbl.input/just-pressed? :forward)");
    try std.testing.expectEqual(@as(c_int, 0), c.janet_truthy(after));
}

test "render cfun returns the last published frame snapshot" {
    const engine = try Engine.boot(.{});
    defer engine.shutdown();

    const empty = try engine.eval("(length (fbl.render/stats))");
    try std.testing.expectEqual(@as(c_int, 4), c.janet_unwrap_integer(empty));

    engine.render.setMeshes(2);
    engine.render.beginFrame();
    engine.render.recordMesh(85152);
    // Pre-publication queries see the previous (empty) snapshot.
    const before = try engine.eval("((fbl.render/stats) :draw-calls)");
    try std.testing.expectEqual(@as(c_int, 0), c.janet_unwrap_integer(before));
    engine.render.endFrame(1239);

    const stats = try engine.eval("(fbl.render/stats)");
    try std.testing.expectEqual(@as(c_int, 1239), c.janet_unwrap_integer(c.janet_get(stats, c.janet_ckeywordv("fps"))));
    try std.testing.expectEqual(@as(c_int, 1), c.janet_unwrap_integer(c.janet_get(stats, c.janet_ckeywordv("draw-calls"))));
    try std.testing.expectEqual(@as(c_int, 85152), c.janet_unwrap_integer(c.janet_get(stats, c.janet_ckeywordv("triangles"))));
    try std.testing.expectEqual(@as(c_int, 2), c.janet_unwrap_integer(c.janet_get(stats, c.janet_ckeywordv("meshes"))));
}

test "input cfuns reject invalid configs and unknown actions" {
    const engine = try Engine.boot(.{});
    defer engine.shutdown();
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.input/configure {:button->action {1 :fire}})"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.input/configure {:key->action {87 :fire :a 87}})"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.input/configure {:key->action {87 1}})"));
    _ = try engine.eval("(fbl.input/configure {:key->action {87 :forward}})");
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.input/pressed? :missing)"));
    // Unknown module: the fbl module tree does not leak bare aliases.
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.config :bad :key->action)"));
}

test "script errors propagate without crashing the engine" {
    const engine = try Engine.boot(.{});
    defer engine.shutdown();
    try std.testing.expectError(error.EvalFailed, engine.eval("(error \"boom\")"));
    // Compile errors and stub calls fail as eval errors too...
    try std.testing.expectError(error.EvalFailed, engine.eval("(missing-fn)"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.scene/register! :stub)"));
    // ...and the engine stays alive and evaluates afterwards.
    const alive = try engine.eval("(+ 40 2)");
    try std.testing.expectEqual(@as(c_int, 42), c.janet_unwrap_integer(alive));
}

test "evalFile runs the hello-main script through the fbl bridge" {
    const engine = try Engine.boot(.{});
    defer engine.shutdown();
    // Game cfuns come from the host setup hook; mirror it so the script
    // under test sees the same env the real host provides.
    engine.define("hello/log", silent, "(hello/log v)\n\nTest no-op.");
    _ = try engine.evalFile("examples/hello-main/scripts/main.janet");
    // The configured action resolves through fbl.input; no device feed
    // ran, so the action just reads false.
    const quit = try engine.eval("(fbl.input/pressed? :quit)");
    try std.testing.expect(c.janet_truthy(quit) == 0);
    try std.testing.expectError(error.EvalFailed, engine.evalFile("scripts/missing.janet"));
}
