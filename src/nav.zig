const std = @import("std");
const zrecast = @import("zrecast");

// Navmesh bake + Detour path query behind one
// seam (docs/protocol.md nav/). Level geometry enters as an indexed
// triangle soup (right-handed, Y up) — the same arrays a level import or
// a procedural arena produces. Only static geometry is baked; dynamic
// bodies never enter the mesh, so paths flow through them and pushing
// changes nothing about walkability.
//
// Layer model: bake once at level load (Recast), then query per frame
// (Detour). The bake allocates through the process-global zrecast seam,
// installed for the duration; the query allocates nothing afterwards
// (its node pool is fixed at init), so findPath is hot-path safe with
// caller-provided output buffers.

pub const Agent = struct {
    radius: f32 = 0.4,
    height: f32 = 1.8,
    climb: f32 = 0.4,
    max_slope_deg: f32 = 50,
};

pub const Error = error{
    InvalidArgument,
    OutOfMemory,
    BadFormat,
    UnsupportedVersion,
    BufferTooSmall,
    BakeFailed,
    EmptyResult,
    QueryFailed,
    OutOfNodes,
    TileOccupied,
    NavMeshFull,
    SearchInProgress,
    NoSearch,
    NotFound,
    AlreadyBuilt,
    CrowdFull,
};

/// Detour A* node pool size; bounds the corridor a single findPath walks.
const query_max_nodes = 2048;
pub const find_corridor_max = 256;
pub const straight_max = 64;

/// One-line bake log on failure (Recast reports failure only in its log).
pub const bake_log_size = 1024;

pub const FindResult = struct {
    len: usize,
    /// Best effort: the goal was unreachable or the buffer ran out; the
    /// prefix still ends near the goal, so an agent can walk it and
    /// re-plan. Non-partial means the goal polygon was reached.
    partial: bool,
};

pub const Nav = struct {
    allocator: std.mem.Allocator,
    mesh: zrecast.NavMesh,
    query: zrecast.NavMeshQuery,
    filter: zrecast.Filter,
    agent: Agent,
    poly_count: u32,

    /// Bakes the walkable surface from an indexed triangle soup. Cell
    /// size derives from the agent radius (radius/2), the other bake
    /// knobs from zrecast's defaults. Recast reports a failed bake
    /// only in its log: when `log_out` is given, the text lands there
    /// (the host decides how to surface it; engine modules never log).
    pub fn bake(
        allocator: std.mem.Allocator,
        agent: Agent,
        verts: []const f32,
        tris: []const i32,
        log_out: ?*[bake_log_size]u8,
    ) Error!*Nav {
        try zrecast.setAllocator(allocator);
        defer zrecast.resetAllocator();

        var config = zrecast.defaultConfig();
        config.cell_size = agent.radius / 2;
        config.cell_height = config.cell_size / 2;
        config.agent_height = agent.height;
        config.agent_radius = agent.radius;
        config.agent_max_climb = agent.climb;
        config.agent_max_slope = agent.max_slope_deg;

        var log_buf: [bake_log_size]u8 = @splat(0);
        const poly = zrecast.PolyMesh.bake(config, .{ .verts = verts, .tris = tris }, null, &log_buf) catch |e| {
            if (log_out) |out| @memcpy(out, &log_buf);
            return e;
        };
        defer poly.deinit();

        const mesh = try zrecast.NavMesh.initFromPolyMesh(poly, null);
        errdefer mesh.deinit();
        var query = try zrecast.NavMeshQuery.init(mesh, query_max_nodes);
        errdefer query.deinit();

        const self = try allocator.create(Nav);
        self.* = .{
            .allocator = allocator,
            .mesh = mesh,
            .query = query,
            .filter = zrecast.defaultFilter(),
            .agent = agent,
            .poly_count = mesh.polyCount(),
        };
        return self;
    }

    pub fn destroy(self: *Nav) void {
        const allocator = self.allocator;
        // The same seam window as bake: Detour frees what it allocated at
        // create time through the installed allocator, so it must see the
        // same one at destroy.
        zrecast.setAllocator(allocator) catch {};
        defer zrecast.resetAllocator();
        self.query.deinit();
        self.mesh.deinit();
        allocator.destroy(self);
    }

    /// Walkable waypoints from `from` to `to`, written into `out_points`
    /// (prefix used = result.len). Returns null when either endpoint is
    /// off the mesh or no corridor exists. Waypoint 0 is the start,
    /// the last is the goal (or its nearest reachable point).
    pub fn findPath(self: *Nav, from: [3]f32, to: [3]f32, out_points: [][3]f32) ?FindResult {
        if (out_points.len < 2) return null;
        const extents = [3]f32{ self.agent.radius, self.agent.height, self.agent.radius };
        const near_from = self.query.findNearestPoly(from, extents, &self.filter) catch return null;
        const near_to = self.query.findNearestPoly(to, extents, &self.filter) catch return null;
        if (near_from.ref == null or near_to.ref == null) return null;

        var corridor: [find_corridor_max]zrecast.PolyRef = undefined;
        const path = self.query.findPath(
            near_from.ref.?,
            near_to.ref.?,
            near_from.point,
            near_to.point,
            &self.filter,
            &corridor,
        ) catch return null;
        if (path.len == 0) return null;

        var corners: [straight_max][3]f32 = undefined;
        const straight = self.query.findStraightPath(
            near_from.point,
            near_to.point,
            corridor[0..path.len],
            .{},
            &corners,
            null,
            null,
        ) catch return null;
        if (straight.len == 0) return null;

        const len = @min(straight.len, out_points.len);
        @memcpy(out_points[0..len], corners[0..len]);
        return .{
            .len = len,
            .partial = path.partial or straight.partial,
        };
    }

    /// A random walkable point (for wander goals). Returns null when no
    /// mesh or the query fails.
    pub fn randomPoint(self: *Nav, random: zrecast.RandomSource) ?[3]f32 {
        const found = (self.query.findRandomPoint(&self.filter, random) catch return null).point;
        return found;
    }

    /// Walkable surface as an indexed triangle soup for debug drawing.
    /// Convex polygons fan-triangulated over the tiles' coarse verts
    /// (off-mesh connections skipped). Owned by the caller: free both
    /// slices with the allocator passed in, or discard the whole struct
    /// via `deinit`.
    pub const DebugSurface = struct {
        verts: []f32,
        tris: []u32,

        pub fn deinit(self: DebugSurface, allocator: std.mem.Allocator) void {
            allocator.free(self.verts);
            allocator.free(self.tris);
        }
    };

    pub fn debugSurface(self: *Nav, allocator: std.mem.Allocator) Error!DebugSurface {
        var verts = std.ArrayListUnmanaged(f32).empty;
        errdefer verts.deinit(allocator);
        var tris = std.ArrayListUnmanaged(u32).empty;
        errdefer tris.deinit(allocator);

        const tile_count = self.mesh.tileCount();
        var tile_i: u32 = 0;
        while (tile_i < tile_count) : (tile_i += 1) {
            const tile = try self.mesh.tileRefAtIndex(tile_i);
            const info = try self.mesh.tileInfo(tile);
            const tile_verts = try allocator.alloc([3]f32, @intCast(info.vert_count));
            defer allocator.free(tile_verts);
            try self.mesh.tileVerts(tile, 0, tile_verts);
            const base: u32 = @intCast(verts.items.len / 3);
            for (tile_verts) |v| try verts.appendSlice(allocator, &v);

            var poly_i: i32 = 0;
            while (poly_i < info.poly_count) : (poly_i += 1) {
                const pref = try self.mesh.tilePolyRef(tile, @intCast(poly_i));
                const poly = try self.mesh.polyInfo(pref);
                if (poly.type != @intFromEnum(zrecast.PolyType.ground) or poly.vert_count < 3) continue;
                var k: usize = 1;
                while (k + 1 < poly.vert_count) : (k += 1) {
                    try tris.appendSlice(allocator, &.{
                        base + poly.verts[0],
                        base + poly.verts[k],
                        base + poly.verts[k + 1],
                    });
                }
            }
        }

        return .{
            .verts = try verts.toOwnedSlice(allocator),
            .tris = try tris.toOwnedSlice(allocator),
        };
    }
};

pub const random_source = struct {
    /// XOR-shift source for the RandomSource seam. Must live at a stable
    /// address while in use: init() points the seam callback at this
    /// struct, so declare `var` and pass `src.inner` to the query.
    pub const Source = struct {
        state: u32,
        inner: zrecast.RandomSource,

        pub fn init(self: *Source, seed: u32) void {
            self.state = seed | 1;
            self.inner = .{ .next = &Source.next, .user = &self.state };
        }

        fn next(user: ?*anyopaque) callconv(.c) f32 {
            const state: *u32 = @ptrCast(@alignCast(user.?));
            var x = state.*;
            x ^= x << 13;
            x ^= x >> 17;
            x ^= x << 5;
            state.* = x;
            return @as(f32, @floatFromInt(x >> 8)) / @as(f32, @floatFromInt(1 << 24));
        }
    };
};

// --- geometry helpers (level meshes -> triangle soup) ---

pub const geometry = struct {
    /// Appends a flat Y-up square of half-extent `he` at `pos`, two
    /// triangles with upward winding.
    pub fn appendPlane(
        verts: *std.ArrayListUnmanaged(f32),
        tris: *std.ArrayListUnmanaged(i32),
        allocator: std.mem.Allocator,
        pos: [3]f32,
        he: [2]f32,
    ) !void {
        const base: i32 = @intCast(verts.items.len / 3);
        const x0 = pos[0] - he[0];
        const x1 = pos[0] + he[0];
        const z0 = pos[2] - he[1];
        const z1 = pos[2] + he[1];
        try verts.appendSlice(allocator, &.{
            x0, pos[1], z1,
            x1, pos[1], z1,
            x1, pos[1], z0,
            x0, pos[1], z0,
        });
        try tris.appendSlice(allocator, &.{ base, base + 1, base + 2, base, base + 2, base + 3 });
    }

    /// Appends an axis-aligned box (12 triangles). Winding follows each
    /// face outward, so Recast's slope marks see the right normals.
    pub fn appendBox(
        verts: *std.ArrayListUnmanaged(f32),
        tris: *std.ArrayListUnmanaged(i32),
        allocator: std.mem.Allocator,
        pos: [3]f32,
        he: [3]f32,
    ) !void {
        const corners = [8][3]f32{
            .{ pos[0] - he[0], pos[1] - he[1], pos[2] - he[2] },
            .{ pos[0] + he[0], pos[1] - he[1], pos[2] - he[2] },
            .{ pos[0] + he[0], pos[1] - he[1], pos[2] + he[2] },
            .{ pos[0] - he[0], pos[1] - he[1], pos[2] + he[2] },
            .{ pos[0] - he[0], pos[1] + he[1], pos[2] - he[2] },
            .{ pos[0] + he[0], pos[1] + he[1], pos[2] - he[2] },
            .{ pos[0] + he[0], pos[1] + he[1], pos[2] + he[2] },
            .{ pos[0] - he[0], pos[1] + he[1], pos[2] + he[2] },
        };
        const base: i32 = @intCast(verts.items.len / 3);
        for (corners) |c| try verts.appendSlice(allocator, &c);
        try tris.appendSlice(allocator, &.{
            // bottom (-Y)
            base + 0, base + 3, base + 2,
            base + 0, base + 2, base + 1,
            // top (+Y)
            base + 4, base + 5, base + 6,
            base + 4, base + 6, base + 7,
            // -Z
            base + 0, base + 1, base + 5,
            base + 0, base + 5, base + 4,
            // +Z
            base + 2, base + 3, base + 7,
            base + 2, base + 7, base + 6,
            // -X
            base + 3, base + 0, base + 4,
            base + 3, base + 4, base + 7,
            // +X
            base + 1, base + 2, base + 6,
            base + 1, base + 6, base + 5,
        });
    }
};

// --- tests ---

const testing = std.testing;

const Mesh = struct {
    verts: std.ArrayListUnmanaged(f32) = .empty,
    tris: std.ArrayListUnmanaged(i32) = .empty,

    fn deinit(self: *Mesh) void {
        self.verts.deinit(testing.allocator);
        self.tris.deinit(testing.allocator);
    }

    fn plane(self: *Mesh, he: [2]f32) !void {
        try geometry.appendPlane(&self.verts, &self.tris, testing.allocator, .{ 0, 0, 0 }, he);
    }

    fn box(self: *Mesh, pos: [3]f32, he: [3]f32) !void {
        try geometry.appendBox(&self.verts, &self.tris, testing.allocator, pos, he);
    }
};

fn bake(mesh: *Mesh, agent: Agent) !*Nav {
    return Nav.bake(testing.allocator, agent, mesh.verts.items, mesh.tris.items, null);
}

test "path detours around a wall" {
    var mesh = Mesh{};
    defer mesh.deinit();
    try mesh.plane(.{ 15, 15 });
    try mesh.box(.{ 0, 1.5, 0 }, .{ 0.5, 1.5, 5 });

    const navmesh = try bake(&mesh, .{});
    defer navmesh.destroy();
    try testing.expect(navmesh.poly_count > 0);

    var path: [straight_max][3]f32 = undefined;
    const result = navmesh.findPath(.{ -6, 0, 0 }, .{ 6, 0, 0 }, &path).?;
    try testing.expect(result.len >= 3);
    // Endpoints anchor the query; the middle must swing around the wall
    // ends (|z| 5) and never enter the eroded wall footprint.
    try testing.expectApproxEqAbs(@as(f32, -6), path[0][0], 0.001);
    try testing.expectApproxEqAbs(@as(f32, 6), path[result.len - 1][0], 0.001);
    var max_z: f32 = 0;
    for (path[1 .. result.len - 1]) |p| {
        max_z = @max(max_z, @abs(p[2]));
        try testing.expect(!(@abs(p[0]) < 0.9 and @abs(p[2]) < 4.9));
    }
    try testing.expect(max_z > 4);
    try testing.expect(!result.partial);
}

test "a gap too wide to cross yields a partial path on the start island" {
    var mesh = Mesh{};
    defer mesh.deinit();
    try geometry.appendPlane(&mesh.verts, &mesh.tris, testing.allocator, .{ -8.5, 0, 0 }, .{ 6.5, 15 });
    try geometry.appendPlane(&mesh.verts, &mesh.tris, testing.allocator, .{ 8.5, 0, 0 }, .{ 6.5, 15 });

    const navmesh = try bake(&mesh, .{});
    defer navmesh.destroy();

    var path: [straight_max][3]f32 = undefined;
    const result = navmesh.findPath(.{ -6, 0, 0 }, .{ 6, 0, 0 }, &path).?;
    try testing.expect(result.len >= 2);
    try testing.expect(result.partial);
    for (path[0..result.len]) |p| try testing.expect(p[0] < 2);
}

test "path to a point off the mesh is null" {
    var mesh = Mesh{};
    defer mesh.deinit();
    try mesh.plane(.{ 15, 15 });

    const navmesh = try bake(&mesh, .{});
    defer navmesh.destroy();

    var path: [straight_max][3]f32 = undefined;
    try testing.expect(navmesh.findPath(.{ 0, 0, 0 }, .{ 10000, 0, 10000 }, &path) == null);
}

test "random point lands on the mesh" {
    var mesh = Mesh{};
    defer mesh.deinit();
    try mesh.plane(.{ 15, 15 });

    const navmesh = try bake(&mesh, .{});
    defer navmesh.destroy();

    var source = random_source.Source{ .state = 0, .inner = undefined };
    source.init(42);
    const point = navmesh.randomPoint(source.inner).?;
    // Bake verts quantize one cell_height above the floor.
    try testing.expect(point[1] <= 0.15);
    try testing.expect(@abs(point[0]) <= 15);
    try testing.expect(@abs(point[2]) <= 15);
}

test "debug surface triangulates the walkable polys" {
    var mesh = Mesh{};
    defer mesh.deinit();
    try mesh.plane(.{ 15, 15 });
    try mesh.box(.{ 0, 1.5, 0 }, .{ 0.5, 1.5, 5 });

    const navmesh = try bake(&mesh, .{});
    defer navmesh.destroy();

    const surface = try navmesh.debugSurface(testing.allocator);
    defer surface.deinit(testing.allocator);

    try testing.expect(surface.tris.len % 3 == 0);
    try testing.expect(surface.tris.len >= 2 * 3); // floor and wall top at least
    const vert_count = surface.verts.len / 3;
    for (surface.tris) |i| try testing.expect(i < vert_count);
    // Every walkable vert sits at floor level or on the wall top; the
    // eroded mesh keeps a margin off the wall sides.
    var i: usize = 0;
    while (i < surface.verts.len) : (i += 3) {
        const y = surface.verts[i + 1];
        try testing.expect(y >= 0.0 and y <= 3.2);
        if (y < 1.0) {
            const in_wall = @abs(surface.verts[i]) < 0.85 and @abs(surface.verts[i + 2]) < 4.85;
            try testing.expect(!in_wall);
        }
    }
}
