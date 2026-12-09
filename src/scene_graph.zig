const std = @import("std");

// Scene dependency-graph validation for fbl.scene/register! batches
// (docs/protocol.md scene/). A batch is validated together with the
// already-registered scenes, so batch entries may depend on each other
// and on registered ones; missing and cyclic deps are rejected. Pure
// module: the Janet marshaling lives in scene_api.zig.

pub const Error = error{ DuplicateScene, MissingDependency, CyclicDependency, OutOfMemory };

pub const Entry = struct {
    name: []const u8,
    deps: []const []const u8 = &.{},
};

pub fn validate(allocator: std.mem.Allocator, entries: []const Entry) Error!void {
    var indices: std.StringHashMapUnmanaged(usize) = .empty;
    defer indices.deinit(allocator);
    for (entries, 0..) |entry, i| {
        const slot = try indices.getOrPut(allocator, entry.name);
        if (slot.found_existing) return error.DuplicateScene;
        slot.value_ptr.* = i;
    }

    const marks = try allocator.alloc(Mark, entries.len);
    defer allocator.free(marks);
    @memset(marks, .unvisited);

    for (0..entries.len) |i| try visit(entries, &indices, marks, i);
}

const Mark = enum { unvisited, visiting, done };

fn visit(
    entries: []const Entry,
    indices: *const std.StringHashMapUnmanaged(usize),
    marks: []Mark,
    i: usize,
) Error!void {
    switch (marks[i]) {
        .done => return,
        .visiting => return Error.CyclicDependency,
        .unvisited => {},
    }
    marks[i] = .visiting;
    for (entries[i].deps) |dep| {
        const j = indices.get(dep) orelse return error.MissingDependency;
        try visit(entries, indices, marks, j);
    }
    marks[i] = .done;
}

test "validate accepts independent and chained entries" {
    const entries = [_]Entry{
        .{ .name = "game" },
        .{ .name = "hud", .deps = &.{"game"} },
        .{ .name = "menu", .deps = &.{ "game", "hud" } },
    };
    try validate(std.testing.allocator, &entries);
}

test "validate rejects missing deps" {
    const entries = [_]Entry{
        .{ .name = "game" },
        .{ .name = "hud", .deps = &.{ "game", "nope" } },
    };
    try std.testing.expectError(error.MissingDependency, validate(std.testing.allocator, &entries));
}

test "validate rejects cycles" {
    const entries = [_]Entry{
        .{ .name = "x", .deps = &.{"y"} },
        .{ .name = "y", .deps = &.{"z"} },
        .{ .name = "z", .deps = &.{"x"} },
    };
    try std.testing.expectError(error.CyclicDependency, validate(std.testing.allocator, &entries));
}
