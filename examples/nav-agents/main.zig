// nav-agents as a pure Janet script over the shared
// host harness (docs/protocol.md thin-main). Level soup -> fbl.nav/bake!,
// Detour paths via fbl.nav/find-path, wander goals via random-point;
// visuals script-drawn via fbl.draw.
const host = @import("host");

pub fn run() void {
    host.run(.{
        .title = "fabula nav-agents (Janet port)",
        .scripts = "examples/nav-agents/scripts",
        .camera_dist = 55,
    }) catch
        @panic("nav-agents: run failed");
}
