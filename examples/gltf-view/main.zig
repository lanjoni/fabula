// gltf-view as a pure Janet script over the shared
// host harness (docs/protocol.md thin-main). The whole Zig side is the
// harness call; the script loads the glTF fixture via
// fbl.render/load-gltf, spawns it through fbl.ent/new! with a :mesh
// handle, and the harness auto-draws + auto-frames it.
const host = @import("host");

pub fn run() void {
    host.run(.{
        .title = "fabula gltf-view",
        .scripts = "examples/gltf-view/scripts",
    }) catch
        @panic("gltf-view: run failed");
}
