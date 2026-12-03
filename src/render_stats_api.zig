// The fbl.render/stats cfun (docs/protocol.md render/). Like input's
// cfuns, it reads the engine-owned render_stats State that the render
// adapter feeds each frame.
const std = @import("std");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");
const render_stats = @import("render_stats.zig");

var registered: ?*render_stats.State = null;

pub fn register(env: [*c]j.JanetTable, s: *render_stats.State) fbl.Error!void {
    registered = s;
    const mod = try fbl.module(env, "render");
    j.janet_def(
        mod,
        "stats",
        j.janet_wrap_cfunction(&cfunStats),
        "(fbl.render/stats)\n\nSnapshot of the last rendered frame: {:fps n :draw-calls n :triangles n :meshes n}.",
    );
    // Re-merge so the merged prefix bindings see the cfun just bound.
    try fbl.merge(env, "render");
}

pub fn clearRegistered(s: *render_stats.State) void {
    if (registered == s) registered = null;
}

fn cfunStats(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    _ = argc;
    _ = argv;
    const st = registered orelse j.janet_panic("render state not initialized");
    const snap = st.read();
    // Intern the keys before janet_struct_begin: interning may allocate,
    // and a GC there would sweep the still-unrooted half-built struct.
    const kf = j.janet_ckeywordv("fps");
    const kd = j.janet_ckeywordv("draw-calls");
    const kt = j.janet_ckeywordv("triangles");
    const km = j.janet_ckeywordv("meshes");
    const kv = j.janet_struct_begin(4);
    j.janet_struct_put(kv, kf, wrapCount(snap.fps));
    j.janet_struct_put(kv, kd, wrapCount(snap.draw_calls));
    j.janet_struct_put(kv, kt, wrapCount(snap.triangles));
    j.janet_struct_put(kv, km, wrapCount(snap.meshes));
    return j.janet_wrap_struct(j.janet_struct_end(kv));
}

// draw-calls/triangles can overflow i32; larger counts become doubles.
fn wrapCount(value: u32) j.Janet {
    if (value <= @as(u32, @intCast(std.math.maxInt(i32))))
        return j.janet_wrap_integer(@intCast(value));
    return j.janet_wrap_number(@floatFromInt(value));
}
