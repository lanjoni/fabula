// Generated with `zig translate-c vendor/raylib/src/raylib.h` (pinned
// raylib 6.2); canonical copy lives at src/raylib_h.zig.
const rl = @import("raylib_h");

// Web entry point: emscripten's callMain invokes `__main_argc_argv`; native
// builds use `main` directly. See docs/journal.md Phase 0 session 2.
pub fn main() !void {
    try run();
}

fn emscriptenMain(argc: c_int, argv: [*][*:0]u8) callconv(.c) c_int {
    _ = argc;
    _ = argv;
    run() catch {};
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

    rl.SetTargetFPS(60);

    const a = rl.Vector2{ .x = @as(f32, @floatFromInt(width)) / 2.0, .y = @as(f32, @floatFromInt(height)) / 4.0 };
    const b = rl.Vector2{ .x = @as(f32, @floatFromInt(width)) / 4.0, .y = @as(f32, @floatFromInt(height)) / 2.0 };
    const c = rl.Vector2{ .x = @as(f32, @floatFromInt(width)) / 4.0 * 3.0, .y = @as(f32, @floatFromInt(height)) / 2.0 };

    while (!rl.WindowShouldClose()) {
        rl.BeginDrawing();
        defer rl.EndDrawing();

        rl.ClearBackground(rl.SKYBLUE);
        rl.DrawTriangle(a, b, c, rl.RED);
        rl.DrawText("fabula web gate", 10, 10, 20, rl.DARKGREEN);
    }
}
