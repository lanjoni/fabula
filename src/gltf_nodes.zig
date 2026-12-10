const std = @import("std");
const rm = @import("raymath");

// Minimal glTF scene-graph reader for fbl.render/gltf-nodes (protocol.md
// render/). raylib's LoadModel flattens the node hierarchy into merged
// meshes, but the level adapter needs node names, transforms and custom
// properties (Blender glTF extras) as data. This parses the JSON
// directly (plain .gltf or the JSON chunk of a .glb) without pulling
// libc-only parsers: allocations go through the caller's arena and the
// host's libc stdio seam reads the file.
//
pub const Json = union(enum) {
    nil,
    boolean: bool,
    number: f64,
    string: []const u8,
    array: []const Json,
    object: []const Member,
};

pub const Member = struct { key: []const u8, value: Json };

pub const Node = struct {
    name: ?[]const u8 = null,
    translation: ?[3]f64 = null,
    rotation: ?[4]f64 = null,
    scale: ?[3]f64 = null,
    extras: ?Json = null,
    parent: ?usize = null,
    children: []const usize = &.{},
    active: bool = false,
    local: rm.Matrix = rm.MatrixIdentity(),
    world: rm.Matrix = rm.MatrixIdentity(),
    primitive_start: usize = 0,
    primitive_count: usize = 0,
    bounds: ?[2][3]f64 = null,
    light: ?Json = null,
};

pub const Error = error{ ParseFailed, OutOfMemory };

// Owns the parsed document: all Json/string memory and the node list.
// Free with deinit (destroying the arena invalidates every view into it).
pub const Doc = struct {
    arena: *std.heap.ArenaAllocator,
    nodes: []Node,

    pub fn deinit(self: *Doc) void {
        const child = self.arena.child_allocator;
        self.arena.deinit();
        child.destroy(self.arena);
        self.* = undefined;
    }
};

// An empty document for engine-generated/baked handles (no glTF scene
// behind them): gltf-nodes reads an empty node list.
pub fn emptyDoc(child: std.mem.Allocator) Error!Doc {
    const arena = try child.create(std.heap.ArenaAllocator);
    arena.* = std.heap.ArenaAllocator.init(child);
    return .{ .arena = arena, .nodes = &.{} };
}

pub fn parse(child: std.mem.Allocator, bytes: []const u8) Error!Doc {
    var arena = try child.create(std.heap.ArenaAllocator);
    arena.* = std.heap.ArenaAllocator.init(child);
    errdefer {
        arena.deinit();
        child.destroy(arena);
    }
    const json_bytes_raw = (try glbJsonChunk(bytes)) orelse bytes;
    // All plain slices point into the PARSED buffer; dupe the input
    // into the arena so the doc owns every byte and outlives the file
    // read.
    const json_bytes = try arena.allocator().dupe(u8, json_bytes_raw);
    var p = Parser{ .arena = arena.allocator(), .b = json_bytes };
    const root = try p.parseValue();
    // Trailing whitespace only after the document.
    p.skipWs();
    if (p.i != p.b.len) return error.ParseFailed;
    const r = switch (root) {
        .object => |members| members,
        else => return error.ParseFailed,
    };
    const raw_nodes = member(r, "nodes") orelse return .{ .arena = arena, .nodes = &.{} };
    const list = switch (raw_nodes) {
        .array => |items| items,
        else => return error.ParseFailed,
    };
    const alloc = arena.allocator();
    const nodes = try alloc.alloc(Node, list.len);
    const meshes = arrayOf(member(r, "meshes"));
    const accessors = arrayOf(member(r, "accessors"));
    const lights = arrayOf(field(field(member(r, "extensions"), "KHR_lights_punctual"), "lights"));
    var primitive_start: usize = 0;
    for (list, 0..) |item, i| {
        const obj = switch (item) {
            .object => |m| m,
            else => return error.ParseFailed,
        };
        nodes[i] = .{
            .name = stringOf(member(obj, "name")),
            .translation = vec3Of(member(obj, "translation")),
            .rotation = vec4Of(member(obj, "rotation")),
            .scale = vec3Of(member(obj, "scale")),
            .extras = member(obj, "extras"),
            .primitive_start = primitive_start,
        };
        if (member(obj, "matrix")) |matrix| {
            const values = vecOf(16, matrix) orelse return error.ParseFailed;
            nodes[i].local = try readMatrix(values);
            const trs = decompose(nodes[i].local);
            nodes[i].translation = trs.pos;
            nodes[i].rotation = trs.rot;
            nodes[i].scale = trs.scale;
        } else {
            const t = nodes[i].translation orelse .{ 0, 0, 0 };
            const s = nodes[i].scale orelse .{ 1, 1, 1 };
            const q = nodes[i].rotation orelse .{ 0, 0, 0, 1 };
            nodes[i].local = rm.MatrixMultiply(
                rm.MatrixMultiply(rm.MatrixScale(@floatCast(s[0]), @floatCast(s[1]), @floatCast(s[2])), rm.QuaternionToMatrix(.{
                    .x = @floatCast(q[0]),
                    .y = @floatCast(q[1]),
                    .z = @floatCast(q[2]),
                    .w = @floatCast(q[3]),
                })),
                rm.MatrixTranslate(@floatCast(t[0]), @floatCast(t[1]), @floatCast(t[2])),
            );
        }
        const children = arrayOf(member(obj, "children"));
        if (children.len > 0) {
            const indices = try alloc.alloc(usize, children.len);
            for (children, indices) |value, *index| index.* = try indexOf(value, list.len);
            nodes[i].children = indices;
        }
        if (member(obj, "mesh")) |mesh| {
            const primitives = arrayOf(field(meshes[try indexOf(mesh, meshes.len)], "primitives"));
            var bounds: [2][3]f64 = .{ @splat(std.math.inf(f64)), @splat(-std.math.inf(f64)) };
            var have_bounds = true;
            for (primitives) |primitive| {
                if (field(primitive, "mode")) |mode| {
                    if (mode != .number or mode.number != 4) continue;
                }
                primitive_start += 1;
                nodes[i].primitive_count += 1;
                const position = field(field(primitive, "attributes"), "POSITION");
                if (!mergeBounds(accessors, position, &bounds)) have_bounds = false;
            }
            if (have_bounds and nodes[i].primitive_count > 0) nodes[i].bounds = bounds;
        }
        const light_extension = field(member(obj, "extensions"), "KHR_lights_punctual");
        if (field(light_extension, "light")) |light| {
            nodes[i].light = lights[try indexOf(light, lights.len)];
        }
    }
    try resolveNodes(alloc, nodes, r);
    return .{ .arena = arena, .nodes = nodes };
}

fn mergeBounds(accessors: []const Json, position: ?Json, bounds: *[2][3]f64) bool {
    const accessor = accessors[indexOf(position orelse return false, accessors.len) catch return false];
    const min = vecOf(3, field(accessor, "min")) orelse return false;
    const max = vecOf(3, field(accessor, "max")) orelse return false;
    for (0..3) |axis| {
        if (!std.math.isFinite(min[axis]) or !std.math.isFinite(max[axis]) or min[axis] > max[axis]) return false;
        bounds[0][axis] = @min(bounds[0][axis], min[axis]);
        bounds[1][axis] = @max(bounds[1][axis], max[axis]);
    }
    return true;
}

fn resolveNodes(alloc: std.mem.Allocator, nodes: []Node, root: []const Member) Error!void {
    const order = try alloc.alloc(usize, nodes.len);
    defer alloc.free(order);
    for (nodes, 0..) |node, i| {
        for (node.children) |child| {
            if (nodes[child].parent != null) return error.ParseFailed;
            nodes[child].parent = i;
        }
    }
    const scenes = arrayOf(member(root, "scenes"));
    if (scenes.len > 0) {
        const scene = if (member(root, "scene")) |index| try indexOf(index, scenes.len) else 0;
        for (arrayOf(field(scenes[scene], "nodes"))) |value| {
            const index = try indexOf(value, nodes.len);
            if (nodes[index].parent != null) return error.ParseFailed;
            nodes[index].active = true;
        }
    }
    var count: usize = 0;
    for (nodes, 0..) |*node, i| {
        if (node.parent != null) continue;
        if (scenes.len == 0) node.active = true;
        node.world = node.local;
        order[count] = i;
        count += 1;
    }
    var next: usize = 0;
    while (next < count) : (next += 1) {
        const node = nodes[order[next]];
        for (node.children) |child| {
            nodes[child].world = rm.MatrixMultiply(nodes[child].local, node.world);
            nodes[child].active = node.active;
            order[count] = child;
            count += 1;
        }
    }
    if (count != nodes.len) return error.ParseFailed;
}

fn indexOf(value: Json, len: usize) Error!usize {
    if (value != .number) return error.ParseFailed;
    const index = value.number;
    if (!(index >= 0 and index < @as(f64, @floatFromInt(len)) and @floor(index) == index))
        return error.ParseFailed;
    return @intFromFloat(index);
}

fn arrayOf(v: ?Json) []const Json {
    const value = v orelse return &.{};
    return if (value == .array) value.array else &.{};
}

fn field(v: ?Json, key: []const u8) ?Json {
    const value = v orelse return null;
    return if (value == .object) member(value.object, key) else null;
}

// GLB binary container: magic "glTF", version, total length, then the
// JSON chunk header (length + "JSON"). Returns the JSON bytes or null
// when the input is a plain JSON document.
fn glbJsonChunk(bytes: []const u8) Error!?[]const u8 {
    if (!std.mem.startsWith(u8, bytes, "glTF")) return null;
    if (bytes.len < 20 or std.mem.readInt(u32, bytes[4..8], .little) != 2)
        return error.ParseFailed;
    if (std.mem.readInt(u32, bytes[8..12], .little) != bytes.len or
        !std.mem.eql(u8, bytes[16..20], "JSON")) return error.ParseFailed;
    const json_len = std.mem.readInt(u32, bytes[12..16], .little);
    var offset: usize = 12;
    while (offset < bytes.len) {
        if (bytes.len - offset < 8) return error.ParseFailed;
        const length = std.mem.readInt(u32, bytes[offset..][0..4], .little);
        offset += 8;
        if (length % 4 != 0 or length > bytes.len - offset) return error.ParseFailed;
        offset += length;
    }
    return bytes[20..][0..json_len];
}

fn readMatrix(values: [16]f64) Error!rm.Matrix {
    var matrix: [16]f32 = undefined;
    for (values, &matrix) |value, *dest| {
        dest.* = @floatCast(value);
        if (!std.math.isFinite(dest.*)) return error.ParseFailed;
    }
    if (matrix[3] != 0 or matrix[7] != 0 or matrix[11] != 0 or matrix[15] != 1) return error.ParseFailed;
    return .{
        .m0 = matrix[0],
        .m1 = matrix[1],
        .m2 = matrix[2],
        .m3 = matrix[3],
        .m4 = matrix[4],
        .m5 = matrix[5],
        .m6 = matrix[6],
        .m7 = matrix[7],
        .m8 = matrix[8],
        .m9 = matrix[9],
        .m10 = matrix[10],
        .m11 = matrix[11],
        .m12 = matrix[12],
        .m13 = matrix[13],
        .m14 = matrix[14],
        .m15 = matrix[15],
    };
}

pub fn decompose(m: rm.Matrix) struct { pos: [3]f64, rot: [4]f64, scale: [3]f64 } {
    var translation: rm.Vector3 = undefined;
    var rotation: rm.Quaternion = undefined;
    var scale: rm.Vector3 = undefined;
    rm.MatrixDecompose(m, &translation, &rotation, &scale);
    return .{
        .pos = .{ translation.x, translation.y, translation.z },
        .rot = .{ rotation.x, rotation.y, rotation.z, rotation.w },
        .scale = .{ scale.x, scale.y, scale.z },
    };
}

fn member(members: []const Member, key: []const u8) ?Json {
    for (members) |m| {
        if (std.mem.eql(u8, m.key, key)) return m.value;
    }
    return null;
}

fn stringOf(v: ?Json) ?[]const u8 {
    const value = v orelse return null;
    return switch (value) {
        .string => |s| s,
        else => null,
    };
}

fn vecOf(comptime n: usize, v: ?Json) ?[n]f64 {
    const value = v orelse return null;
    const items = switch (value) {
        .array => |a| a,
        else => return null,
    };
    if (items.len != n) return null;
    var out: [n]f64 = undefined;
    for (items, 0..) |item, i| {
        out[i] = switch (item) {
            .number => |num| num,
            else => return null,
        };
    }
    return out;
}

fn vec3Of(v: ?Json) ?[3]f64 {
    return vecOf(3, v);
}
fn vec4Of(v: ?Json) ?[4]f64 {
    return vecOf(4, v);
}

const max_depth = 64;

const Parser = struct {
    arena: std.mem.Allocator,
    b: []const u8,
    i: usize = 0,
    depth: u32 = 0,

    fn fail(self: *Parser) Error {
        _ = self;
        return error.ParseFailed;
    }

    fn skipWs(self: *Parser) void {
        while (self.i < self.b.len) {
            switch (self.b[self.i]) {
                ' ', '\t', '\n', '\r' => self.i += 1,
                else => return,
            }
        }
    }

    fn parseValue(self: *Parser) Error!Json {
        self.skipWs();
        if (self.i >= self.b.len) return self.fail();
        self.depth += 1;
        if (self.depth > max_depth) return error.ParseFailed;
        defer self.depth -= 1;
        switch (self.b[self.i]) {
            '{' => return self.parseObject(),
            '[' => return self.parseArray(),
            '"' => return .{ .string = try self.parseString() },
            't' => return self.parseLiteral("true", Json{ .boolean = true }),
            'f' => return self.parseLiteral("false", Json{ .boolean = false }),
            'n' => return self.parseLiteral("null", .nil),
            '-', '0'...'9' => return self.parseNumber(),
            else => return self.fail(),
        }
    }

    fn parseLiteral(self: *Parser, comptime text: []const u8, value: Json) Error!Json {
        if (self.b.len - self.i < text.len) return self.fail();
        if (!std.mem.eql(u8, self.b[self.i .. self.i + text.len], text)) return self.fail();
        self.i += text.len;
        return value;
    }

    fn parseNumber(self: *Parser) Error!Json {
        const start = self.i;
        if (self.i < self.b.len and self.b[self.i] == '-') self.i += 1;
        while (self.i < self.b.len) {
            switch (self.b[self.i]) {
                '0'...'9', '.', 'e', 'E', '+', '-' => self.i += 1,
                else => break,
            }
        }
        const text = self.b[start..self.i];
        if (text.len == 0 or std.mem.eql(u8, text, "-")) return self.fail();
        const n = std.fmt.parseFloat(f64, text) catch return self.fail();
        return .{ .number = n };
    }

    fn parseString(self: *Parser) Error![]const u8 {
        if (self.i >= self.b.len or self.b[self.i] != '"') return self.fail();
        self.i += 1;
        const start = self.i;
        while (self.i < self.b.len) {
            switch (self.b[self.i]) {
                '"' => {
                    const plain = self.b[start..self.i];
                    self.i += 1;
                    return plain;
                },
                '\\' => return self.parseEscapedString(start),
                else => self.i += 1,
            }
        }
        return self.fail();
    }

    // Escapes present: rescan from `start` decoding into the arena.
    fn parseEscapedString(self: *Parser, start: usize) Error![]const u8 {
        var out = std.ArrayListUnmanaged(u8).empty;
        try out.appendSlice(self.arena, self.b[start..self.i]);
        while (true) {
            if (self.i >= self.b.len) return self.fail();
            const c = self.b[self.i];
            if (c == '"') {
                self.i += 1;
                return out.items;
            }
            if (c != '\\') {
                try out.append(self.arena, c);
                self.i += 1;
                continue;
            }
            self.i += 1;
            if (self.i >= self.b.len) return self.fail();
            switch (self.b[self.i]) {
                '"' => try out.append(self.arena, '"'),
                '\\' => try out.append(self.arena, '\\'),
                '/' => try out.append(self.arena, '/'),
                'b' => try out.append(self.arena, 0x08),
                'f' => try out.append(self.arena, 0x0C),
                'n' => try out.append(self.arena, '\n'),
                'r' => try out.append(self.arena, '\r'),
                't' => try out.append(self.arena, '\t'),
                'u' => {
                    self.i += 1; // past 'u'
                    const cp = self.parseHex4() catch return self.fail();
                    var full = cp;
                    // Surrogate pair: high D800-DBFF must pair with
                    // a low DC00-DFFF for code points above the BMP.
                    if (cp >= 0xD800 and cp <= 0xDBFF) {
                        const save = self.i;
                        if (save + 6 <= self.b.len and
                            self.b[save] == '\\' and self.b[save + 1] == 'u')
                        {
                            self.i = save + 2;
                            const low = self.parseHex4() catch blk: {
                                self.i = save;
                                break :blk 0;
                            };
                            if (low >= 0xDC00 and low <= 0xDFFF) {
                                full = 0x10000 + (cp - 0xD800) * 0x400 + (low - 0xDC00);
                            } else {
                                self.i = save;
                            }
                        }
                    }
                    var buf: [4]u8 = undefined;
                    const len = std.unicode.utf8Encode(full, &buf) catch return self.fail();
                    try out.appendSlice(self.arena, buf[0..len]);
                    continue;
                },
                else => return self.fail(),
            }
            self.i += 1;
        }
    }

    fn parseHex4(self: *Parser) Error!u21 {
        if (self.i + 4 > self.b.len) return self.fail();
        const hex = self.b[self.i .. self.i + 4];
        self.i += 4;
        return std.fmt.parseInt(u21, hex, 16) catch self.fail();
    }

    fn parseArray(self: *Parser) Error!Json {
        self.i += 1; // '['
        var items = std.ArrayListUnmanaged(Json).empty;
        self.skipWs();
        if (self.i < self.b.len and self.b[self.i] == ']') {
            self.i += 1;
            return .{ .array = items.items }; // allocation on first push; empty keeps static len 0
        }
        while (true) {
            try items.append(self.arena, try self.parseValue());
            self.skipWs();
            if (self.i >= self.b.len) return self.fail();
            switch (self.b[self.i]) {
                ',' => self.i += 1,
                ']' => {
                    self.i += 1;
                    return .{ .array = try self.arena.dupe(Json, items.items) };
                },
                else => return self.fail(),
            }
        }
    }

    fn parseObject(self: *Parser) Error!Json {
        self.i += 1; // '{'
        var members = std.ArrayListUnmanaged(Member).empty;
        self.skipWs();
        if (self.i < self.b.len and self.b[self.i] == '}') {
            self.i += 1;
            return .{ .object = members.items };
        }
        while (true) {
            self.skipWs();
            const key = try self.parseString();
            self.skipWs();
            if (self.i >= self.b.len or self.b[self.i] != ':') return self.fail();
            self.i += 1;
            const value = try self.parseValue();
            try members.append(self.arena, .{ .key = key, .value = value });
            self.skipWs();
            if (self.i >= self.b.len) return self.fail();
            switch (self.b[self.i]) {
                ',' => self.i += 1,
                '}' => {
                    self.i += 1;
                    return .{ .object = try self.arena.dupe(Member, members.items) };
                },
                else => return self.fail(),
            }
        }
    }
};

fn expectDoc(bytes: []const u8) !Doc {
    return parse(std.testing.allocator, bytes);
}

test "node extras keep escapes, numbers, nested values" {
    var doc = try expectDoc(
        \\{"nodes": [{"name": "n", "translation": [1, -2.5e2, 3],
        \\ "extras": {"msg": "a\n\u00e9\ud83d\ude00", "depth": 7, "on": true, "z": null,
        \\ "list": [1, [2]], "e": {}}}]}
    );
    defer doc.deinit();
    try std.testing.expectEqual(@as(usize, 1), doc.nodes.len);
    const n = doc.nodes[0];
    try std.testing.expect(n.translation != null);
    try std.testing.expectEqual(@as(f64, -250), n.translation.?[1]);
    const extras = n.extras.?.object;
    const msg = for (extras) |m| {
        if (std.mem.eql(u8, m.key, "msg")) break m.value.string;
    } else unreachable;
    // "a" newline, then U+00E9, then U+1F600.
    try std.testing.expectEqualSlices(u8, "a\n\xC3\xa9\xF0\x9F\x98\x80", msg);
    const depth = for (extras) |m| {
        if (std.mem.eql(u8, m.key, "depth")) break m.value.number;
    } else unreachable;
    try std.testing.expectEqual(@as(f64, 7), depth);
    const on = for (extras) |m| {
        if (std.mem.eql(u8, m.key, "on")) break m.value.boolean;
    } else unreachable;
    try std.testing.expect(on);
}

// Fixture-driven checks exercise a real glTF export (33 nodes,
// 32 with extras) and the GLB container path (robot.glb). File reads go
// through fbl's libc stdio seam (std.Io needs a threaded io instance in
// tests; the seam is what production load uses anyway).
const fbl = @import("fbl.zig");

test "gltf fixture parses with names and extras" {
    const bytes = try fbl.readFile(std.testing.allocator, "assets/test/gltf/waterfallGuide18.gltf");
    defer std.testing.allocator.free(bytes);
    var doc = try expectDoc(bytes);
    defer doc.deinit();
    try std.testing.expectEqual(@as(usize, 33), doc.nodes.len);
    var with_extras: usize = 0;
    var saw_trunk = false;
    for (doc.nodes) |n| {
        if (n.extras != null) with_extras += 1;
        if (n.name) |name| {
            if (std.mem.eql(u8, name, "Tree Trunk")) saw_trunk = true;
        }
    }
    try std.testing.expectEqual(@as(usize, 32), with_extras);
    try std.testing.expect(saw_trunk);
}

test "glb container parses robot fixture" {
    const bytes = try fbl.readFile(std.testing.allocator, "assets/examples/robot.glb");
    defer std.testing.allocator.free(bytes);
    var doc = try expectDoc(bytes);
    defer doc.deinit();
    try std.testing.expect(doc.nodes.len > 0);
    try std.testing.expectError(error.ParseFailed, expectDoc(bytes[0 .. bytes.len - 1]));
}

test "node hierarchy keeps local transforms and resolves the default scene" {
    var doc = try expectDoc(
        \\{"scene": 1, "scenes": [{"nodes":[2]}, {"nodes":[1]}], "nodes": [
        \\  {"matrix": [2, 0, 0, 0, 0, 3, 0, 0, 0, 0, 4, 0, 1, 2, 3, 1]},
        \\  {"translation": [0, 8, 0], "rotation":[1, 0, 0, 0], "scale":[2, 2, 2], "children": [0]},
        \\  {}]}
    );
    defer doc.deinit();
    try std.testing.expectEqual([3]f64{ 1, 2, 3 }, doc.nodes[0].translation.?);
    try std.testing.expectEqual([3]f64{ 2, 3, 4 }, doc.nodes[0].scale.?);
    try std.testing.expectEqual([4]f64{ 0, 0, 0, 1 }, doc.nodes[0].rotation.?);
    try std.testing.expectEqual(@as(?usize, 1), doc.nodes[0].parent);
    try std.testing.expectEqualSlices(usize, &.{0}, doc.nodes[1].children);
    try std.testing.expectEqual([3]f64{ 2, 4, -6 }, decompose(doc.nodes[0].world).pos);
    try std.testing.expect(doc.nodes[0].active);
    try std.testing.expect(!doc.nodes[2].active);
    try std.testing.expectError(error.ParseFailed, expectDoc(
        \\{"nodes":[{"children":[1]},{"children":[0]}]}
    ));
}

test "malformed input fails cleanly" {
    try std.testing.expectError(error.ParseFailed, expectDoc("{"));
    try std.testing.expectError(error.ParseFailed, expectDoc(""));
    try std.testing.expectError(error.ParseFailed, expectDoc("[1, 2, "));
    try std.testing.expectError(error.ParseFailed, expectDoc("{\"a\": tru}"));
}
