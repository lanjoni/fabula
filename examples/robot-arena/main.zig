const host = @import("host");

pub fn run() void {
    host.run(.{
        .title = "Fabula Robot Arena",
        .scripts = "examples/robot-arena/scripts",
        .width = 1280,
        .height = 800,
        .clear_color = .{ .r = 22, .g = 32, .b = 42, .a = 255 },
        .orbit_button = 1,
        .show_fps = true,
    }) catch @panic("robot-arena: run failed");
}
