const std = @import("std");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");
const lighting = @import("lighting.zig");
const lit_shader = @import("lit_shader.zig");

// The fbl.render light cfuns (docs/protocol.md render/): the light rig
// with the budget policy (one shadow-caster + 4 point/spot, floors not
// ceilings). Per-light pos/dir/color/intensity reach the lit shader
// through the harness hookup each frame (pure hookup data below; the
// script-facing cfuns stay raylib-free).

var registered: ?*State = null;

pub fn register(env: [*c]j.JanetTable, s: *State) fbl.Error!void {
    registered = s;
    const mod = try fbl.module(env, "render");
    j.janet_def(mod, "light-add!", j.janet_wrap_cfunction(&cfunAdd), "(fbl.render/light-add! props) -> id\n\nAdd a light: :kind :directional | :point | :spot (required), :cast-shadows (default false), :enabled (default true), :pos [x y z] (bulb position; unused by directional), :dir [x y z] (directional: the to-light vector; spot: aim direction, normalized engine-side), :color [r g b] floats, :intensity (default 1), :range (point/spot falloff distance, default 10), :inner-deg / :outer-deg (spot cone angles in degrees, defaults 30/35), :shadow-bias (default per kind: directional 0.002, spot 0.0009), :shadow-strength (shadow attenuation, default 0.4). Over MAX lights throws; over-budget lights are admitted with a one-time latch warning (the budget is a floor, not a ceiling).");
    j.janet_def(mod, "light-remove!", j.janet_wrap_cfunction(&cfunRemove), "(fbl.render/light-remove! id)\n\nRemove a light by id (from light-add!).");
    j.janet_def(mod, "light-set!", j.janet_wrap_cfunction(&cfunSet), "(fbl.render/light-set! id props)\n\nUpdate a light's props (same keys as light-add!; light-set! per frame drives moving lights). Only the given keys change; kind/shadow/enabled changes recompute the budget rig.");
    j.janet_def(mod, "set-ambient!", j.janet_wrap_cfunction(&cfunSetAmbient), "(fbl.render/set-ambient! [r g b])\n\nScene ambient color the lit shader adds to every fragment (default from the engine's tuned viewer config).");
    j.janet_def(mod, "set-gamma!", j.janet_wrap_cfunction(&cfunSetGamma), "(fbl.render/set-gamma! on)\n\nGamma-correct output (pow 1/2.2): the brighter, warmed raylib-example look. Default off.");
    try fbl.merge(env, "render");
}

pub fn clearRegistered(s: *State) void {
    if (registered == s) registered = null;
}

pub const Entry = struct {
    id: u32,
    kind: lighting.Kind,
    casts_shadow: bool = false,
    enabled: bool = true,
    pos: [3]f32 = .{ 0, 0, 0 },
    // Directional: the to-light vector (the engine's lightDir
    // convention); spot: aim direction (bulb -> target).
    dir: [3]f32 = .{ 0, 1, 0 },
    color: [3]f32 = .{ 1, 1, 1 },
    intensity: f32 = 1,
    range: f32 = 10,
    inner_deg: f32 = 30,
    outer_deg: f32 = 35,
    // null = the kind default (directional 0.002, spot 0.0009) and
    // the shader's 0.4 strength.
    shadow_bias: ?f32 = null,
    shadow_strength: ?f32 = null,
};

pub const State = struct {
    allocator: std.mem.Allocator,
    rig: lighting.Rig = .{},
    entries: std.ArrayListUnmanaged(Entry) = .empty,
    next_id: u32 = 1,
    ambient: [3]f32 = .{
        lit_shader.default_config.ambient[0],
        lit_shader.default_config.ambient[1],
        lit_shader.default_config.ambient[2],
    },
    gamma: bool = false,

    pub fn deinit(self: *State) void {
        self.entries.deinit(self.allocator);
        self.* = undefined;
    }

    fn add(self: *State, entry: Entry) void {
        // Budget policy: admission through the rig (over-budget lights
        // keep their slot; the warning latches once per violation kind).
        _ = self.rig.add(.{ .kind = entry.kind, .casts_shadow = entry.casts_shadow, .enabled = entry.enabled });
        self.entries.append(self.allocator, entry) catch
            j.janet_panic("fbl.render/light-add!: out of memory");
    }

    fn rebuild(self: *State) void {
        self.rig = .{};
        for (self.entries.items) |e| {
            _ = self.rig.add(.{ .kind = e.kind, .casts_shadow = e.casts_shadow, .enabled = e.enabled });
        }
    }
};

fn state() *State {
    return registered orelse j.janet_panic("light state not initialized");
}

var msg_buf: [256]u8 = undefined;

fn kindOf(v: j.Janet) lighting.Kind {
    const name = fbl.valueName(v) orelse
        j.janet_panic("fbl.render/light-add!: :kind must be :directional, :point or :spot");
    if (std.mem.eql(u8, name, "directional")) return .directional;
    if (std.mem.eql(u8, name, "point")) return .point;
    if (std.mem.eql(u8, name, "spot")) return .spot;
    fbl.panicFmt(&msg_buf, "fbl.render/light-add!: unknown :kind :{s}", .{name});
}

fn seqLen(v: j.Janet) ?i32 {
    if (j.janet_checktype(v, j.JANET_TUPLE) != 0 or j.janet_checktype(v, j.JANET_ARRAY) != 0)
        return j.janet_length(v);
    return null;
}

fn numberAt(v: j.Janet, i: i32, fname: []const u8, what: []const u8) f32 {
    const item = j.janet_get(v, j.janet_wrap_integer(i));
    if (j.janet_checktype(item, j.JANET_NUMBER) == 0) {
        fbl.panicFmt(&msg_buf, "fbl.render/{s}: {s} entries must be numbers", .{ fname, what });
    }
    return @floatCast(j.janet_unwrap_number(item));
}

fn readVec3(v: j.Janet, fname: []const u8, what: []const u8) [3]f32 {
    const n = seqLen(v) orelse fbl.panicFmt(&msg_buf, "fbl.render/{s}: {s} must be a number tuple", .{ fname, what });
    if (n != 3) fbl.panicFmt(&msg_buf, "fbl.render/{s}: {s} must have 3 numbers", .{ fname, what });
    var out: [3]f32 = undefined;
    for (0..3) |i| out[i] = numberAt(v, @intCast(i), fname, what);
    return out;
}

fn boolOf(v: j.Janet, fname: []const u8, what: []const u8) bool {
    if (j.janet_checktype(v, j.JANET_BOOLEAN) == 0) {
        fbl.panicFmt(&msg_buf, "fbl.render/{s}: :{s} must be a boolean", .{ fname, what });
    }
    return j.janet_truthy(v) != 0;
}

// Reads props from a table/struct; missing keys keep entry defaults.
fn fillEntry(v: j.Janet, entry: *Entry) void {
    const kf = j.janet_ckeywordv("kind");
    if (j.janet_checktype(j.janet_get(v, kf), j.JANET_NIL) != 0)
        j.janet_panic("fbl.render/light-add!: :kind is required");
    entry.kind = kindOf(j.janet_get(v, kf));
    const ks = j.janet_ckeywordv("cast-shadows");
    const sv = j.janet_get(v, ks);
    if (j.janet_checktype(sv, j.JANET_NIL) == 0) {
        entry.casts_shadow = boolOf(sv, "light-add!", "cast-shadows");
    }
    const ke = j.janet_ckeywordv("enabled");
    const ev = j.janet_get(v, ke);
    if (j.janet_checktype(ev, j.JANET_NIL) == 0) {
        entry.enabled = boolOf(ev, "light-add!", "enabled");
    }
    const kp = j.janet_ckeywordv("pos");
    const pv = j.janet_get(v, kp);
    if (j.janet_checktype(pv, j.JANET_NIL) == 0) entry.pos = readVec3(pv, "light-add!", ":pos");
    const kc = j.janet_ckeywordv("color");
    if (j.janet_checktype(j.janet_get(v, kc), j.JANET_NIL) == 0) {
        const c = readVec3(j.janet_get(v, kc), "light-add!", ":color");
        if (!(c[0] >= 0 and c[1] >= 0 and c[2] >= 0)) j.janet_panic("fbl.render/light-add!: :color entries must be >= 0");
        entry.color = c;
    }
    const ki = j.janet_ckeywordv("intensity");
    const iv = j.janet_get(v, ki);
    if (j.janet_checktype(iv, j.JANET_NIL) == 0) {
        if (j.janet_checktype(iv, j.JANET_NUMBER) == 0) j.janet_panic("fbl.render/light-add!: :intensity must be a number");
        entry.intensity = @floatCast(j.janet_unwrap_number(iv));
    }
    const kd = j.janet_ckeywordv("dir");
    const dv = j.janet_get(v, kd);
    if (j.janet_checktype(dv, j.JANET_NIL) == 0) entry.dir = readVec3(dv, "light-add!", ":dir");
    const kr = j.janet_ckeywordv("range");
    const rv = j.janet_get(v, kr);
    if (j.janet_checktype(rv, j.JANET_NIL) == 0) entry.range = numberKey(rv, "light-add!", "range", "");
    const kcon = j.janet_ckeywordv("inner-deg");
    const inv = j.janet_get(v, kcon);
    if (j.janet_checktype(inv, j.JANET_NIL) == 0) entry.inner_deg = numberKey(inv, "light-add!", "inner-deg", "");
    const kou = j.janet_ckeywordv("outer-deg");
    const ouv = j.janet_get(v, kou);
    if (j.janet_checktype(ouv, j.JANET_NIL) == 0) entry.outer_deg = numberKey(ouv, "light-add!", "outer-deg", "");
    const kb = j.janet_ckeywordv("shadow-bias");
    const bv = j.janet_get(v, kb);
    if (j.janet_checktype(bv, j.JANET_NIL) == 0) entry.shadow_bias = numberKey(bv, "light-add!", "shadow-bias", "");
    const kstr = j.janet_ckeywordv("shadow-strength");
    const sv2 = j.janet_get(v, kstr);
    if (j.janet_checktype(sv2, j.JANET_NIL) == 0) entry.shadow_strength = numberKey(sv2, "light-add!", "shadow-strength", "");
}

fn numberKey(v: j.Janet, fname: []const u8, what: []const u8, _: []const u8) f32 {
    if (j.janet_checktype(v, j.JANET_NUMBER) == 0)
        fbl.panicFmt(&msg_buf, "fbl.render/{s}: :{s} must be a number", .{ fname, what });
    return @floatCast(j.janet_unwrap_number(v));
}

fn idOf(v: j.Janet, comptime fname: []const u8) u32 {
    if (j.janet_checktype(v, j.JANET_NUMBER) == 0)
        fbl.panicFmt(&msg_buf, "fbl.render/{s} expects a light id", .{fname});
    const n = j.janet_unwrap_number(v);
    if (!(n >= 1 and @floor(n) == n and n <= std.math.maxInt(u32)))
        fbl.panicFmt(&msg_buf, "fbl.render/{s}: unknown light id", .{fname});
    return @intFromFloat(n);
}

fn entryOf(self: *State, id: u32, comptime fname: []const u8) usize {
    for (self.entries.items, 0..) |e, i| {
        if (e.id == id) return i;
    }
    fbl.panicFmt(&msg_buf, "fbl.render/{s}: unknown light id", .{fname});
}

fn cfunAdd(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = state();
    if (j.janet_checktype(argv[0], j.JANET_TABLE) == 0 and j.janet_checktype(argv[0], j.JANET_STRUCT) == 0)
        j.janet_panic("fbl.render/light-add!: props must be a table or struct");
    if (st.entries.items.len >= lighting.MAX_LIGHTS) {
        fbl.panicFmt(&msg_buf, "fbl.render/light-add!: light rig is full (max {d})", .{lighting.MAX_LIGHTS});
    }
    var entry = Entry{ .id = st.next_id, .kind = .directional };
    fillEntry(argv[0], &entry);
    st.next_id += 1;
    st.add(entry);
    return j.janet_wrap_integer(@intCast(entry.id));
}

fn cfunRemove(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = state();
    const id = idOf(argv[0], "light-remove!");
    const i = entryOf(st, id, "light-remove!");
    _ = st.entries.orderedRemove(i);
    st.rebuild();
    return j.janet_wrap_nil();
}

fn cfunSet(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const st = state();
    if (j.janet_checktype(argv[1], j.JANET_TABLE) == 0 and j.janet_checktype(argv[1], j.JANET_STRUCT) == 0)
        j.janet_panic("fbl.render/light-set!: props must be a table or struct");
    const id = idOf(argv[0], "light-set!");
    const i = entryOf(st, id, "light-set!");
    const before = st.entries.items[i];
    var entry = before;
    // Optional keys only: kind/cast-shadows/enabled/pos/color/intensity.
    const props = argv[1];
    const kf = j.janet_ckeywordv("kind");
    if (j.janet_checktype(j.janet_get(props, kf), j.JANET_NIL) == 0) entry.kind = kindOf(j.janet_get(props, kf));
    const ks = j.janet_ckeywordv("cast-shadows");
    if (j.janet_checktype(j.janet_get(props, ks), j.JANET_NIL) == 0) entry.casts_shadow = boolOf(j.janet_get(props, ks), "light-set!", "cast-shadows");
    const ke = j.janet_ckeywordv("enabled");
    if (j.janet_checktype(j.janet_get(props, ke), j.JANET_NIL) == 0) entry.enabled = boolOf(j.janet_get(props, ke), "light-set!", "enabled");
    const kp = j.janet_ckeywordv("pos");
    if (j.janet_checktype(j.janet_get(props, kp), j.JANET_NIL) == 0) entry.pos = readVec3(j.janet_get(props, kp), "light-set!", ":pos");
    const kc = j.janet_ckeywordv("color");
    if (j.janet_checktype(j.janet_get(props, kc), j.JANET_NIL) == 0) {
        entry.color = readVec3(j.janet_get(props, kc), "light-set!", ":color");
    }
    const ki = j.janet_ckeywordv("intensity");
    const iv = j.janet_get(props, ki);
    if (j.janet_checktype(iv, j.JANET_NIL) == 0) {
        if (j.janet_checktype(iv, j.JANET_NUMBER) == 0) j.janet_panic("fbl.render/light-set!: :intensity must be a number");
        entry.intensity = @floatCast(j.janet_unwrap_number(iv));
    }
    const kd = j.janet_ckeywordv("dir");
    const dv = j.janet_get(props, kd);
    if (j.janet_checktype(dv, j.JANET_NIL) == 0) entry.dir = readVec3(dv, "light-set!", ":dir");
    const kr = j.janet_ckeywordv("range");
    const rv = j.janet_get(props, kr);
    if (j.janet_checktype(rv, j.JANET_NIL) == 0) entry.range = numberKey(rv, "light-set!", "range", "");
    const kcon = j.janet_ckeywordv("inner-deg");
    const inv = j.janet_get(props, kcon);
    if (j.janet_checktype(inv, j.JANET_NIL) == 0) entry.inner_deg = numberKey(inv, "light-set!", "inner-deg", "");
    const kou = j.janet_ckeywordv("outer-deg");
    const ouv = j.janet_get(props, kou);
    if (j.janet_checktype(ouv, j.JANET_NIL) == 0) entry.outer_deg = numberKey(ouv, "light-set!", "outer-deg", "");
    const kb = j.janet_ckeywordv("shadow-bias");
    const bv = j.janet_get(props, kb);
    if (j.janet_checktype(bv, j.JANET_NIL) == 0) entry.shadow_bias = numberKey(bv, "light-set!", "shadow-bias", "");
    const kstr = j.janet_ckeywordv("shadow-strength");
    const sv2 = j.janet_get(props, kstr);
    if (j.janet_checktype(sv2, j.JANET_NIL) == 0) entry.shadow_strength = numberKey(sv2, "light-set!", "shadow-strength", "");
    st.entries.items[i] = entry;
    // Budget rig only changes when the admission-relevant flags change.
    if (entry.kind != before.kind or entry.casts_shadow != before.casts_shadow or entry.enabled != before.enabled) st.rebuild();
    return j.janet_wrap_nil();
}

fn cfunSetAmbient(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    state().ambient = readVec3(argv[0], "set-ambient!", "ambient");
    return j.janet_wrap_nil();
}

fn cfunSetGamma(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    state().gamma = j.janet_truthy(argv[0]) != 0;
    return j.janet_wrap_nil();
}

// --- shader hookup (pure; the harness uploads it into the fixed slots) ---

// The budgeted shadow-caster slot: which light casts and how its map
// compares. Directional casters frame scene bounds (host-side data),
// spot casters raster from the bulb.
pub const Caster = union(enum) {
    directional: struct { dir: [3]f32, bias: f32, strength: f32 },
    point: struct { slot: usize, pos: [3]f32, range: f32, bias: f32, strength: f32 },
    spot: struct { slot: usize, pos: [3]f32, range: f32, bias: f32, strength: f32 },
};

// One frame's shader inputs from the light rig. null (hookupOf) means
// "no script lights": the harness keeps its boot shader config (the
// default viewer directional), so scripts that never call light cfuns
// see byte-identical rendering to the boot config.
pub const Hookup = struct {
    dir: [3]f32,
    light_color: [4]f32,
    ambient: [4]f32,
    points: [4]lit_shader.Point = undefined,
    point_count: usize = 0,
    point_range: f32 = 10,
    spots: [lit_shader.max_spots]lit_shader.Spot = undefined,
    spot_count: usize = 0,
    caster: ?Caster = null,
    gamma: bool = false,
};

fn cosOf(deg: f32) f32 {
    const rad = deg * std.math.pi / 180.0;
    return @cos(rad);
}

fn defaultBias(kind: lighting.Kind) f32 {
    // NDC bias scales hyperbolically; perspective (spot/point) maps use the
    // smaller base 0.0009 vs the ortho base 0.002.
    return if (kind == .spot or kind == .point) 0.0009 else 0.002;
}

pub fn hookupOf(s: *State) ?Hookup {
    if (s.entries.items.len == 0) return null;
    var h = Hookup{
        .dir = .{ 0, 1, 0 },
        .light_color = .{ 0, 0, 0, 1 },
        .ambient = .{ s.ambient[0], s.ambient[1], s.ambient[2], 1 },
        .gamma = s.gamma,
    };
    var have_dir = false;
    for (s.entries.items) |e| {
        if (!e.enabled) continue;
        switch (e.kind) {
            .directional => {
                // First enabled directional owns the shader's single
                // directional slot.
                if (!have_dir) {
                    have_dir = true;
                    h.dir = norm3(e.dir);
                    h.light_color = .{ e.color[0] * e.intensity, e.color[1] * e.intensity, e.color[2] * e.intensity, 1 };
                    if (h.caster == null and e.casts_shadow) {
                        h.caster = .{ .directional = .{
                            .dir = h.dir,
                            .bias = e.shadow_bias orelse defaultBias(.directional),
                            .strength = e.shadow_strength orelse 0.4,
                        } };
                    }
                }
            },
            .point => {
                if (h.point_count < 4) {
                    if (h.caster == null and e.casts_shadow) {
                        h.caster = .{ .point = .{
                            .slot = h.point_count,
                            .pos = e.pos,
                            .range = e.range,
                            .bias = e.shadow_bias orelse defaultBias(.point),
                            .strength = e.shadow_strength orelse 0.4,
                        } };
                    }
                    h.points[h.point_count] = .{
                        .pos = e.pos,
                        .color = .{ e.color[0], e.color[1], e.color[2], e.intensity },
                    };
                    if (h.point_count == 0) h.point_range = e.range;
                    h.point_count += 1;
                }
            },
            .spot => {
                if (h.spot_count < h.spots.len) {
                    if (h.caster == null and e.casts_shadow) {
                        h.caster = .{ .spot = .{
                            .slot = h.spot_count,
                            .pos = e.pos,
                            .range = e.range,
                            .bias = e.shadow_bias orelse defaultBias(.spot),
                            .strength = e.shadow_strength orelse 0.4,
                        } };
                    }
                    h.spots[h.spot_count] = .{
                        .pos = e.pos,
                        .dir = norm3(e.dir),
                        .color = .{ e.color[0], e.color[1], e.color[2], e.intensity },
                        .range = e.range,
                        .inner_cos = cosOf(e.inner_deg),
                        .outer_cos = cosOf(e.outer_deg),
                    };
                    h.spot_count += 1;
                }
            },
        }
    }
    return h;
}

fn norm3(v: [3]f32) [3]f32 {
    const l = @sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);
    return if (l > 0) .{ v[0] / l, v[1] / l, v[2] / l } else v;
}

// --- tests ---

const testing = std.testing;
const test_engine = @import("engine.zig");

test "light cfuns: add, set, remove and budget admission" {
    const engine = try test_engine.Engine.boot(.{});
    defer engine.shutdown();

    const sun = try engine.eval("(fbl.render/light-add! {:kind :directional :cast-shadows true})");
    try testing.expectEqual(@as(f64, 1), j.janet_unwrap_number(sun));
    const lamp = try engine.eval("(fbl.render/light-add! {:kind :point :pos [1 2 3] :color [0.8 0.9 1] :intensity 2})");
    try testing.expectEqual(@as(f64, 2), j.janet_unwrap_number(lamp));

    try testing.expectError(error.EvalFailed, engine.eval("(fbl.render/light-add! {})"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.render/light-add! {:kind :blob})"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.render/light-add! {:kind :point :cast-shadows :yes})"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.render/light-add! {:kind :point :pos [0 0]})"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.render/light-set! 99 {:intensity 2})"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.render/light-remove! 99)"));

    // set!: values change; rig rebuilds only on admission-relevant flags.
    _ = try engine.eval("(fbl.render/light-set! 1 {:intensity 3.25 :pos [0 10 0]})");
    _ = try engine.eval("(fbl.render/light-set! 1 {:enabled false})");
    _ = try engine.eval("(fbl.render/light-set! 1 {:enabled true :cast-shadows true :kind :point})");

    // Over-budget point/spot lights are still admitted (floors not
    // ceilings; the rig latches the warning once).
    var i: usize = 0;
    while (i < 5) : (i += 1) {
        _ = try engine.eval("(fbl.render/light-add! {:kind :spot})");
    }
    try testing.expectEqual(@as(usize, 7), engine.lights.entries.items.len);
    // The rig holds MAX_LIGHTS entries; the next add throws.
    while (engine.lights.entries.items.len < lighting.MAX_LIGHTS) {
        _ = try engine.eval("(fbl.render/light-add! {:kind :spot})");
    }
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.render/light-add! {:kind :spot})"));

    // remove! frees the slot; a light after a removed id stays addressable.
    _ = try engine.eval("(fbl.render/light-remove! 2)");
    _ = try engine.eval("(fbl.render/light-set! 3 {:intensity 1})");
    _ = try engine.eval("(fbl.render/light-remove! 3)");
    try testing.expectEqual(@as(usize, lighting.MAX_LIGHTS - 2), engine.lights.entries.items.len);
}

test "hookupOf: no entries is null; props map onto the shader slots" {
    const engine = try test_engine.Engine.boot(.{});
    defer engine.shutdown();

    try testing.expectEqual(@as(?Hookup, null), hookupOf(engine.lights));

    _ = try engine.eval("(fbl.render/set-ambient! [0.1 0.1 0.1])");
    _ = try engine.eval("(fbl.render/set-gamma! true)");
    // sun id 1, lamp id 2, spot id 3 (ids increment from boot).
    _ = try engine.eval(
        \\(do (fbl.render/light-add! {:kind :directional :cast-shadows true
        \\                            :dir [0 2 0] :color [0.5 0.6 0.7] :intensity 2})
        \\   (fbl.render/light-add! {:kind :point :pos [1 2 3] :color [1 1 1] :range 7})
        \\   (fbl.render/light-add! {:kind :spot :pos [0 8 0] :dir [0 -1 0]
        \\                           :cast-shadows true :range 24 :inner-deg 0 :outer-deg 90
        \\                           :shadow-bias 0.001 :shadow-strength 0.25})
        \\   nil)
    );

    // The enabled directional owns the dir/color slots (intensity folded
    // into rgb) and carries the caster slot; ambient/gamma ride along.
    var hk = hookupOf(engine.lights).?;
    try testing.expectApproxEqAbs(@as(f64, 1), @as(f64, hk.dir[1]), 0.0001);
    try testing.expectApproxEqAbs(@as(f64, 1.0), @as(f64, hk.light_color[0]), 0.0001);
    try testing.expectApproxEqAbs(@as(f64, 1.2), @as(f64, hk.light_color[1]), 0.0001);
    try testing.expectApproxEqAbs(@as(f64, 0.1), @as(f64, hk.ambient[0]), 0.0001);
    try testing.expect(hk.gamma);
    try testing.expectEqual(@as(usize, 1), hk.point_count);
    try testing.expectApproxEqAbs(@as(f64, 1), @as(f64, hk.points[0].pos[0]), 0.0001);
    try testing.expectEqual(@as(f32, 7), hk.point_range);
    try testing.expect(hk.caster.? == .directional);
    try testing.expectEqual(@as(f32, 0.002), hk.caster.?.directional.bias);

    // Spot slots fill from the degrees: cos(0)=1 inner, cos(90)=0 outer.
    if (hk.spot_count == 1) {
        const sp = hk.spots[0];
        try testing.expectApproxEqAbs(@as(f64, 1), @as(f64, sp.inner_cos), 0.0001);
        try testing.expectApproxEqAbs(@as(f64, 0), @as(f64, sp.outer_cos), 0.0001);
        try testing.expectApproxEqAbs(@as(f64, -1), @as(f64, sp.dir[1]), 0.0001);
        try testing.expectEqual(@as(f32, 24), sp.range);
    } else return error.TestUnexpectedResult;

    // Disabling the directional hands the caster slot to the spot; the
    // explicit :shadow-bias wins over the kind default.
    _ = try engine.eval("(fbl.render/light-set! 1 {:enabled false})");
    hk = hookupOf(engine.lights).?;
    try testing.expect(hk.caster.? == .spot);
    try testing.expectEqual(@as(f32, 0.001), hk.caster.?.spot.bias);
    try testing.expectEqual(@as(f32, 0.25), hk.caster.?.spot.strength);
    try testing.expectEqual(@as(f64, 0), @as(f64, hk.light_color[0]));
}

test "spot caster bias defaults to the perspective base" {
    const engine = try test_engine.Engine.boot(.{});
    defer engine.shutdown();
    _ = try engine.eval("(fbl.render/light-add! {:kind :spot :cast-shadows true})");
    const hk = hookupOf(engine.lights).?;
    try testing.expect(hk.caster.? == .spot);
    try testing.expectEqual(defaultBias(.spot), hk.caster.?.spot.bias);
}

test "moving spotlights fit beside the four room lights" {
    const engine = try test_engine.Engine.boot(.{ .repl = false });
    defer engine.shutdown();
    _ = try engine.eval(
        \\(fbl.render/light-add! {:kind :spot :cast-shadows true})
        \\(for i 1 7 (fbl.render/light-add! {:kind :spot :pos [i 0 0]}))
    );
    var hk = hookupOf(engine.lights).?;
    try testing.expectEqual(@as(usize, 7), hk.spot_count);
    try testing.expectEqual(@as(f32, 6), hk.spots[6].pos[0]);
    try testing.expectEqual(@as(usize, 0), hk.caster.?.spot.slot);
    _ = try engine.eval("(for id 5 8 (fbl.render/light-set! id {:enabled false}))");
    hk = hookupOf(engine.lights).?;
    try testing.expectEqual(@as(usize, 4), hk.spot_count);
    try testing.expectEqual(@as(usize, 0), hk.caster.?.spot.slot);
}

test "point lights can own the shadow-caster slot" {
    const engine = try test_engine.Engine.boot(.{ .repl = false });
    defer engine.shutdown();
    _ = try engine.eval(
        \\(do (fbl.render/light-add! {:kind :directional :dir [0 1 0] :color [1 1 1]})
        \\    (fbl.render/light-add! {:kind :point :pos [2 5 1] :range 12
        \\                            :cast-shadows true :shadow-bias 0.0015 :shadow-strength 0.3})
        \\    nil)
    );
    const hk = hookupOf(engine.lights).?;
    try testing.expect(hk.caster.? == .point);
    try testing.expectEqual(@as(usize, 0), hk.caster.?.point.slot);
    try testing.expectEqual(@as(f32, 0.0015), hk.caster.?.point.bias);
    try testing.expectEqual(@as(f32, 0.3), hk.caster.?.point.strength);
    try testing.expectEqual(@as(f32, 12), hk.caster.?.point.range);

    // A directional caster earlier in the list still wins the one slot.
    _ = try engine.eval("(fbl.render/light-set! 1 {:cast-shadows true})");
    const hk2 = hookupOf(engine.lights).?;
    try testing.expect(hk2.caster.? == .directional);
}
