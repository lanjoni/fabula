const std = @import("std");

// The fbl.draw queue (docs/protocol.md draw/): immediate-mode
// primitives queued from Janet during update callbacks, flushed by the
// host harness at present. Cleared automatically after each flush, so
// scripts call the fbul draw cfuns from :update/:create freely.
//
// Color is stored as RGBA u8; script colors are [r g b] or [r g b a]
// 0-255 tuples. Geometry params pack per kind into `params`.

pub const Kind = enum {
    cube,
    cube_wires,
    sphere,
    sphere_wires,
    capsule,
    cylinder,
    plane,
    grid,
    text,
    line,
};

pub const Item = struct {
    kind: Kind,
    pos: [3]f32 = .{ 0, 0, 0 },
    // cube/cube-wires: half-extents [hx hy hz]; sphere/sphere-wires:
    // params[0] = radius; capsule/cylinder: params[0] = half-height,
    // params[1] = radius; plane: params[0] = hx, params[1] = hz;
    // grid: params[0] = rows, params[1] = spacing; text: params[0] = x,
    // params[1] = y, params[2] = size; line: 3D end point.
    params: [3]f32 = .{ 0, 0, 0 },
    color: [4]u8 = .{ 255, 255, 255, 255 },
    // Optional rotation for cube/cube-wires (quaternion [x y z w]);
    // identity draws axis-aligned.
    rot: [4]f32 = .{ 0, 0, 0, 1 },
    // Text bytes with a trailing NUL for raylib's DrawText. .text
    // items own their bytes (allocated with the queue's allocator and
    // freed by clear()); producers pass copies, never GC-managed Janet
    // bytes.
    text: [:0]const u8 = "",
};

pub const Queue = struct {
    allocator: std.mem.Allocator,
    items: std.ArrayListUnmanaged(Item) = .empty,

    pub fn init(allocator: std.mem.Allocator) Queue {
        return .{ .allocator = allocator };
    }

    pub fn deinit(self: *Queue) void {
        for (self.items.items) |item| {
            if (item.kind == .text) self.allocator.free(item.text);
        }
        self.items.deinit(self.allocator);
        self.* = undefined;
    }

    pub fn push(self: *Queue, item: Item) std.mem.Allocator.Error!void {
        try self.items.append(self.allocator, item);
    }

    // Host harness flush: read items then drop everything (frees owned
    // text copies too).
    pub fn clear(self: *Queue) void {
        for (self.items.items) |item| {
            if (item.kind == .text and item.text.len > 0) self.allocator.free(item.text);
        }
        self.items.clearRetainingCapacity();
    }

    pub fn len(self: *const Queue) usize {
        return self.items.items.len;
    }
};

test "push and clear items; text copies are owned" {
    var q = Queue.init(std.testing.allocator);
    defer q.deinit();

    try q.push(.{ .kind = .cube, .pos = .{ 1, 2, 3 } });
    try q.push(.{ .kind = .text, .params = .{ 10, 20, 16 }, .text = try std.testing.allocator.dupeZ(u8, "hello") });

    try std.testing.expectEqual(@as(usize, 2), q.len());
    try std.testing.expectEqual(Kind.cube, q.items.items[0].kind);
    try std.testing.expectEqualStrings("hello", q.items.items[1].text);
    try std.testing.expectEqual(@as(u8, 0), q.items.items[1].text[q.items.items[1].text.len]);

    q.clear();
    try std.testing.expectEqual(@as(usize, 0), q.len());
}
