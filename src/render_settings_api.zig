// The fbl.render settings cfuns (docs/protocol.md render/): internal
// render resolution and FPS cap, applied through the host hook
// (render_settings pattern). Input/overlay/picking stay viewport pixels;
// only the 3D scene render target moves.
const std = @import("std");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");
const render_settings = @import("render_settings.zig");
const ui = @import("ui.zig");

var registered: ?*render_settings.State = null;
var registered_ui: ?*ui.State = null;

pub fn register(env: [*c]j.JanetTable, s: *render_settings.State, ui_state: *ui.State) fbl.Error!void {
    registered = s;
    registered_ui = ui_state;
    const mod = try fbl.module(env, "render");
    j.janet_def(
        mod,
        "set-resolution!",
        j.janet_wrap_cfunction(&cfunSetResolution),
        "(fbl.render/set-resolution! [w h])\n\nSet the internal 3D render resolution (render resolution separate from viewport size; the host scales the frame back onto the viewport). [w h] keeps the viewport aspect (the host adjusts h). The default is the viewport itself (direct rendering).",
    );
    j.janet_def(
        mod,
        "set-fps-cap!",
        j.janet_wrap_cfunction(&cfunSetFpsCap),
        "(fbl.render/set-fps-cap! n)\n\nSet the target FPS cap; 0 uncaps (web falls back to the display-paced rAF loop).",
    );
    j.janet_def(
        mod,
        "settings",
        j.janet_wrap_cfunction(&cfunSettings),
        "(fbl.render/settings) -> {:viewport [w h] :resolution [w h] :fps-cap n :ui-scale n}\n\nSnapshot of the render rig as the host feeds it: window size, internal render resolution, the FPS cap, and the overlay UI scale.",
    );
    try fbl.merge(env, "render");
}

pub fn clearRegistered(s: *render_settings.State) void {
    if (registered == s) {
        registered = null;
        registered_ui = null;
    }
}

var msg_buf: [192]u8 = undefined;

fn readResolution(v: j.Janet) [2]u32 {
    if (j.janet_checktype(v, j.JANET_TUPLE) == 0 and j.janet_checktype(v, j.JANET_ARRAY) == 0)
        fbl.panicFmt(&msg_buf, "fbl.render/set-resolution!: resolution must be a [w h] tuple", .{});
    if (j.janet_length(v) != 2)
        fbl.panicFmt(&msg_buf, "fbl.render/set-resolution!: resolution must have 2 numbers", .{});
    var out: [2]u32 = undefined;
    for (0..2) |i| {
        const n = fbl.finiteFloat(j.janet_get(v, j.janet_wrap_integer(@intCast(i)))) orelse
            fbl.panicFmt(&msg_buf, "fbl.render/set-resolution!: resolution must be finite numbers", .{});
        if (n < 1 or n > @as(f32, @floatFromInt(render_settings.max_resolution)))
            fbl.panicFmt(&msg_buf, "fbl.render/set-resolution!: values must be in 1..{d}", .{render_settings.max_resolution});
        out[i] = @intFromFloat(n);
    }
    return out;
}

fn cfunSetResolution(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    if (argc != 1) j.janet_arity(argc, 1, 1);
    const res = readResolution(argv[0]);
    const st = registered orelse j.janet_panic("render state not initialized");
    if (st.setResolution(res[0], res[1]) == false)
        j.janet_panic("fbl.render/set-resolution!: the host rejected the resolution");
    return j.janet_wrap_nil();
}

fn cfunSetFpsCap(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    if (argc != 1) j.janet_arity(argc, 1, 1);
    if (j.janet_checktype(argv[0], j.JANET_NUMBER) == 0)
        fbl.panicFmt(&msg_buf, "fbl.render/set-fps-cap!: cap must be a number (0 uncaps)", .{});
    const n = j.janet_unwrap_number(argv[0]);
    if (!std.math.isFinite(n) or n < 0 or n > 1000)
        fbl.panicFmt(&msg_buf, "fbl.render/set-fps-cap!: cap must be in 0..1000", .{});
    const st = registered orelse j.janet_panic("render state not initialized");
    st.setFpsCap(@intFromFloat(n));
    return j.janet_wrap_nil();
}

fn cfunSettings(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    _ = argc;
    _ = argv;
    const st = registered orelse j.janet_panic("render state not initialized");
    const ui_state = registered_ui orelse j.janet_panic("ui state not initialized");
    const snap = st.snapshot();
    const kv = j.janet_ckeywordv;
    const s = j.janet_struct_begin(4);
    j.janet_struct_put(s, kv("viewport"), wrapPair(snap.viewport));
    j.janet_struct_put(s, kv("resolution"), wrapPair(snap.resolution));
    j.janet_struct_put(s, kv("fps-cap"), j.janet_wrap_integer(snap.fps_cap));
    j.janet_struct_put(s, kv("ui-scale"), j.janet_wrap_number(ui_state.scale()));
    return j.janet_wrap_struct(j.janet_struct_end(s));
}

fn wrapPair(pair: [2]u32) j.Janet {
    const tuple = j.janet_tuple_begin(2);
    tuple[0] = j.janet_wrap_integer(@intCast(pair[0]));
    tuple[1] = j.janet_wrap_integer(@intCast(pair[1]));
    return j.janet_wrap_tuple(j.janet_tuple_end(tuple));
}
