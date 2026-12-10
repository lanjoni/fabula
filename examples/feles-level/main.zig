const host = @import("host");

pub fn main() void {
    host.run(.{
        .title = "Feles Tales - Level 1",
        .scripts = "examples/feles-level/scripts",
        .show_fps = true,
        .clear_color = .{ .r = 13, .g = 19, .b = 27, .a = 255 },
    }) catch @panic("feles-level: run failed");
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
