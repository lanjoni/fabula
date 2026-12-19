const host = @import("host");

pub fn run() void {
    host.run(.{
        .title = "Fabula UI Demo",
        .scripts = "examples/ui-demo/scripts",
        .width = 1100,
        .height = 720,
        .clear_color = .{ .r = 14, .g = 20, .b = 28, .a = 255 },
        .resizable = true,
    }) catch @panic("ui-demo: run failed");
}
