// Shared host harness (docs/protocol.md "Host harness"): the only Zig a
// game writes is one host.run call. Owns window + present, device feeds
// (keys/buttons/axes -> fbl.input, pointer deltas -> the harness orbit
// camera until the fbl.camera cfuns land), the engine boot, the
// per-frame engine loop (game hook -> scene updates -> deferred
// transitions -> input post-update) and the FABULA_* debug knobs
// (FABULA_SHOT, FABULA_MAXFPS). Physics steps and :mesh auto-draw
// arrive with their sessions.
const std = @import("std");
const eng = @import("engine");
const rl = @import("raylib_h");

extern fn getenv(name: [*:0]const u8) ?[*:0]u8;
// raylib holds the 2D batch until EndDrawing flushes; the FABULA_SHOT
// gate needs the pixels on screen already.
extern fn rlDrawRenderBatchActive() void;

pub const Opts = struct {
    title: [:0]const u8,
    // Game script root: the game decides where its scripts live. Imports
    // resolve under it (module path template <scripts>/:all:.janet) and
    // main defaults to <scripts>/main.janet — no magic paths.
    scripts: []const u8 = "scripts",
    main: ?[]const u8 = null,
    // Engine-owned fbl.<ns> editor stubs (vendored engine files).
    fbl_lib: []const u8 = "scripts/lib",
    // Host hook after boot, before the main script evals: registers game
    // cfuns (Engine.define) against the game's own namespace.
    setup: ?*const fn (*eng.Engine) anyerror!void = null,
    width: c_int = 960,
    height: c_int = 600,
    clear_color: rl.Color = rl.SKYBLUE,
    // Harness orbit camera default; scripts re-point it when the
    // fbl.camera cfuns land.
    camera_dist: f32 = 20,
};

// FABULA_MAXFPS=<n> overrides the 60 fps cap; 0 uncaps (raylib target 0).
fn targetFps() c_int {
    const v = getenv("FABULA_MAXFPS") orelse return 60;
    return std.fmt.parseInt(c_int, std.mem.span(v), 10) catch 60;
}

const Shot = struct {
    frames: usize,
    path: [:0]const u8,
};

fn shotArgs() ?Shot {
    const v = getenv("FABULA_SHOT") orelse return null;
    const text = std.mem.span(v);
    const comma = std.mem.indexOfScalar(u8, text, ',') orelse return null;
    const frames = std.fmt.parseInt(usize, text[0..comma], 10) catch return null;
    return .{ .frames = frames, .path = text[comma + 1 ..] };
}

fn fpsDebugEnabled() bool {
    const v = getenv("FABULA_FPS") orelse return false;
    return std.mem.eql(u8, std.mem.span(v), "1");
}

fn toV3(v: eng.camera.Vec3) rl.Vector3 {
    return .{ .x = v[0], .y = v[1], .z = v[2] };
}

fn toColor(c: [4]u8) rl.Color {
    return .{ .r = c[0], .g = c[1], .b = c[2], .a = c[3] };
}

pub fn run(opts: Opts) !void {
    const shot = shotArgs();

    var e = try eng.Engine.boot(.{ .fbl_lib = opts.fbl_lib });
    defer e.shutdown();
    if (opts.setup) |setup| try setup(&e);

    // Imports resolve under the game's script root; main defaults there.
    var pbuf: [512]u8 = undefined;
    const path_insert = std.fmt.bufPrintZ(&pbuf, "(array/insert module/paths 0 [\"{s}/:all:.janet\" :source nil])", .{opts.scripts}) catch return error.OutOfMemory;
    _ = try e.eval(path_insert);
    var mbuf: [512]u8 = undefined;
    const main = opts.main orelse (std.fmt.bufPrint(&mbuf, "{s}/main.janet", .{opts.scripts}) catch return error.OutOfMemory);
    // Script errors print their value through the engine's eval path and
    // surface here as an error — never as a crash.
    _ = try e.evalFile(main);

    rl.InitWindow(opts.width, opts.height, opts.title.ptr);
    defer rl.CloseWindow();
    rl.SetTargetFPS(targetFps());

    var orbit = eng.camera.Orbit{ .dist = opts.camera_dist };

    // Device adapter state: held key/button codes and axis values, read
    // fresh every frame below.
    var held_keys: [384]u32 = undefined;
    var key_count: usize = 0;
    var held_buttons: [8]u32 = undefined;
    var button_count: usize = 0;
    var axes: [16]f32 = .{0} ** 16;

    var frames: usize = 0;
    while (!rl.WindowShouldClose() and !e.shouldQuit()) {
        key_count = 0;
        for (0..held_keys.len) |code| {
            if (rl.IsKeyDown(@intCast(code))) {
                held_keys[key_count] = @intCast(code);
                key_count += 1;
            }
        }
        button_count = 0;
        for (0..held_buttons.len) |b| {
            if (rl.IsMouseButtonDown(@intCast(b))) {
                held_buttons[button_count] = @intCast(b);
                button_count += 1;
            }
        }
        if (rl.IsGamepadAvailable(0)) {
            const reported = rl.GetGamepadAxisCount(0);
            const n: usize = if (reported <= 0) 0 else @min(@as(usize, @intCast(reported)), axes.len);
            for (0..n) |i| {
                axes[i] = rl.GetGamepadAxisMovement(0, @intCast(i));
            }
        } else {
            @memset(&axes, 0);
        }
        e.input.poll(.{
            .keys = held_keys[0..key_count],
            .buttons = held_buttons[0..button_count],
            .axes = &axes,
        });

        // Pointer deltas feed the harness orbit camera (fbl.camera
        // cfuns land later; the feed is already harness-owned per the
        // protocol's device-feed contract).
        if (rl.IsMouseButtonDown(rl.MOUSE_BUTTON_LEFT)) {
            const d = rl.GetMouseDelta();
            orbit.rotate(d.x, d.y);
        }
        orbit.zoom(rl.GetMouseWheelMove());

        // Engine loop: game hook -> scene updates + deferred
        // transitions. Script errors fail the frame, not the engine.
        try e.runFrame(@floatCast(rl.GetFrameTime()));

        // Protocol: just-pressed flags clear at end of frame, after the
        // update callbacks.
        e.input.endFrame();

        e.render.beginFrame();

        rl.BeginDrawing();
        defer rl.EndDrawing();
        rl.ClearBackground(opts.clear_color);

        const cam = rl.Camera{
            .position = toV3(orbit.position()),
            .target = toV3(orbit.target),
            .up = .{ .x = 0, .y = 1, .z = 0 },
            .fovy = 50.0,
            .projection = rl.CAMERA_PERSPECTIVE,
        };
        rl.BeginMode3D(cam);
        for (e.draw.items.items) |item| {
            const col = toColor(item.color);
            switch (item.kind) {
                .cube => rl.DrawCube(toV3(item.pos), item.params[0] * 2, item.params[1] * 2, item.params[2] * 2, col),
                .cube_wires => rl.DrawCubeWires(toV3(item.pos), item.params[0] * 2, item.params[1] * 2, item.params[2] * 2, col),
                .sphere => rl.DrawSphere(toV3(item.pos), item.params[0], col),
                .sphere_wires => rl.DrawSphereWires(toV3(item.pos), item.params[0], 16, 16, col),
                .capsule => rl.DrawCapsule(
                    .{ .x = item.pos[0], .y = item.pos[1] - item.params[0], .z = item.pos[2] },
                    .{ .x = item.pos[0], .y = item.pos[1] + item.params[0], .z = item.pos[2] },
                    item.params[1],
                    8,
                    8,
                    col,
                ),
                .cylinder => rl.DrawCylinder(toV3(item.pos), item.params[1], item.params[1], item.params[0] * 2, 16, col),
                .plane => rl.DrawPlane(toV3(item.pos), .{ .x = item.params[0] * 2, .y = item.params[1] * 2 }, col),
                .grid => rl.DrawGrid(@intFromFloat(item.params[0]), item.params[1]),
                .text => {}, // 2D overlay pass below
            }
        }
        // Engine auto-draw of :mesh entities arrives with the ent/render
        // session; the queue flushes before it (overlay batch per the
        // protocol's call-sequence ordering).
        rl.EndMode3D();

        // 2D overlay pass: text queued from scripts.
        for (e.draw.items.items) |item| {
            if (item.kind == .text) {
                rl.DrawText(item.text.ptr, @intFromFloat(item.params[0]), @intFromFloat(item.params[1]), @intFromFloat(item.params[2]), toColor(item.color));
            }
        }

        // FPS readout is a dev aid, opt-in per run (FABULA_FPS=1):
        // games own their HUD — scripts draw what they want via
        // fbl.draw/text! + fbl.render/stats; the harness imposes
        // nothing.
        if (fpsDebugEnabled()) {
            var fps_buf: [16]u8 = undefined;
            const fps_label = std.fmt.bufPrintZ(&fps_buf, "FPS: {d}", .{rl.GetFPS()}) catch "FPS";
            const fps_w = rl.MeasureText(fps_label.ptr, 18);
            rl.DrawText(fps_label.ptr, opts.width - fps_w - 10, 10, 18, rl.DARKGREEN);
        }

        e.draw.clear();
        e.render.endFrame(@intCast(@max(0, rl.GetFPS())));

        frames += 1;
        if (shot) |s| {
            if (frames >= s.frames) {
                rlDrawRenderBatchActive();
                rl.TakeScreenshot(s.path.ptr);
                break;
            }
        }
    }
}
