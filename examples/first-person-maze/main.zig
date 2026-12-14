const host = @import("host");

pub fn main() void {
    host.run(.{
        .title = "Fabula First-Person Maze",
        .scripts = "examples/first-person-maze/scripts",
        .width = 800,
        .height = 450,
        .clear_color = .{ .r = 245, .g = 245, .b = 245, .a = 255 },
        .unlit = true,
    }) catch @panic("first-person-maze: boot failed");
}

fn emscriptenMain(_: c_int, _: [*][*:0]u8) callconv(.c) c_int {
    main();
    return 0;
}

comptime {
    @export(&emscriptenMain, .{ .name = "__main_argc_argv" });
}
