const host = @import("host");

pub fn run() void {
    host.run(.{
        .title = "Fabula First-Person Maze",
        .scripts = "examples/first-person-maze/scripts",
        .width = 800,
        .height = 450,
        .clear_color = .{ .r = 245, .g = 245, .b = 245, .a = 255 },
        .unlit = true,
    }) catch @panic("first-person-maze: boot failed");
}
