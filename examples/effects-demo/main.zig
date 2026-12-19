const host = @import("host");

pub fn run() void {
    host.run(.{
        .title = "Fabula Effects Demo",
        .scripts = "examples/effects-demo/scripts",
        .width = 1100,
        .height = 720,
        .clear_color = .{ .r = 18, .g = 24, .b = 34, .a = 255 },
    }) catch @panic("effects-demo: run failed");
}
