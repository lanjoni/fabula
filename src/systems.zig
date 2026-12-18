const std = @import("std");

// Engine systems startup graph (docs/architecture.md, "Engine systems and
// startup"): each system declares dependencies; resolve() validates the
// graph (duplicate names, missing and cyclic deps rejected) and returns a
// dependency-first startup order. Resolution is stable with respect to
// declaration order.

pub const Error = error{ DuplicateName, MissingDependency, CyclicDependency, OutOfMemory };

pub const Def = struct {
    name: []const u8,
    depends: []const []const u8 = &.{},
};

// Engine systems started by the host harness. Validation runs before
// anything boots; the resolved order is dependency-first (window ->
// audio/renderer/input -> game).
pub const default_defs = [_]Def{
    .{ .name = "window" },
    .{ .name = "input", .depends = &.{"window"} },
    .{ .name = "renderer", .depends = &.{"window"} },
    .{ .name = "audio", .depends = &.{"window"} },
    .{ .name = "physics" },
    .{ .name = "nav" },
    .{ .name = "netrepl" },
    .{ .name = "game", .depends = &.{ "input", "renderer", "audio", "physics", "nav" } },
};

pub fn resolve(allocator: std.mem.Allocator, defs: []const Def) Error![]const []const u8 {
    for (defs, 0..) |a, i| {
        for (defs[i + 1 ..]) |b| {
            if (std.mem.eql(u8, a.name, b.name)) return Error.DuplicateName;
        }
    }

    const marks = try allocator.alloc(Mark, defs.len);
    defer allocator.free(marks);
    @memset(marks, .unvisited);

    var result = std.ArrayListUnmanaged([]const u8).empty;
    errdefer result.deinit(allocator);
    for (defs, 0..) |_, i| try visit(allocator, defs, marks, i, &result);
    return result.toOwnedSlice(allocator);
}

const Mark = enum { unvisited, visiting, done };

fn visit(
    allocator: std.mem.Allocator,
    defs: []const Def,
    marks: []Mark,
    i: usize,
    result: *std.ArrayListUnmanaged([]const u8),
) Error!void {
    switch (marks[i]) {
        .done => return,
        .visiting => return Error.CyclicDependency,
        .unvisited => {},
    }
    marks[i] = .visiting;
    for (defs[i].depends) |dep| {
        var found: ?usize = null;
        for (defs, 0..) |d, j| {
            if (std.mem.eql(u8, d.name, dep)) {
                found = j;
                break;
            }
        }
        const j = found orelse return Error.MissingDependency;
        try visit(allocator, defs, marks, j, result);
    }
    marks[i] = .done;
    try result.append(allocator, defs[i].name);
}

test "resolve orders dependencies first, in declaration order" {
    const defs = [_]Def{
        .{ .name = "game", .depends = &.{ "input", "renderer" } },
        .{ .name = "renderer", .depends = &.{"window"} },
        .{ .name = "input", .depends = &.{"window"} },
        .{ .name = "window" },
    };
    const got = try resolve(std.testing.allocator, &defs);
    defer std.testing.allocator.free(got);
    const want = [_][]const u8{ "window", "input", "renderer", "game" };
    try std.testing.expectEqualSlices([]const u8, &want, got);
}

test "resolve rejects missing and cyclic dependencies" {
    const missing = [_]Def{
        .{ .name = "input", .depends = &.{"window"} },
        .{ .name = "game", .depends = &.{"render"} },
    };
    try std.testing.expectError(Error.MissingDependency, resolve(std.testing.allocator, &missing));

    const cyclic = [_]Def{
        .{ .name = "a", .depends = &.{"b"} },
        .{ .name = "b", .depends = &.{"a"} },
    };
    try std.testing.expectError(Error.CyclicDependency, resolve(std.testing.allocator, &cyclic));

    const self_dep = [_]Def{.{ .name = "a", .depends = &.{"a"} }};
    try std.testing.expectError(Error.CyclicDependency, resolve(std.testing.allocator, &self_dep));

    const dup = [_]Def{ .{ .name = "a" }, .{ .name = "a" } };
    try std.testing.expectError(Error.DuplicateName, resolve(std.testing.allocator, &dup));

    const empty = try resolve(std.testing.allocator, &.{});
    defer std.testing.allocator.free(empty);
    try std.testing.expectEqual(@as(usize, 0), empty.len);
}

test "default startup graph includes audio and resolves dependency-first" {
    const got = try resolve(std.testing.allocator, &default_defs);
    defer std.testing.allocator.free(got);
    var seen_window = false;
    var seen_audio = false;
    for (got) |name| {
        if (std.mem.eql(u8, name, "window")) seen_window = true;
        if (std.mem.eql(u8, name, "audio")) {
            try std.testing.expect(seen_window);
            seen_audio = true;
        }
    }
    try std.testing.expect(seen_audio);
    try std.testing.expectEqual(@as(usize, default_defs.len), got.len);
}
