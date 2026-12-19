const host = @import("host");

pub fn run() void {
    host.run(.{
        .title = "Fabula Save Demo",
        .scripts = "examples/save-demo/scripts",
        .clear_color = .{ .r = 14, .g = 20, .b = 30, .a = 255 },
    }) catch @panic("save-demo: run failed");
}
