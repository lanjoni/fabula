// Generated with `zig translate-c vendor/raylib/src/raylib.h` (pinned
// raylib 6.2); canonical copy lives at src/raylib_h.zig.
const rl = @import("raylib_h");
const std = @import("std");

extern fn getenv(name: [*:0]const u8) ?[*:0]u8;

// FABULA_MAXFPS=<n> overrides the 60 fps cap; 0 uncaps (raylib target 0).
fn targetFps() c_int {
    const v = getenv("FABULA_MAXFPS") orelse return 60;
    return std.fmt.parseInt(c_int, std.mem.span(v), 10) catch 60;
}

// Web entry point: emscripten's callMain invokes `__main_argc_argv`; native
// builds use `main` directly. See docs/journal.md Phase 0 session 2.
pub fn main() void {
    run() catch @panic("triangle: run failed");
}

fn emscriptenMain(argc: c_int, argv: [*][*:0]u8) callconv(.c) c_int {
    _ = argc;
    _ = argv;
    run() catch @panic("triangle: run failed");
    return 0;
}
comptime {
    @export(&emscriptenMain, .{ .name = "__main_argc_argv" });
}

fn run() !void {
    const width: c_int = 640;
    const height: c_int = 480;
    rl.InitWindow(width, height, "fabula-triangle");
    defer rl.CloseWindow();

    rl.SetTargetFPS(targetFps());

    const a = rl.Vector2{ .x = @as(f32, @floatFromInt(width)) / 2.0, .y = @as(f32, @floatFromInt(height)) / 4.0 };
    const b = rl.Vector2{ .x = @as(f32, @floatFromInt(width)) / 4.0, .y = @as(f32, @floatFromInt(height)) / 2.0 };
    const c = rl.Vector2{ .x = @as(f32, @floatFromInt(width)) / 4.0 * 3.0, .y = @as(f32, @floatFromInt(height)) / 2.0 };

    while (!rl.WindowShouldClose()) {
        rl.BeginDrawing();
        defer rl.EndDrawing();

        rl.ClearBackground(rl.SKYBLUE);
        rl.DrawTriangle(a, b, c, rl.RED);
        rl.DrawText("fabula web gate", 10, 10, 20, rl.DARKGREEN);
        var fps_buf: [16]u8 = undefined;
        const fps = try std.fmt.bufPrintZ(&fps_buf, "FPS: {d}", .{rl.GetFPS()});
        rl.DrawText(fps.ptr, 10, 40, 20, rl.DARKGREEN);
    }
}
