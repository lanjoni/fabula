const std = @import("std");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");
const lighting = @import("lighting.zig");

// The fbl.render light cfuns (docs/protocol.md render/): the light rig
// with the budget policy (one shadow-caster + 4 point/spot, floors not
// ceilings). Per-light pos/color/intensity are stored here and reach
// the lit shader with Phase 5's shader hookup; today the harness keeps
// its default directional config.

var registered: ?*State = null;

pub fn register(env: [*c]j.JanetTable, s: *State) fbl.Error!void {
    registered = s;
    const mod = try fbl.module(env, "render");
    j.janet_def(mod, "light-add!", j.janet_wrap_cfunction(&cfunAdd), "(fbl.render/light-add! props) -> id\n\nAdd a light: :kind :directional | :point | :spot (required), :cast-shadows (default false), :enabled (default true), :pos [x y z], :color [r g b] floats, :intensity (default 1). Over MAX lights throws; over-budget lights are admitted with a one-time latch warning (the budget is a floor, not a ceiling).");
    j.janet_def(mod, "light-remove!", j.janet_wrap_cfunction(&cfunRemove), "(fbl.render/light-remove! id)\n\nRemove a light by id (from light-add!).");
    j.janet_def(mod, "light-set!", j.janet_wrap_cfunction(&cfunSet), "(fbl.render/light-set! id props)\n\nUpdate a light's props. Only the given keys change; kind/shadow/enabled changes recompute the budget rig.");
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
    color: [3]f32 = .{ 1, 1, 1 },
    intensity: f32 = 1,
};

pub const State = struct {
    allocator: std.mem.Allocator,
    rig: lighting.Rig = .{},
    entries: std.ArrayListUnmanaged(Entry) = .empty,
    next_id: u32 = 1,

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
    st.entries.items[i] = entry;
    // Budget rig only changes when the admission-relevant flags change.
    if (entry.kind != before.kind or entry.casts_shadow != before.casts_shadow or entry.enabled != before.enabled) st.rebuild();
    return j.janet_wrap_nil();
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
