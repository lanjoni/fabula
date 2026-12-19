const host = @import("host");

pub fn run() void {
    host.run(.{
        .title = "Fabula Animation Demo",
        .scripts = "examples/animation-demo/scripts",
        .width = 1100,
        .height = 700,
        .clear_color = .{ .r = 14, .g = 20, .b = 30, .a = 255 },
    }) catch @panic("animation-demo: run failed");
}
