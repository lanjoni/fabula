// shadow-boxes as a pure Janet script over the shared host
// harness (docs/protocol.md thin-main). The whole Zig side is the
// harness call; the script owns the lights (fbl.render light cfuns),
// the entities and the sweep controls.
const host = @import("host");

pub fn run() void {
    host.run(.{
        .title = "fabula shadow-boxes",
        .scripts = "examples/shadow-boxes/scripts",
        // The demo's dark-room clear (the original example's value).
        .clear_color = .{ .r = 12, .g = 14, .b = 18, .a = 255 },
    }) catch
        @panic("shadow-boxes: run failed");
}
