const std = @import("std");
const rl = @import("raylib_h");

// Static geometry batching (Phase 1 policy in docs/architecture.md):
// level meshes merged per material at import, so a level is a handful of
// draw calls regardless of tile count. Import-time transform, zero
// runtime cost beyond one mesh upload per batch.
//
// level meshes must use the tile vertex layout subset: positions,
// texcoords, normals. Meshes sharing a material are concatenated; a
// group whose vertex total exceeds the u16 index space is split into
// several batches (one extra draw call each, still handfuls).
//
// raylib 6.2 meshes are triangleCount*3-sized if indexed (indices != null).

pub const max_vertices: usize = std.math.maxInt(u16);

pub const Source = struct {
    mesh: rl.Mesh,
    material: c_int,
    // Translation baked into vertex positions while merging; zero keeps
    // the mesh untouched.
    offset: [3]f32 = .{ 0, 0, 0 },
};

pub const Batch = struct {
    material: c_int,
    mesh: rl.Mesh,
    sources: usize,
    triangles: usize,
};

pub const Error = error{
    OutOfMemory,
    MeshWithoutRequiredBuffers,
    IndexOverflow,
};

// Frees the CPU-side merge buffers. Tolerates a second call (pointers
// nulled), so callers can free mid-flow while an errdefer stays armed.
pub fn freeBatchMesh(allocator: std.mem.Allocator, b: *Batch) void {
    if (b.mesh.vertices == null) return;
    const v: usize = @intCast(b.mesh.vertexCount);
    allocator.free(b.mesh.vertices[0 .. v * 3]);
    allocator.free(b.mesh.texcoords[0 .. v * 2]);
    allocator.free(b.mesh.normals[0 .. v * 3]);
    b.mesh.vertices = null;
    b.mesh.texcoords = null;
    b.mesh.normals = null;
    const ntri: usize = @intCast(b.mesh.triangleCount);
    if (b.mesh.indices != null) {
        allocator.free(b.mesh.indices[0 .. ntri * 3]);
        b.mesh.indices = null;
    }
}

pub fn freeBatches(allocator: std.mem.Allocator, batches: []Batch) void {
    for (batches) |*b| freeBatchMesh(allocator, b);
    allocator.free(batches);
}

pub fn countSources(batches: []const Batch) usize {
    var n: usize = 0;
    for (batches) |b| n += b.sources;
    return n;
}

pub fn countTriangles(batches: []const Batch) usize {
    var n: usize = 0;
    for (batches) |b| n += b.triangles;
    return n;
}

fn indicesCount(mesh: rl.Mesh) usize {
    return if (mesh.indices == null) 0 else @as(usize, @intCast(mesh.triangleCount)) * 3;
}

const Buffers = struct {
    vertices: std.ArrayList(f32) = .empty,
    texcoords: std.ArrayList(f32) = .empty,
    normals: std.ArrayList(f32) = .empty,
    indices: std.ArrayList(u16) = .empty,
    material: c_int = 0,

    fn deinit(self: *Buffers, allocator: std.mem.Allocator) void {
        self.vertices.deinit(allocator);
        self.texcoords.deinit(allocator);
        self.normals.deinit(allocator);
        self.indices.deinit(allocator);
    }

    fn flush(self: *Buffers, allocator: std.mem.Allocator, out: *std.ArrayList(Batch), sources: usize) !void {
        if (self.vertices.items.len == 0) return;
        const v: usize = self.vertices.items.len / 3;
        var mesh: rl.Mesh = .{
            .vertexCount = @intCast(v),
            .triangleCount = @intCast(self.indices.items.len / 3),
        };
        mesh.vertices = try exact(allocator, self.vertices.items);
        errdefer allocator.free(mesh.vertices[0 .. v * 3]);
        mesh.texcoords = try exact(allocator, self.texcoords.items);
        errdefer allocator.free(mesh.texcoords[0 .. v * 2]);
        mesh.normals = try exact(allocator, self.normals.items);
        errdefer allocator.free(mesh.normals[0 .. v * 3]);
        if (self.indices.items.len > 0) {
            mesh.indices = try exactU16(allocator, self.indices.items);
            errdefer allocator.free(mesh.indices[0..self.indices.items.len]);
        }
        const triangles: usize = @intCast(mesh.triangleCount);
        try out.append(allocator, .{
            .material = self.material,
            .mesh = mesh,
            .sources = sources,
            .triangles = triangles,
        });
        // Copy into exact-size buffers above; drop the accumulation.
        self.vertices.clearRetainingCapacity();
        self.texcoords.clearRetainingCapacity();
        self.normals.clearRetainingCapacity();
        self.indices.clearRetainingCapacity();
    }
};

fn exact(allocator: std.mem.Allocator, src: []const f32) ![*]f32 {
    const out = try allocator.alloc(f32, src.len);
    @memcpy(out, src);
    return out.ptr;
}

fn exactU16(allocator: std.mem.Allocator, src: []const u16) ![*]u16 {
    const out = try allocator.alloc(u16, src.len);
    @memcpy(out, src);
    return out.ptr;
}

fn sortedByMaterial(
    allocator: std.mem.Allocator,
    sources: []const Source,
) ![]Source {
    const copy = try allocator.alloc(Source, sources.len);
    for (copy, sources) |*d, s| d.* = s;
    // Stable so batch boundaries stay deterministic for equal materials.
    std.sort.insertion(Source, copy, {}, struct {
        fn lt(_: void, a: Source, b: Source) bool {
            return a.material < b.material;
        }
    }.lt);
    return copy;
}

// Concatenate meshes grouped by material; index remap per chunk =
// chunk vertex base + original index. Sources are consumed in
// material-ascending order; within a material, input order.
pub fn batch(
    allocator: std.mem.Allocator,
    sources: []const Source,
) ![]Batch {
    const sorted = try sortedByMaterial(allocator, sources);
    defer allocator.free(sorted);

    var out: std.ArrayList(Batch) = .empty;
    errdefer {
        for (out.items) |*b| freeBatchMesh(allocator, b);
        out.deinit(allocator);
    }

    var cur: Buffers = .{};
    var cur_sources: usize = 0;
    var i: usize = 0;
    while (i < sorted.len) {
        const mat = sorted[i].material;
        var vbase: usize = 0;
        // One or more chunks for this material group.
        while (i < sorted.len and sorted[i].material == mat) {
            const m = sorted[i];
            if (m.mesh.vertices == null or m.mesh.texcoords == null or m.mesh.normals == null) {
                cur.deinit(allocator);
                return Error.MeshWithoutRequiredBuffers;
            }
            const v: usize = @intCast(m.mesh.vertexCount);
            if (v > max_vertices) {
                cur.deinit(allocator);
                return Error.IndexOverflow;
            }
            if (vbase + v > max_vertices) {
                try cur.flush(allocator, &out, cur_sources);
                vbase = 0;
            }
            try cur.vertices.ensureUnusedCapacity(allocator, v * 3);
            const src = m.mesh.vertices[0 .. v * 3];
            for (src, 0..) |c, k| {
                cur.vertices.appendAssumeCapacity(switch (k % 3) {
                    0 => c + m.offset[0],
                    1 => c + m.offset[1],
                    else => c + m.offset[2],
                });
            }
            try cur.texcoords.appendSlice(allocator, m.mesh.texcoords[0 .. v * 2]);
            try cur.normals.appendSlice(allocator, m.mesh.normals[0 .. v * 3]);
            const ic = indicesCount(m.mesh);
            if (ic > 0) {
                try cur.indices.ensureUnusedCapacity(allocator, ic);
                for (m.mesh.indices[0..ic]) |idx| {
                    if (@as(usize, idx) >= v) {
                        cur.deinit(allocator);
                        return Error.IndexOverflow;
                    }
                    cur.indices.appendAssumeCapacity(@intCast(vbase + @as(usize, idx)));
                }
            } else {
                // Non-indexed triangles expand to 0..v-1.
                try cur.indices.ensureUnusedCapacity(allocator, v);
                for (0..v) |k| {
                    cur.indices.appendAssumeCapacity(@intCast(vbase + k));
                }
            }
            cur.material = mat;
            cur_sources += 1;
            vbase += v;
            i += 1;
        }
        try cur.flush(allocator, &out, cur_sources);
        cur_sources = 0;
    }
    defer cur.deinit(allocator);
    return try out.toOwnedSlice(allocator);
}

// One quad (2 tris, 4 verts), offset in x. Buffers are allocated per call:
// comptime const arrays inside a fn dedup into one global across calls and
// every source would alias the last call's data.
const Quad = struct {
    mesh: rl.Mesh,
    verts: []f32,
    uvs: []f32,
    norms: []f32,
    idx: []u16,
};

fn quadAlloc(a: std.mem.Allocator, ax: f32) !Quad {
    var q = Quad{
        .mesh = .{ .vertexCount = 4, .triangleCount = 2 },
        .verts = try a.alloc(f32, 12),
        .uvs = try a.alloc(f32, 8),
        .norms = try a.alloc(f32, 12),
        .idx = try a.alloc(u16, 6),
    };
    q.verts[0..12].* = .{ ax, 0, 0, ax + 1, 0, 0, ax + 1, 1, 0, ax, 1, 0 };
    q.uvs[0..8].* = .{ 0, 1, 1, 1, 1, 0, 0, 0 };
    q.norms[0..12].* = .{ 0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1 };
    q.idx[0..6].* = .{ 0, 1, 2, 0, 2, 3 };
    q.mesh.vertices = q.verts.ptr;
    q.mesh.texcoords = q.uvs.ptr;
    q.mesh.normals = q.norms.ptr;
    q.mesh.indices = q.idx.ptr;
    return q;
}

fn quadFree(a: std.mem.Allocator, q: Quad) void {
    a.free(q.verts);
    a.free(q.uvs);
    a.free(q.norms);
    a.free(q.idx);
}

test "groups meshes by material and merges each group" {
    const a = std.testing.allocator;
    const q10 = try quadAlloc(a, 10);
    const q0 = try quadAlloc(a, 0);
    const q12 = try quadAlloc(a, 12);
    defer {
        quadFree(a, q10);
        quadFree(a, q0);
        quadFree(a, q12);
    }
    const sources = [_]Source{
        .{ .mesh = q10.mesh, .material = 1 },
        .{ .mesh = q0.mesh, .material = 0 },
        .{ .mesh = q12.mesh, .material = 1 },
    };
    const batches = try batch(a, &sources);
    defer freeBatches(a, batches);

    try std.testing.expectEqual(@as(usize, 2), batches.len);
    try std.testing.expectEqual(@as(c_int, 0), batches[0].material);
    try std.testing.expectEqual(@as(c_int, 1), batches[1].material);

    // Material 0: single quad, untouched.
    try std.testing.expectEqual(@as(i32, 4), batches[0].mesh.vertexCount);
    try std.testing.expectEqual(@as(usize, 1), batches[0].sources);
    try std.testing.expectEqual(@as(f32, 0), batches[0].mesh.vertices[0]);

    // Material 1: two quads concatenated, indices remapped by base 4.
    try std.testing.expectEqual(@as(i32, 8), batches[1].mesh.vertexCount);
    try std.testing.expectEqual(@as(usize, 2), batches[1].sources);
    const idx = batches[1].mesh.indices.?;
    try std.testing.expectEqual(@as(u16, 2), idx[2]);
    try std.testing.expectEqual(@as(u16, 4), idx[6]);
    try std.testing.expectEqual(@as(f32, 10), batches[1].mesh.vertices[0]);
    try std.testing.expectEqual(@as(f32, 12), batches[1].mesh.vertices[12]);
    try std.testing.expectEqual(@as(usize, 6), countTriangles(batches));
}

test "bakes per-source offsets into vertex positions" {
    const a = std.testing.allocator;
    const q1 = try quadAlloc(a, 0);
    const q2 = try quadAlloc(a, 0);
    defer {
        quadFree(a, q1);
        quadFree(a, q2);
    }
    const sources = [_]Source{
        .{ .mesh = q1.mesh, .material = 0, .offset = .{ 5, 2, -1 } },
        .{ .mesh = q2.mesh, .material = 0, .offset = .{ 0, 4, 0 } },
    };
    const batches = try batch(a, &sources);
    defer freeBatches(a, batches);

    try std.testing.expectEqual(@as(usize, 1), batches.len);
    const pos = batches[0].mesh.vertices.?;
    try std.testing.expectEqual(@as(f32, 5), pos[0]);
    try std.testing.expectEqual(@as(f32, 2), pos[1]);
    try std.testing.expectEqual(@as(f32, -1), pos[2]);
    try std.testing.expectEqual(@as(f32, 6), pos[3]);
    try std.testing.expectEqual(@as(f32, 0), pos[12]); // second quad x
    try std.testing.expectEqual(@as(f32, 4), pos[13]); // offset in y
    // Normals/uvs pass through untouched.
    try std.testing.expectEqual(@as(f32, 0), batches[0].mesh.normals[0]);
    try std.testing.expectEqual(@as(f32, 1), batches[0].mesh.texcoords[1]);
}

// Large mesh with filler buffers; triangles reference vertices round-robin
// so the index validator has real values.
const BigSpec = struct {
    vcount: usize,
    mesh: rl.Mesh,
    verts: []f32,
    uvs: []f32,
    norms: []f32,
    idx: []u16,
};

fn bigMesh(a: std.mem.Allocator, vcount: usize, x0: f32, indexed: bool) !BigSpec {
    var s = BigSpec{
        .vcount = vcount,
        .mesh = .{
            .vertexCount = @intCast(vcount),
            .triangleCount = @intCast(vcount),
        },
        .verts = try a.alloc(f32, vcount * 3),
        .uvs = try a.alloc(f32, vcount * 2),
        .norms = try a.alloc(f32, vcount * 3),
        .idx = try a.alloc(u16, vcount * 3),
    };
    for (0..vcount) |v| {
        s.verts[v * 3] = x0 + @as(f32, @floatFromInt(v));
        s.verts[v * 3 + 1] = 0;
        s.verts[v * 3 + 2] = 0;
        s.uvs[v * 2] = 0;
        s.uvs[v * 2 + 1] = 0;
        s.norms[v * 3] = 0;
        s.norms[v * 3 + 1] = 1;
        s.norms[v * 3 + 2] = 0;
    }
    s.mesh.vertices = s.verts.ptr;
    s.mesh.texcoords = s.uvs.ptr;
    s.mesh.normals = s.norms.ptr;
    if (indexed) {
        for (0..vcount) |v| {
            s.idx[v * 3] = @intCast(v);
            s.idx[v * 3 + 1] = @intCast(v);
            s.idx[v * 3 + 2] = @intCast(v);
        }
        s.mesh.indices = s.idx.ptr;
    } else {
        s.mesh.indices = null;
    }
    return s;
}

test "splits a material whose vertex total exceeds the u16 index space" {
    const a = std.testing.allocator;
    // 39999 + 25536 = 65535 exactly -> chunk 1; 999 -> chunk 2.
    const m1 = try bigMesh(a, 39999, 0, true);
    const m2 = try bigMesh(a, 25536, 100, true);
    const m3 = try bigMesh(a, 999, 200, true);
    defer {
        a.free(m1.verts);
        a.free(m1.uvs);
        a.free(m1.norms);
        a.free(m1.idx);
        a.free(m2.verts);
        a.free(m2.uvs);
        a.free(m2.norms);
        a.free(m2.idx);
        a.free(m3.verts);
        a.free(m3.uvs);
        a.free(m3.norms);
        a.free(m3.idx);
    }
    const sources = [_]Source{
        .{ .mesh = m1.mesh, .material = 0 },
        .{ .mesh = m2.mesh, .material = 0 },
        .{ .mesh = m3.mesh, .material = 0 },
    };
    const batches = try batch(a, &sources);
    defer freeBatches(a, batches);

    try std.testing.expectEqual(@as(usize, 2), batches.len);
    try std.testing.expectEqual(@as(i32, 65535), batches[0].mesh.vertexCount);
    try std.testing.expectEqual(@as(i32, 999), batches[1].mesh.vertexCount);

    // m2's first index sits at chunk base 39999.
    const idx0 = batches[0].mesh.indices.?;
    try std.testing.expectEqual(@as(u16, 39999), idx0[39999 * 3]);
    // m3 was rebased in its own chunk.
    const idx1 = batches[1].mesh.indices.?;
    try std.testing.expectEqual(@as(u16, 0), idx1[0]);
    try std.testing.expectEqual(@as(usize, 39999 + 25536 + 999), batches[0].triangles + batches[1].triangles);
}

test "rejects single meshes larger than the u16 index space" {
    const a = std.testing.allocator;
    const m = try bigMesh(a, max_vertices + 3, 0, false);
    defer {
        a.free(m.verts);
        a.free(m.uvs);
        a.free(m.norms);
        a.free(m.idx);
    }
    const sources = [_]Source{.{ .mesh = m.mesh, .material = 0 }};
    try std.testing.expectError(Error.IndexOverflow, batch(a, &sources));
}

test "rejects meshes without required buffers" {
    const bad: rl.Mesh = .{ .vertexCount = 1, .triangleCount = 1 };
    const sources = [_]Source{.{ .mesh = bad, .material = 0 }};
    try std.testing.expectError(Error.MeshWithoutRequiredBuffers, batch(std.testing.allocator, &sources));
}
