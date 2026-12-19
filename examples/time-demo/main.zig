const host = @import("host");

pub fn main() void {
    host.run(.{
        .title = "Fabula Time Demo",
        .scripts = "examples/time-demo/scripts",
        .clear_color = .{ .r = 12, .g = 18, .b = 26, .a = 255 },
    }) catch @panic("time-demo: run failed");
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
