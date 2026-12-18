const std = @import("std");

// Minimal entity store: opaque ids, origin tags, transforms.
// Pure module (no raylib, no janet) so engine pieces and the scripting
// layer can share it on every target, including wasm.
//
// Teardown contract (protocol.md): every entity carries an origin;
// level changes remove by origin in one call. Rendering-side disposal
// of GPU resources stays the responsibility of callers.
//
// Allocation: only on spawn/destroy/intern (load time), never in
// update loops. Destroy is a swap-remove.

pub const Entity = enum(u32) {
    invalid = std.math.maxInt(u32),
    _,

    pub fn id(self: Entity) u32 {
        return @backingInt(self);
    }
};

pub const Origin = enum(u32) {
    invalid = std.math.maxInt(u32),
    _,
};

pub const Vec3 = [3]f32;
pub const Quat = [4]f32;

pub const Transform = struct {
    pos: Vec3 = .{ 0, 0, 0 },
    rot: Quat = .{ 0, 0, 0, 1 },
    scale: Vec3 = .{ 1, 1, 1 },
    render_pos: ?Vec3 = null,
    position_source: ?Entity = null,
};

pub const Entry = struct {
    id: Entity,
    origin: Origin,
    transform: Transform,
};

pub const Store = struct {
    allocator: std.mem.Allocator,

    // ids -> dense index; dense list for iteration and swap-removal.
    index: std.AutoHashMapUnmanaged(u32, u32) = .empty,
    entries: std.ArrayListUnmanaged(Entry) = .empty,

    // Interned origin names.
    origin_names: std.StringHashMapUnmanaged(Origin) = .empty,
    next_origin: u32 = 0,
    next_id: u32 = 1,

    pub fn init(allocator: std.mem.Allocator) Store {
        return .{ .allocator = allocator };
    }

    pub fn deinit(self: *Store) void {
        self.index.deinit(self.allocator);
        self.entries.deinit(self.allocator);
        var it = self.origin_names.iterator();
        while (it.next()) |kv| self.allocator.free(kv.key_ptr.*);
        self.origin_names.deinit(self.allocator);
        self.* = undefined;
    }

    // Interned origin; identical names share one id.
    pub fn intern(self: *Store, name: []const u8) std.mem.Allocator.Error!Origin {
        if (self.origin_names.get(name)) |o| return o;
        const owned = try self.allocator.dupe(u8, name);
        errdefer self.allocator.free(owned);
        const o: Origin = @fromBackingInt(@intCast(self.next_origin));
        try self.origin_names.put(self.allocator, owned, o);
        self.next_origin += 1;
        return o;
    }

    pub fn spawn(self: *Store, origin: Origin) std.mem.Allocator.Error!Entity {
        try self.index.ensureUnusedCapacity(self.allocator, 1);
        try self.entries.ensureUnusedCapacity(self.allocator, 1);
        const e: Entity = @fromBackingInt(@intCast(self.next_id));
        self.index.putAssumeCapacityNoClobber(e.id(), @intCast(self.entries.items.len));
        self.entries.appendAssumeCapacity(.{ .id = e, .origin = origin, .transform = .{} });
        self.next_id += 1;
        return e;
    }

    pub fn spawnNamed(self: *Store, origin_name: []const u8) std.mem.Allocator.Error!Entity {
        return self.spawn(try self.intern(origin_name));
    }

    pub fn alive(self: *const Store, e: Entity) bool {
        return self.index.contains(e.id());
    }

    pub fn destroy(self: *Store, e: Entity) bool {
        const i = self.index.get(e.id()) orelse return false;
        const last = self.entries.items.len - 1;
        const moved = self.entries.items[last];
        self.entries.items[i] = moved;
        self.index.getPtr(moved.id.id()).?.* = i;
        _ = self.index.remove(e.id());
        self.entries.items.len = last;
        return true;
    }

    // Bulk teardown for an origin (level unload). Returns count removed.
    pub fn removeByOrigin(self: *Store, origin: Origin) usize {
        var removed: usize = 0;
        var i: usize = 0;
        while (i < self.entries.items.len) {
            if (self.entries.items[i].origin == origin) {
                _ = self.destroy(self.entries.items[i].id);
                removed += 1;
            } else {
                i += 1;
            }
        }
        return removed;
    }

    pub fn removeByName(self: *Store, origin_name: []const u8) usize {
        const o = self.origin_names.get(origin_name) orelse return 0;
        return self.removeByOrigin(o);
    }

    pub fn count(self: *const Store) usize {
        return self.entries.items.len;
    }

    pub fn originOf(self: *const Store, e: Entity) ?Origin {
        const i = self.index.get(e.id()) orelse return null;
        return self.entries.items[i].origin;
    }

    // Mutable transform; null if id is not alive.
    pub fn transform(self: *Store, e: Entity) ?*Transform {
        const i = self.index.get(e.id()) orelse return null;
        return &self.entries.items[i].transform;
    }

    pub fn renderTransform(self: *Store, t: Transform) Transform {
        var result = t;
        result.pos = t.render_pos orelse t.pos;
        var link = t.position_source;
        while (link) |id| {
            const source = self.transform(id) orelse break;
            const pos = source.render_pos orelse source.pos;
            for (&result.pos, pos) |*axis, offset| axis.* += offset;
            link = source.position_source;
        }
        return result;
    }

    pub const Ref = struct { id: Entity, transform: *Transform, origin: Origin };

    pub fn get(self: *Store, e: Entity) ?Ref {
        const i = self.index.get(e.id()) orelse return null;
        const entry = &self.entries.items[i];
        return .{ .id = entry.id, .transform = &entry.transform, .origin = entry.origin };
    }

    // Iterate all entities of one origin (read-only). Cursor starts at 0.
    pub const OriginCursor = struct {
        store: *const Store,
        origin: Origin,
        i: usize = 0,

        pub fn next(self: *OriginCursor) ?Entity {
            while (self.i < self.store.entries.items.len) {
                const e = self.store.entries.items[self.i];
                self.i += 1;
                if (e.origin == self.origin) return e.id;
            }
            return null;
        }
    };

    pub fn cursorByOrigin(self: *const Store, origin: Origin) OriginCursor {
        return .{ .store = self, .origin = origin };
    }

    pub fn originNameOf(self: *const Store, e: Entity) ?[]const u8 {
        const o = self.originOf(e) orelse return null;
        var it = self.origin_names.iterator();
        while (it.next()) |kv| {
            if (kv.value_ptr.* == o) return kv.key_ptr.*;
        }
        return null;
    }
};

// Compose a homogeneous transform as a row-major 4x4 (matches raylib
// Matrix memory layout, m0..m15) so callers can pass it straight to
// raylib when a render adapter lands. M = T * R * S.
pub fn toMat(t: Transform) [16]f32 {
    const x = t.rot[0];
    const y = t.rot[1];
    const z = t.rot[2];
    const w = t.rot[3];
    const x2 = x + x;
    const y2 = y + y;
    const z2 = z + z;
    const xx = x * x2;
    const xy = x * y2;
    const xz = x * z2;
    const yy = y * y2;
    const yz = y * z2;
    const zz = z * z2;
    const wx = w * x2;
    const wy = w * y2;
    const wz = w * z2;

    const sx = t.scale[0];
    const sy = t.scale[1];
    const sz = t.scale[2];

    // Rotation columns scaled, translation in the last column.
    // Column-major: what rlMultMatrixf consumes. A row-major slip here
    // feeds the TRANSPOSED rotation (tilt inverted) — invisible for
    // symmetric tumbling shapes, fatal for ramps/walls.
    var m: [16]f32 = .{
        (1 - (yy + zz)) * sx, (xy + wz) * sx,       (xz - wy) * sx,       0,
        (xy - wz) * sy,       (1 - (xx + zz)) * sy, (yz + wx) * sy,       0,
        (xz + wy) * sz,       (yz - wx) * sz,       (1 - (xx + yy)) * sz, 0,
        t.pos[0],             t.pos[1],             t.pos[2],             1,
    };
    _ = &m;
    return m;
}

fn expectEql(expected: f32, actual: f32) !void {
    try std.testing.expectApproxEqAbs(@as(f32, 0.0001), expected, actual);
}

test "intern dedupes names" {
    var s = Store.init(std.testing.allocator);
    defer s.deinit();
    const a = try s.intern("level-1");
    const b = try s.intern("level-1");
    const c = try s.intern("player");
    try std.testing.expectEqual(a, b);
    try std.testing.expect(a != c);
}

test "spawn, read, destroy by id" {
    var s = Store.init(std.testing.allocator);
    defer s.deinit();
    const e = try s.spawnNamed("level-1");
    try std.testing.expect(s.alive(e));
    s.transform(e).?.pos = .{ 1, 2, 3 };
    const t = s.transform(e).?;
    try std.testing.expectEqual(@as(f32, 2), t.pos[1]);
    try std.testing.expectEqualStrings("level-1", s.originNameOf(e) orelse "");
    try std.testing.expect(s.destroy(e));
    try std.testing.expect(!s.destroy(e));
    try std.testing.expectEqual(@as(?*Transform, null), s.transform(e));
    _ = &expectEql;
}

test "removeByOrigin keeps other origins" {
    var s = Store.init(std.testing.allocator);
    defer s.deinit();
    const e1 = try s.spawnNamed("level-1");
    const e2 = try s.spawnNamed("level-1");
    const p = try s.spawnNamed("player");
    const removed = s.removeByName("level-1");
    try std.testing.expectEqual(@as(usize, 2), removed);
    try std.testing.expect(!s.alive(e1));
    try std.testing.expect(!s.alive(e2));
    try std.testing.expect(s.alive(p));
    try std.testing.expectEqual(@as(usize, 1), s.count());
}

test "cursor iterates only the origin" {
    var s = Store.init(std.testing.allocator);
    defer s.deinit();
    const o = try s.intern("level-2");
    _ = try s.spawn(o);
    _ = try s.spawnNamed("player");
    _ = try s.spawn(o);
    var cur = s.cursorByOrigin(o);
    var seen: usize = 0;
    while (cur.next()) |_| seen += 1;
    try std.testing.expectEqual(@as(usize, 2), seen);
}

test "toMat translation and scale" {
    var s = Store.init(std.testing.allocator);
    defer s.deinit();
    const e = try s.spawnNamed("level-1");
    const t = s.transform(e).?;
    t.scale = .{ 2, 2, 2 };
    t.pos = .{ 1, 2, 3 };
    const m = toMat(t.*);
    try std.testing.expectApproxEqAbs(@as(f32, 2), m[0], 0.0001);
    try std.testing.expectApproxEqAbs(@as(f32, 2), m[5], 0.0001);
    try std.testing.expectApproxEqAbs(@as(f32, 2), m[10], 0.0001);
    try std.testing.expectEqual(@as(f32, 1), m[12 + 0]);
    try std.testing.expectEqual(@as(f32, 2), m[12 + 1]);
    try std.testing.expectEqual(@as(f32, 3), m[12 + 2]);
}

test "toMat rotation 90 degrees around Z" {
    var s = Store.init(std.testing.allocator);
    defer s.deinit();
    const e = try s.spawnNamed("level-1");
    const t = s.transform(e).?;
    const h: f32 = std.math.sqrt(0.5);
    t.rot = .{ 0, 0, h, h }; // 90deg around Z
    const m = toMat(t.*);
    // Column-major: the x basis column is m[0..2]; +90deg around Z maps
    // X to +Y. A transposed row-major slip maps it to -Y instead — the
    // ramp-vs-collision mismatch class this guards against.
    try std.testing.expectApproxEqAbs(@as(f32, 0), m[0], 0.0001);
    try std.testing.expectApproxEqAbs(@as(f32, 1), m[1], 0.0001);
    const y_basis = [2]f32{ m[4], m[5] }; // Y axis after the rotation
    try std.testing.expectApproxEqAbs(@as(f32, -1), y_basis[0], 0.0001);
    try std.testing.expectApproxEqAbs(@as(f32, 0), y_basis[1], 0.0001);
}

test "store survives many spawn/destroy cycles without growth leaks" {
    var s = Store.init(std.testing.allocator);
    defer s.deinit();
    const o = try s.intern("level-1");
    var e: [8]Entity = undefined;
    for (&e) |*slot| {
        slot.* = try s.spawn(o);
    }
    try std.testing.expectEqual(@as(usize, 8), s.count());
    for (e[2..]) |ent| _ = s.destroy(ent);
    for (e[2..]) |ent| try std.testing.expect(!s.alive(ent));
    for (e[0..2]) |ent| try std.testing.expect(s.alive(ent));
}
