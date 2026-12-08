const std = @import("std");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");
const nav = @import("nav.zig");

// The fbl.nav/ cfuns (docs/protocol.md nav/): one active navmesh,
// baked from geometry at level load, queried per frame. Mesh handles
// from fbl.render/load-gltf are not supported as bake input yet; only
// the soup table form ({:verts [...] :tris [...]}) is implemented.

var registered: ?*State = null;

pub fn register(env: [*c]j.JanetTable, s: *State) fbl.Error!void {
    registered = s;
    const mod = try fbl.module(env, "nav");
    j.janet_def(mod, "bake!", j.janet_wrap_cfunction(&cfunBake), "(fbl.nav/bake! meshes opts)\n\nBake a navmesh, replacing the previous one (a rebake swaps it). meshes is an array of {:verts [...] :tris [...]} soup tables (flat x y z triangles, winding facing up); opts: :radius (agent radius, drives the cell size; default 0.4). Mesh handles from fbl.render/load-gltf are not supported as bake input yet; pass soup tables {:verts :tris}. A failed bake throws with Recast's log.");
    j.janet_def(mod, "find-path", j.janet_wrap_cfunction(&cfunFindPath), "(fbl.nav/find-path from to)\n\nWalkable waypoints from -> to as an array of [x y z], or nil when an endpoint is off the mesh or no corridor exists. Unreachable goals yield a partial path when one exists.");
    j.janet_def(mod, "random-point", j.janet_wrap_cfunction(&cfunRandomPoint), "(fbl.nav/random-point)\n\nA random walkable point [x y z] on the navmesh, or nil before any bake.");
    try fbl.merge(env, "nav");
}

pub fn clearRegistered(s: *State) void {
    if (registered == s) registered = null;
}

pub const State = struct {
    allocator: std.mem.Allocator,
    navmesh: ?*nav.Nav = null,
    bake_log: [nav.bake_log_size]u8 = undefined,
    // Fixed-seed wander PRNG (the Zig demo's seed): fine for demo
    // wander goals; games wanting a seed pass a soup and rebake anyway.
    rng: nav.random_source.Source = undefined,

    pub fn init(allocator: std.mem.Allocator) State {
        return .{ .allocator = allocator };
    }

    // Seed the wander PRNG: must run after heap placement (init points
    // the RandomSource callback at this struct's field).
    pub fn seedRng(self: *State) void {
        self.rng.init(0xfab1a);
    }

    pub fn deinit(self: *State) void {
        if (self.navmesh) |m| m.destroy();
        self.navmesh = null;
    }
};

fn state() *State {
    return registered orelse j.janet_panic("nav state not initialized");
}

var msg_buf: [192]u8 = undefined;

fn seqF32(v: j.Janet, comptime fname: []const u8, what: []const u8, alloc: std.mem.Allocator) []f32 {
    if (j.janet_checktype(v, j.JANET_TUPLE) == 0 and j.janet_checktype(v, j.JANET_ARRAY) == 0)
        fbl.panicFmt(&msg_buf, "fbl.nav/{s}: {s} must be a flat number array", .{ fname, what });
    const len = j.janet_length(v);
    if (@mod(len, 3) != 0)
        fbl.panicFmt(&msg_buf, "fbl.nav/{s}: {s} length must be a multiple of 3", .{ fname, what });
    const out = alloc.alloc(f32, @intCast(len)) catch j.janet_panic("fbl.nav: out of memory");
    for (0..@intCast(len)) |i| {
        const item = j.janet_get(v, j.janet_wrap_integer(@intCast(i)));
        if (j.janet_checktype(item, j.JANET_NUMBER) == 0)
            fbl.panicFmt(&msg_buf, "fbl.nav/{s}: {s} entries must be numbers", .{ fname, what });
        out[i] = @floatCast(j.janet_unwrap_number(item));
    }
    return out;
}

fn readSoup(v: j.Janet, comptime fname: []const u8, verts: *std.ArrayListUnmanaged(f32), tris: *std.ArrayListUnmanaged(i32)) void {
    if (j.janet_checktype(v, j.JANET_TABLE) == 0 and j.janet_checktype(v, j.JANET_STRUCT) == 0)
        fbl.panicFmt(&msg_buf, "fbl.nav/{s}: meshes entries must be soup tables with :verts and :tris", .{fname});
    const soup_verts = seqF32(j.janet_get(v, j.janet_ckeywordv("verts")), fname, ":verts", fbl.allocator);
    defer fbl.allocator.free(soup_verts);
    const soup_tris = seqF32(j.janet_get(v, j.janet_ckeywordv("tris")), fname, ":tris", fbl.allocator);
    defer fbl.allocator.free(soup_tris);
    verts.appendSlice(fbl.allocator, soup_verts) catch j.janet_panic("fbl.nav: out of memory");
    // Triangle indices are whole numbers inside the accumulated soup.
    const vert_count: f32 = @floatFromInt(verts.items.len / 3);
    for (soup_tris) |t| {
        if (t < 0 or @trunc(t) != t or t >= vert_count)
            j.janet_panic("fbl.nav: :tris index out of bounds");
    }
    tris.ensureUnusedCapacity(fbl.allocator, soup_tris.len) catch j.janet_panic("fbl.nav: out of memory");
    for (soup_tris) |t| tris.appendAssumeCapacity(@intFromFloat(t));
}

fn cfunBake(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const st = state();
    if (j.janet_checktype(argv[0], j.JANET_TUPLE) == 0 and j.janet_checktype(argv[0], j.JANET_ARRAY) == 0)
        j.janet_panic("fbl.nav/bake!: meshes must be an array");

    var verts: std.ArrayListUnmanaged(f32) = .empty;
    var tris: std.ArrayListUnmanaged(i32) = .empty;
    defer {
        verts.deinit(fbl.allocator);
        tris.deinit(fbl.allocator);
    }
    const n = j.janet_length(argv[0]);
    if (n < 1) j.janet_panic("fbl.nav/bake!: meshes must not be empty");
    for (0..@intCast(n)) |i| {
        const entry = j.janet_get(argv[0], j.janet_wrap_integer(@intCast(i)));
        if (j.janet_checktype(entry, j.JANET_NUMBER) != 0)
            j.janet_panic("fbl.nav/bake!: mesh handles are not supported as bake input yet; pass soup tables {:verts :tris} for now");
        readSoup(entry, "bake!", &verts, &tris);
    }

    var radius: f32 = 0.4;
    if (j.janet_checktype(argv[1], j.JANET_TABLE) != 0 or j.janet_checktype(argv[1], j.JANET_STRUCT) != 0) {
        const r = j.janet_get(argv[1], j.janet_ckeywordv("radius"));
        if (j.janet_checktype(r, j.JANET_NIL) == 0) {
            if (j.janet_checktype(r, j.JANET_NUMBER) == 0)
                j.janet_panic("fbl.nav/bake!: :radius must be a number");
            radius = @floatCast(j.janet_unwrap_number(r));
            if (radius <= 0) j.janet_panic("fbl.nav/bake!: :radius must be positive");
        }
    } else {
        j.janet_panic("fbl.nav/bake!: opts must be a table or struct");
    }

    const baked = nav.Nav.bake(st.allocator, .{ .radius = radius }, verts.items, tris.items, &st.bake_log) catch {
        const log_text = std.mem.sliceTo(&st.bake_log, 0);
        var buf: [nav.bake_log_size + 128]u8 = undefined;
        fbl.panicFmt(&buf, "fbl.nav/bake!: navmesh bake failed: {s}", .{log_text});
    };
    // A rebake replaces the active navmesh only after a successful bake.
    if (st.navmesh) |old| old.destroy();
    st.navmesh = baked;
    return j.janet_wrap_nil();
}

fn vec3At(v: j.Janet, comptime fname: []const u8, what: []const u8) [3]f32 {
    if (j.janet_checktype(v, j.JANET_TUPLE) == 0 and j.janet_checktype(v, j.JANET_ARRAY) == 0)
        fbl.panicFmt(&msg_buf, "fbl.nav/{s}: {s} must be [x y z]", .{ fname, what });
    if (j.janet_length(v) != 3)
        fbl.panicFmt(&msg_buf, "fbl.nav/{s}: {s} must have 3 numbers", .{ fname, what });
    var out: [3]f32 = undefined;
    inline for (0..3) |i| {
        const item = j.janet_get(v, j.janet_wrap_integer(@intCast(i)));
        if (j.janet_checktype(item, j.JANET_NUMBER) == 0)
            fbl.panicFmt(&msg_buf, "fbl.nav/{s}: {s} entries must be numbers", .{ fname, what });
        out[i] = @floatCast(j.janet_unwrap_number(item));
    }
    return out;
}

fn tuple3(v: [3]f32) j.Janet {
    const tuple = j.janet_tuple_begin(3);
    inline for (0..3) |i| tuple[@intCast(i)] = j.janet_wrap_number(v[i]);
    return j.janet_wrap_tuple(j.janet_tuple_end(tuple));
}

fn cfunFindPath(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const st = state();
    const m = st.navmesh orelse j.janet_panic("fbl.nav/find-path: no navmesh (bake! first)");
    const from = vec3At(argv[0], "find-path", "from");
    const to = vec3At(argv[1], "find-path", "to");
    var points: [nav.straight_max][3]f32 = undefined;
    const result = m.findPath(from, to, &points) orelse return j.janet_wrap_nil();

    const arr = j.janet_wrap_array(j.janet_array(@intCast(result.len)));
    j.janet_gcroot(arr);
    defer _ = j.janet_gcunroot(arr);
    for (0..result.len) |i| {
        j.janet_put(arr, j.janet_wrap_integer(@intCast(i)), tuple3(points[i]));
    }
    return arr;
}

fn cfunRandomPoint(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    _ = argc;
    _ = argv;
    const st = state();
    const m = st.navmesh orelse j.janet_panic("fbl.nav/random-point: no navmesh (bake! first)");
    const point = m.randomPoint(st.rng.inner) orelse return j.janet_wrap_nil();
    return tuple3(point);
}

// --- tests ---

const testing = std.testing;
const c = j;
const test_engine = @import("engine.zig");

// Matches the nav seam's test level: floor + a full wall box (y 0..3)
// that forces a detour around its ends (|z| > 5). Winding mirrors
// nav.zig's geometry helpers (floor up, box faces outward).
const test_level =
    \\ {:verts [ -15 0 15  15 0 15  15 0 -15  -15 0 -15
    \\            -0.5 0 -5  0.5 0 -5  0.5 0 5  -0.5 0 5
    \\            -0.5 3 -5  0.5 3 -5  0.5 3 5  -0.5 3 5 ]
    \\   :tris [0 1 2  0 2 3
    \\          4 7 6  4 6 5
    \\          8 9 10  8 10 11
    \\          4 5 9  4 9 8
    \\          6 7 11  6 11 10
    \\          7 4 8  7 8 11
    \\          5 6 10  5 10 9]}
;

test "nav cfuns: bake, find-path and random-point" {
    const engine = try test_engine.Engine.boot(.{});
    defer engine.shutdown();

    try testing.expectError(error.EvalFailed, engine.eval("(fbl.nav/find-path [0 0 0] [5 0 0])"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.nav/bake! [] {})"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.nav/bake! @{} {})"));

    _ = try engine.eval("(fbl.nav/bake! [" ++ test_level ++
        \\ ] {:radius 0.3})
    );

    // Path around the wall's south end (|z| > 5); wall blocks the direct line.
    const len = try engine.eval("(length (fbl.nav/find-path [-6 0 0] [6 0 0]))");
    try testing.expect(@as(i32, @intCast(c.janet_unwrap_integer(len))) >= 3);

    const point = try engine.eval("(fbl.nav/random-point)");
    try testing.expect(c.janet_checktype(point, c.JANET_TUPLE) != 0);

    // Off-mesh endpoint -> nil.
    const off = try engine.eval("(fbl.nav/find-path [0 0 0] [9000 0 9000])");
    try testing.expect(c.janet_checktype(off, c.JANET_NIL) != 0);

    // Rebake replaces the active navmesh without leaking/throwing.
    _ = try engine.eval("(fbl.nav/bake! [" ++ test_level ++ "] {:radius 0.5})");
    _ = try engine.eval("(fbl.nav/find-path [-6 0 0] [6 0 0])");

    // Invalid soup: wrong index throws.
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.nav/bake! [{:verts [0 0 0] :tris [0 1 2]}] {})"));
    // Non-multiple-of-3 vert row throws.
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.nav/bake! [{:verts [0 0] :tris []}] {})"));
}
