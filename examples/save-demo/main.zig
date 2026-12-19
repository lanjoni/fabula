const host = @import("host");

pub fn main() void {
    host.run(.{
        .title = "Fabula Save Demo",
        .scripts = "examples/save-demo/scripts",
        .clear_color = .{ .r = 14, .g = 20, .b = 30, .a = 255 },
    }) catch @panic("save-demo: run failed");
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
