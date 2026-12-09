const host = @import("host");

pub fn main() void {
    host.run(.{
        .title = "Fabula Robot Arena",
        .scripts = "examples/robot-arena/scripts",
        .clear_color = .{ .r = 22, .g = 32, .b = 42, .a = 255 },
        .orbit_button = 1,
        .mouse_reticle = true,
    }) catch @panic("robot-arena: run failed");
}

fn emscriptenMain(argc: c_int, argv: [*][*:0]u8) callconv(.c) c_int {
    _ = argc;
    _ = argv;
    main();
    return 0;
}

comptime {
    @export(&emscriptenMain, .{ .name = "__main_argc_argv" });
}
