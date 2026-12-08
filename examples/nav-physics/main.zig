// Phase 4 session 5: nav-physics as a pure Janet script over the shared
// host harness (docs/protocol.md thin-main). The navmesh bake, static
// bodies, pushable crates, CharacterVirtual agents and the camera
// follow all live in scripts/main.janet over fbl.nav + fbl.phys +
// fbl.camera; the whole Zig side is this harness call plus the
// navphysics/probe game cfun (the FABULA_PROBE gate lane).
const std = @import("std");
const host = @import("host");
const eng = @import("engine");

extern fn getenv(name: [*:0]const u8) ?[*:0]u8;

fn probeFlag() bool {
    const v = getenv("FABULA_PROBE") orelse return false;
    return std.mem.eql(u8, std.mem.span(v), "1");
}

fn agentDbg() bool {
    const v = getenv("FABULA_AGENTDBG") orelse return false;
    return std.mem.eql(u8, std.mem.span(v), "1");
}

fn dbgLog(v: []const u8) void {
    eng.jz.printZ("nav-physics: {s}\n", .{v});
}

fn setup(e: *eng.Engine) anyerror!void {
    e.define(
        "navphysics/probe",
        probeFlag,
        "(navphysics/probe)\n\nTrue when FABULA_PROBE=1: agent 0 runs the scripted lane (-3,0)->(-9,0) through the crate at (-6,0,0) so the push is verifiable in stats/logs.",
    );
    e.define(
        "navphysics/debug",
        agentDbg,
        "(navphysics/debug)\n\nTrue when FABULA_AGENTDBG=1: the script logs wander/pathfind events to the host stdout.",
    );
    e.define(
        "navphysics/log",
        dbgLog,
        "(navphysics/log v)\n\nPrints v to the host stdout (console.log on web) with the nav-physics prefix.",
    );
}

pub fn main() void {
    host.run(.{
        .title = "fabula nav-physics (Janet port)",
        .scripts = "examples/nav-physics/scripts",
        .camera_dist = 55,
        // Left-click sends the agents to a picked point; right-hold orbits.
        .orbit_button = 1,
        .setup = setup,
    }) catch
        @panic("nav-physics: run failed");
}

fn emscriptenMain(argc: c_int, argv: [*][*:0]u8) callconv(.c) c_int {
    _ = argc;
    _ = argv;
    main();
    return 0;
}

comptime {
    @export(&emscriptenMain, .{ .name = "__main_argc_argv" });
}
