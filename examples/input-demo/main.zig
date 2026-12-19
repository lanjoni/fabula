// input-demo is a pure Janet script over the shared host harness; the
// whole Zig side is one host.run call. Scene behavior and visuals live
// in scripts/main.janet (fbl.scene + fbl.input + fbl.draw).
const host = @import("host");

pub fn run() void {
    host.run(.{
        .title = "fabula input demo",
        .scripts = "examples/input-demo/scripts",
        .camera_dist = 24,
    }) catch
        @panic("input-demo: boot failed");
}
