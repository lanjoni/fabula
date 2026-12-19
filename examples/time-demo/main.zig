const host = @import("host");

pub fn run() void {
    host.run(.{
        .title = "Fabula Time Demo",
        .scripts = "examples/time-demo/scripts",
        .clear_color = .{ .r = 12, .g = 18, .b = 26, .a = 255 },
    }) catch @panic("time-demo: run failed");
}
