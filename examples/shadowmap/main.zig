// shadowmap as a pure Janet script over the shared host
// harness (docs/protocol.md thin-main). The whole Zig side is the
// harness call; the script owns the lights (fbl.render light cfuns),
// the entities and the sweep controls.
const host = @import("host");

pub fn run() void {
    host.run(.{
        .title = "fabula shadowmap",
        .scripts = "examples/shadowmap/scripts",
    }) catch
        @panic("shadowmap: run failed");
}
