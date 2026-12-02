const std = @import("std");
const rl = @import("raylib_h");

// Static geometry batching (Phase 1 policy in docs/architecture.md):
// level meshes merged per material at import, so a level is a handful of
// draw calls regardless of tile count. Import-time transform, zero
// runtime cost beyond one mesh upload.
//
// The caller groups meshes by raylib material; merged mesh keeps the
// vertex layout subset used by level tiles: positions, texcoords,
// normals; indices remapped per source mesh.
//
// raylib 6.2 meshes are triangleCount*3-sized if indexed (indices != null).

pub const Merged = struct {
    mesh: rl.Mesh,
    // Diagnostics for the batching acceptance gate (docs/roadmap.md).
    sources: usize,
    triangles: usize,
};

pub const Error = error{ OutOfMemory, MeshWithoutRequiredBuffers };

fn allocF32(a: std.mem.Allocator, n: usize) ![*]f32 {
    return (try a.alloc(f32, n)).ptr;
}

fn allocU16(a: std.mem.Allocator, n: usize) ![*]u16 {
    return (try a.alloc(u16, n)).ptr;
}

fn indicesCount(mesh: rl.Mesh) usize {
    return if (mesh.indices == null) 0 else @as(usize, @intCast(mesh.triangleCount)) * 3;
}

// Concatenate mesh buffers; index remap = base + original index.
pub fn merge(allocator: std.mem.Allocator, meshes: []const rl.Mesh) !Merged {
    var vtotal: usize = 0;
    var itotal: usize = 0;
    var triangles: usize = 0;
    for (meshes) |m| {
        if (m.vertices == null or m.texcoords == null or m.normals == null)
            return Error.MeshWithoutRequiredBuffers;
        vtotal += @intCast(m.vertexCount);
        itotal += indicesCount(m);
        triangles += @intCast(m.triangleCount);
    }

    var out: rl.Mesh = .{
        .vertexCount = @intCast(vtotal),
        .triangleCount = @intCast(triangles),
    };
    out.vertices = try allocF32(allocator, vtotal * 3);
    out.texcoords = try allocF32(allocator, vtotal * 2);
    out.normals = try allocF32(allocator, vtotal * 3);
    if (itotal > 0) out.indices = try allocU16(allocator, itotal);
    errdefer {
        allocator.free(out.vertices.?[0 .. vtotal * 3]);
        allocator.free(out.texcoords.?[0 .. vtotal * 2]);
        allocator.free(out.normals.?[0 .. vtotal * 3]);
        if (itotal > 0) allocator.free(out.indices.?[0 .. itotal]);
    }

    var voff: usize = 0;
    var ioff: usize = 0;
    for (meshes) |m| {
        const v: usize = @intCast(m.vertexCount);
        @memcpy(out.vertices[voff * 3 .. (voff + v) * 3], m.vertices[0 .. v * 3]);
        @memcpy(out.texcoords[voff * 2 .. (voff + v) * 2], m.texcoords[0 .. v * 2]);
        @memcpy(out.normals[voff * 3 .. (voff + v) * 3], m.normals[0 .. v * 3]);
        if (m.indices != null) {
            const ic = indicesCount(m);
            for (m.indices[0..ic], 0..) |idx, i| {
                out.indices[ioff + i] = @intCast(voff + @as(usize, idx));
            }
            ioff += ic;
        }
        voff += v;
    }
    return .{ .mesh = out, .sources = meshes.len, .triangles = triangles };
}

pub fn freeMerged(allocator: std.mem.Allocator, merged: Merged) void {
    const v: usize = @intCast(merged.mesh.vertexCount);
    allocator.free(merged.mesh.vertices[0 .. v * 3]);
    allocator.free(merged.mesh.texcoords[0 .. v * 2]);
    allocator.free(merged.mesh.normals[0 .. v * 3]);
    const ntri: usize = @intCast(merged.mesh.triangleCount);
    if (merged.mesh.indices != null) allocator.free(merged.mesh.indices[0 .. ntri * 3]);
}

fn expectNear(expected: f32, actual: f32) !void {
    try std.testing.expectApproxEqAbs(@as(f32, 0.0001), expected, actual);
}

// One quad (2 tris, 4 verts), offset in X; buffers are static consts.
fn quadWith(ax: f32) rl.Mesh {
    return .{
        .vertexCount = 4,
        .triangleCount = 2,
        .vertices = @constCast(&[_]f32{ ax, 0, 0, ax + 1, 0, 0, ax + 1, 1, 0, ax, 1, 0 }),
        .texcoords = @constCast(&[_]f32{ 0, 1, 1, 1, 1, 0, 0, 0 }),
        .normals = @constCast(&[_]f32{ 0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1 }),
        .indices = @constCast(&[_]u16{ 0, 1, 2, 0, 2, 3 }),
    };
}

test "merge two quads into one indexed mesh" {
    const m1 = quadWith(0);
    const m2 = quadWith(2);

    const res = try merge(std.testing.allocator, &.{ m1, m2 });
    defer freeMerged(std.testing.allocator, res);

    try std.testing.expectEqual(@as(usize, 2), res.sources);
    try std.testing.expectEqual(@as(usize, 4), res.triangles);
    try std.testing.expectEqual(@as(i32, 8), res.mesh.vertexCount);
    const idx = res.mesh.indices.?;
    try std.testing.expectEqual(@as(u16, 2), idx[2]); // first quad: 0+2
    try std.testing.expectEqual(@as(u16, 4), idx[6]); // second quad base 4
    try std.testing.expectEqual(@as(u16, 4), idx[9]);
    try std.testing.expectEqual(@as(u16, 7), idx[11]);
    const pos = res.mesh.vertices.?;
    try std.testing.expectEqual(@as(f32, 2), pos[12]); // second quad origin
    try std.testing.expectEqual(@as(f32, 3), pos[15]); // second quad vertex 1
    try expectNear(1, pos[19]); // vertices carry over
}

test "merge rejects meshes without required buffers" {
    const bad: rl.Mesh = .{ .vertexCount = 1, .triangleCount = 1 };
    try std.testing.expectError(Error.MeshWithoutRequiredBuffers, merge(std.testing.allocator, &.{bad}));
}
