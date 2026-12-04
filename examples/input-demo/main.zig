// Phase 1: input as engine system. Action-based demo: bindings are data
// configured once through the protocol (input/configure); the app queries
// actions only — there is no raw-key game logic. The single raw raylib
// read is this app's device adapter feeding the engine input system.
// Native only for now: web examples do not boot the Janet engine yet
// (engine boot on wasm is a later-phase item).
//
// Headless verification: FABULA_SHOT=<frames>,<path.png> feeds a synthetic
// key state, screenshots after N frames and exits.
const std = @import("std");
const rl = @import("raylib_h");
const eng = @import("engine");

extern fn getenv(name: [*:0]const u8) ?[*:0]u8;
extern fn rlDrawRenderBatchActive() void;

// FABULA_MAXFPS=<n> overrides the 60 fps cap; 0 uncaps (raylib target 0).
fn targetFps() c_int {
    const v = getenv("FABULA_MAXFPS") orelse return 60;
    return std.fmt.parseInt(c_int, std.mem.span(v), 10) catch 60;
}

// raylib key codes: W/S/A/D, G (grid toggle). Fire = right mouse button
// (1) or gamepad axis 5 (right trigger) — gamepad maps configured
// together per the protocol's half-configuration rule.
const configure_script =
    "(fbl.input/configure {:key->action       {87 :forward 83 :back 65 :left 68 :right 71 :toggle-grid}\n" ++
    "                      :button->action   {1 :fire}\n" ++
    "                      :axis-index->action {5 :fire}})";

const Shot = struct {
    frames: usize,
    path: [:0]const u8,
};

fn nativeShotArgs() ?Shot {
    const v = getenv("FABULA_SHOT") orelse return null;
    const text = std.mem.span(v);
    const comma = std.mem.indexOfScalar(u8, text, ',') orelse return null;
    const frames = std.fmt.parseInt(usize, text[0..comma], 10) catch return null;
    return .{ .frames = frames, .path = text[comma + 1 ..] };
}

pub fn main() void {
    run() catch @panic("input-demo: run failed");
}

fn run() !void {
    const shot = nativeShotArgs();

    // System startup graph is validated before anything boots.
    const sys_defs = [_]eng.systems.Def{
        .{ .name = "window", .depends = &.{} },
        .{ .name = "input", .depends = &.{"window"} },
    };
    const order = try eng.systems.resolve(std.heap.c_allocator, &sys_defs);
    defer std.heap.c_allocator.free(order);
    std.debug.assert(std.mem.eql(u8, order[0], "window"));

    const e = try eng.Engine.boot(.{});
    defer e.shutdown();
    _ = try e.eval(configure_script);

    rl.InitWindow(960, 600, "fabula input demo");
    defer rl.CloseWindow();
    rl.SetTargetFPS(targetFps());

    const cam = rl.Camera{
        .position = .{ .x = 0, .y = 14, .z = 16 },
        .target = .{ .x = 0, .y = 0, .z = 0 },
        .up = .{ .x = 0, .y = 1, .z = 0 },
        .fovy = 45.0,
        .projection = rl.CAMERA_PERSPECTIVE,
    };

    var cube = rl.Vector3{ .x = 0, .y = 0.5, .z = 0 };
    var grid_on = true;
    var fire_flash: f32 = 0;

    // Device adapter state: held key/button codes and axis values, read
    // fresh every frame below.
    var held_keys: [384]u32 = undefined;
    var key_count: usize = 0;
    var held_buttons: [8]u32 = undefined;
    var button_count: usize = 0;
    var axes: [16]f32 = .{0} ** 16;

    var frames: usize = 0;
    while (!rl.WindowShouldClose()) {
        if (shot != null) {
            // Synthetic state so the headless screenshot exercises an
            // action that was pressed through the whole protocol path.
            key_count = 0;
            if (frames >= 1) {
                held_keys[0] = 87; // W : forward
                key_count = 1;
            }
            button_count = 0;
        } else {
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
        }
        e.input.poll(.{
            .keys = held_keys[0..key_count],
            .buttons = held_buttons[0..button_count],
            .axes = &axes,
        });

        // Script-side action queries; raw device state ends here.
        const forward = try e.evalBoolean("(fbl.input/pressed? :forward)");
        const back = try e.evalBoolean("(fbl.input/pressed? :back)");
        const left = try e.evalBoolean("(fbl.input/pressed? :left)");
        const right = try e.evalBoolean("(fbl.input/pressed? :right)");
        const toggle = try e.evalBoolean("(fbl.input/just-pressed? :toggle-grid)");
        const fire = try e.evalBoolean("(fbl.input/just-pressed? :fire)");

        const dt = rl.GetFrameTime();
        const speed: f32 = 8.0;
        const move: f32 = @as(f32, @floatFromInt(@intFromBool(forward))) -
            @as(f32, @floatFromInt(@intFromBool(back)));
        const strafe: f32 = @as(f32, @floatFromInt(@intFromBool(right))) -
            @as(f32, @floatFromInt(@intFromBool(left)));
        cube.x += strafe * speed * dt; // right = +X
        cube.z -= move * speed * dt; // forward = -Z
        if (toggle) grid_on = !grid_on;
        fire_flash = @max(0, fire_flash - dt);
        if (fire) fire_flash = 0.4;

        rl.BeginDrawing();
        defer rl.EndDrawing();
        rl.ClearBackground(rl.SKYBLUE);
        rl.BeginMode3D(cam);
        if (grid_on) rl.DrawGrid(20, 10.0);
        const color: rl.Color = if (fire_flash > 0) rl.MAROON else rl.ORANGE;
        rl.DrawCube(cube, 1, 1, 1, color);
        rl.DrawCubeWires(cube, 1, 1, 1, rl.BLACK);
        rl.EndMode3D();
        rl.DrawText("fabula input demo: WASD move, G grid, right-mouse fire", 10, 10, 18, rl.DARKGREEN);
        var fps_buf: [16]u8 = undefined;
        const fps = try std.fmt.bufPrintZ(&fps_buf, "FPS: {d}", .{rl.GetFPS()});
        rl.DrawText(fps.ptr, 10, 34, 18, rl.DARKGREEN);

        frames += 1;
        // Protocol: just-pressed flags clear at end of frame, after the
        // update callbacks.
        e.input.endFrame();
        if (shot) |s| {
            if (frames >= s.frames) {
                // The 2D label quads still sit in raylib's render batch
                // (EndDrawing flushes them too late for the read).
                rlDrawRenderBatchActive();
                rl.TakeScreenshot(s.path.ptr);
                break;
            }
        }
    }
}
