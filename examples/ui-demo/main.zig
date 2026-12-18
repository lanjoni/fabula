const host = @import("host");

pub fn main() void {
    host.run(.{
        .title = "Fabula UI Demo",
        .scripts = "examples/ui-demo/scripts",
        .width = 1100,
        .height = 720,
        .clear_color = .{ .r = 14, .g = 20, .b = 28, .a = 255 },
        .resizable = true,
    }) catch @panic("ui-demo: run failed");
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
