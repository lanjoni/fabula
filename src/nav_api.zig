const std = @import("std");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");
const nav = @import("nav.zig");
const assets = @import("render_assets.zig");
const assets_api = @import("render_assets_api.zig");

var registered: ?*State = null;

pub fn register(env: [*c]j.JanetTable, s: *State) fbl.Error!void {
    registered = s;
    const mod = try fbl.module(env, "nav");
    j.janet_def(mod, "bake!", j.janet_wrap_cfunction(&cfunBake), "(fbl.nav/bake! meshes opts)\n\nReplace the active navmesh. Pass a mesh handle, a geometry reference {:mesh handle :node index}, a soup {:verts [...] :tris [...]}, or a sequence of these. Soup uses flat x y z coordinates and local triangle indices with upward winding. :radius sets the agent radius (default 0.4). A failed bake keeps the current navmesh. Pass nil to clear it.");
    j.janet_def(mod, "find-path", j.janet_wrap_cfunction(&cfunFindPath), "(fbl.nav/find-path from to)\n\nWalkable waypoints from -> to as an array of [x y z], or nil when an endpoint is off the mesh or no corridor exists. Unreachable goals yield a partial path when one exists.");
    j.janet_def(mod, "random-point", j.janet_wrap_cfunction(&cfunRandomPoint), "(fbl.nav/random-point)\n\nA random walkable point [x y z] on the active navmesh, or nil if sampling fails. Requires a navmesh.");
    try fbl.merge(env, "nav");
}

pub fn clearRegistered(s: *State) void {
    if (registered == s) registered = null;
}

pub const State = struct {
    allocator: std.mem.Allocator,
    assets: *assets.State,
    navmesh: ?*nav.Nav = null,
    bake_log: [nav.bake_log_size]u8 = undefined,
    // Fixed-seed wander PRNG (the Zig demo's seed): fine for demo
    // wander goals; games wanting a seed pass a soup and rebake anyway.
    rng: nav.random_source.Source = undefined,

    pub fn init(allocator: std.mem.Allocator, render: *assets.State) State {
        return .{ .allocator = allocator, .assets = render };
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

const BakeError = nav.Error || assets.GeometryError || error{ InvalidMeshes, InvalidVerts, InvalidTris, InvalidRadius };

fn appendSoup(
    allocator: std.mem.Allocator,
    soup: j.Janet,
    verts: *std.ArrayListUnmanaged(f32),
    tris: *std.ArrayListUnmanaged(u32),
) BakeError!void {
    var vert_values: [*c]const j.Janet = null;
    var tri_values: [*c]const j.Janet = null;
    var vert_len: i32 = 0;
    var tri_len: i32 = 0;
    const vert_field = j.janet_get(soup, j.janet_ckeywordv("verts"));
    const tri_field = j.janet_get(soup, j.janet_ckeywordv("tris"));
    if (j.janet_indexed_view(vert_field, &vert_values, &vert_len) == 0 or vert_len == 0 or @mod(vert_len, 3) != 0)
        return error.InvalidVerts;
    if (j.janet_indexed_view(tri_field, &tri_values, &tri_len) == 0 or tri_len == 0 or @mod(tri_len, 3) != 0)
        return error.InvalidTris;

    const base = verts.items.len / 3;
    const count: usize = @intCast(@divExact(vert_len, 3));
    if (base > std.math.maxInt(i32) - count) return error.InvalidVerts;
    try verts.ensureUnusedCapacity(allocator, @intCast(vert_len));
    try tris.ensureUnusedCapacity(allocator, @intCast(tri_len));
    for (vert_values[0..@intCast(vert_len)]) |value| {
        verts.appendAssumeCapacity(fbl.finiteFloat(value) orelse return error.InvalidVerts);
    }
    for (tri_values[0..@intCast(tri_len)]) |value| {
        if (j.janet_checktype(value, j.JANET_NUMBER) == 0) return error.InvalidTris;
        const index = j.janet_unwrap_number(value);
        if (!(index >= 0 and index < @as(f64, @floatFromInt(count)) and @floor(index) == index))
            return error.InvalidTris;
        tris.appendAssumeCapacity(@as(u32, @intCast(base)) + @as(u32, @intFromFloat(index)));
    }
}

fn appendInput(st: *State, value: j.Janet, out: *assets.Geometry) BakeError!void {
    if (fbl.isMap(value) and j.janet_checktype(j.janet_get(value, j.janet_ckeywordv("mesh")), j.JANET_NIL) != 0) {
        return appendSoup(st.allocator, value, &out.verts, &out.tris);
    }
    const ref = assets_api.meshRef(value) orelse return error.InvalidMeshes;
    return st.assets.appendGeometry(ref.handle, ref.node, st.allocator, out);
}

fn bake(st: *State, meshes: j.Janet, options: j.Janet) BakeError!*nav.Nav {
    const raw_radius = j.janet_get(options, j.janet_ckeywordv("radius"));
    const radius = if (j.janet_checktype(raw_radius, j.JANET_NIL) != 0)
        0.4
    else
        fbl.finiteFloat(raw_radius) orelse return error.InvalidRadius;
    if (!(radius / 4 > 0)) return error.InvalidRadius;

    var geometry: assets.Geometry = .{};
    defer geometry.deinit(st.allocator);
    if (fbl.isMap(meshes) or j.janet_checktype(meshes, j.JANET_NUMBER) != 0) {
        try appendInput(st, meshes, &geometry);
    } else {
        var soups: [*c]const j.Janet = null;
        var len: i32 = 0;
        if (j.janet_indexed_view(meshes, &soups, &len) == 0 or len == 0) return error.InvalidMeshes;
        for (soups[0..@intCast(len)]) |soup| try appendInput(st, soup, &geometry);
    }
    const tris: []const i32 = @ptrCast(geometry.tris.items);
    return nav.Nav.bake(st.allocator, .{ .radius = radius }, geometry.verts.items, tris, &st.bake_log);
}

fn cfunBake(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const st = state();
    if (!fbl.isMap(argv[1])) j.janet_panic("fbl.nav/bake!: opts must be a table or struct");
    if (j.janet_checktype(argv[0], j.JANET_NIL) != 0) {
        st.deinit();
        return j.janet_wrap_nil();
    }
    st.bake_log[0] = 0;
    const baked = bake(st, argv[0], argv[1]) catch |err| switch (err) {
        error.InvalidMeshes => j.janet_panic("fbl.nav/bake!: expected a mesh reference, soup table or sequence of geometry inputs"),
        error.InvalidMesh => j.janet_panic("fbl.nav/bake!: mesh geometry is unavailable"),
        error.InvalidVerts => j.janet_panic("fbl.nav/bake!: :verts must contain finite x y z coordinates"),
        error.InvalidTris => j.janet_panic("fbl.nav/bake!: :tris must contain groups of three local vertex indices"),
        error.InvalidRadius => j.janet_panic("fbl.nav/bake!: :radius must be a finite positive number"),
        else => {
            const log_text = std.mem.sliceTo(&st.bake_log, 0);
            var buf: [nav.bake_log_size + 128]u8 = undefined;
            fbl.panicFmt(&buf, "fbl.nav/bake!: {s} {s}", .{ @errorName(err), log_text });
        },
    };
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

test "nav bake uses local triangle indices for each soup" {
    const engine = try test_engine.Engine.boot(.{ .repl = false });
    defer engine.shutdown();
    _ = try engine.eval(
        \\(fbl.nav/bake!
        \\  [{:verts [-25 0 5 -15 0 5 -15 0 -5 -25 0 -5] :tris [0 1 2 0 2 3]}
        \\   {:verts [15 0 5 25 0 5 25 0 -5 15 0 -5] :tris [0 1 2 0 2 3]}]
        \\  {:radius 0.3})
    );
    try testing.expect(try engine.evalBoolean("(array? (fbl.nav/find-path [-22 0 0] [-18 0 0]))"));
    try testing.expect(try engine.evalBoolean("(array? (fbl.nav/find-path [18 0 0] [22 0 0]))"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.nav/bake! {:verts [0 0 0] :tris [0 1 2]} {})"));
    try testing.expect(try engine.evalBoolean("(array? (fbl.nav/find-path [18 0 0] [22 0 0]))"));
}

test "one glTF node supplies static collision and navigation geometry" {
    const engine = try test_engine.Engine.boot(.{ .repl = false });
    defer engine.shutdown();
    const hooks = struct {
        fn load(_: *anyopaque, _: u32, _: [:0]const u8) bool {
            return true;
        }
        fn unload(_: *anyopaque, _: u32) void {}
        fn geometry(_: *anyopaque, _: u32, range: ?assets.PrimitiveRange, allocator: std.mem.Allocator, out: *assets.Geometry) assets.GeometryError!void {
            if (range == null or range.?.start != 0 or range.?.count != 1) return error.InvalidMesh;
            try out.verts.appendSlice(allocator, &.{ -5, 0, 5, 5, 0, 5, 5, 0, -5, -5, 0, -5 });
            try out.tris.appendSlice(allocator, &.{ 0, 1, 2, 0, 2, 3 });
        }
    };
    engine.assets.setLoader(.{ .ctx = engine.assets, .load = hooks.load, .unload = hooks.unload, .geometry = hooks.geometry });
    _ = try engine.eval(
        \\(def level (fbl.render/load-gltf "examples/feles-level/assets/level1.glb"))
        \\(def floor (get (get (fbl.render/gltf-nodes level) 1) :mesh))
        \\(def collider (fbl.phys/body-add! {:origin :level :motion :static :shape {:kind :mesh :mesh floor}}))
        \\(fbl.nav/bake! floor {})
    );
    try testing.expect(try engine.evalBoolean("(= collider (get (fbl.phys/raycast [0 5 0] [0 -5 0]) :body))"));
    try testing.expect(try engine.evalBoolean("(array? (fbl.nav/find-path [-4 0 0] [4 0 0]))"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.nav/bake! {:mesh level :node 0} {})"));
    try testing.expect(try engine.evalBoolean("(array? (fbl.nav/find-path [-4 0 0] [4 0 0]))"));
    _ = try engine.eval("(fbl.ent/remove-by-origin! :level) (fbl.nav/bake! nil {})");
    try testing.expect(try engine.evalBoolean("(nil? (fbl.phys/raycast [0 5 0] [0 -5 0]))"));
    try testing.expect(engine.nav.?.navmesh == null);
}
