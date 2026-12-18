const std = @import("std");
const fbl = @import("fbl.zig");
const jz = @import("jz.zig");
const j = @import("janet_h.zig");
const draw = @import("draw.zig");

// The fbl.draw/ cfuns (docs/protocol.md draw/): immediate-mode
// primitives queued from Janet, flushed by the host harness at present
// and cleared automatically each frame. Geometry arguments are tuples
// of numbers ([x y z] positions, [r g b] / [r g b a] colors 0-255).

var registered: ?*draw.Queue = null;

pub fn register(env: [*c]j.JanetTable, q: *draw.Queue) fbl.Error!void {
    registered = q;
    const mod = try fbl.module(env, "draw");
    j.janet_def(mod, "cube!", j.janet_wrap_cfunction(&cfunCube), "(fbl.draw/cube! pos he color) / (fbl.draw/cube! pos he color rot)\n\nQueue a solid cube: pos [x y z], he [hx hy hz] half-extents, color [r g b] or [r g b a] 0-255, optional rot quaternion [x y z w].");
    j.janet_def(mod, "cube-wires!", j.janet_wrap_cfunction(&cfunCubeWires), "(fbl.draw/cube-wires! pos he color) / + optional rot\n\nQueue a wire cube. Same argument shapes as fbl.draw/cube!.");
    j.janet_def(mod, "sphere!", j.janet_wrap_cfunction(&cfunSphere), "(fbl.draw/sphere! pos radius color &opt position-source)\n\nQueue a solid sphere. With an entity id, pos is a world-axis offset from the entity's displayed position.");
    j.janet_def(mod, "sphere-wires!", j.janet_wrap_cfunction(jz.cfun("sphere-wires!", sphereWires)), "(fbl.draw/sphere-wires! pos radius color)\n\nQueue a wire sphere.");
    j.janet_def(mod, "capsule!", j.janet_wrap_cfunction(jz.cfun("capsule!", capsule)), "(fbl.draw/capsule! pos half-height radius color)\n\nQueue a solid capsule.");
    j.janet_def(mod, "cylinder!", j.janet_wrap_cfunction(jz.cfun("cylinder!", cylinder)), "(fbl.draw/cylinder! pos half-height radius color)\n\nQueue a solid cylinder.");
    j.janet_def(mod, "line!", j.janet_wrap_cfunction(jz.cfun("line!", line)), "(fbl.draw/line! from to color)\n\nQueue a 3D line segment from to.");
    j.janet_def(mod, "plane!", j.janet_wrap_cfunction(jz.cfun("plane!", plane)), "(fbl.draw/plane! pos [hx hz] color)\n\nQueue a solid ground plane.");
    j.janet_def(mod, "grid!", j.janet_wrap_cfunction(jz.cfun("grid!", grid)), "(fbl.draw/grid! rows spacing)\n\nQueue the debug grid rows x rows.");
    j.janet_def(mod, "text!", j.janet_wrap_cfunction(jz.cfun("text!", text)), "(fbl.draw/text! string x y size color)\n\nQueue 2D text at x y (screen pixels), font size in points.");
    j.janet_def(mod, "circle-wires!", j.janet_wrap_cfunction(jz.cfun("circle-wires!", circleWires)), "(fbl.draw/circle-wires! center radius color)\n\nQueue a 2D circle outline in viewport pixels. The center is [x y] and the radius must be positive.");
    j.janet_def(mod, "rectangle!", j.janet_wrap_cfunction(jz.cfun("rectangle!", rectangle)), "(fbl.draw/rectangle! bounds color)\n\nQueue a filled rectangle [x y width height] in viewport pixels.");
    j.janet_def(mod, "rectangle-wires!", j.janet_wrap_cfunction(jz.cfun("rectangle-wires!", rectangleWires)), "(fbl.draw/rectangle-wires! bounds color)\n\nQueue a one-pixel rectangle outline [x y width height] in viewport pixels.");
    // Re-merge so the merged prefix bindings see the cfuns just bound.
    try fbl.merge(env, "draw");
}

pub fn clearRegistered(q: *draw.Queue) void {
    if (registered == q) registered = null;
}

var msg_buf: [256]u8 = undefined;

fn seqLen(v: j.Janet) ?i32 {
    if (j.janet_checktype(v, j.JANET_TUPLE) != 0 or j.janet_checktype(v, j.JANET_ARRAY) != 0)
        return j.janet_length(v);
    return null;
}

// The panic helpers return noreturn, but the format may need a buffer
// sized to the name; a fixed buffer with a static fallback keeps every
// call site small.
fn numberAt(v: j.Janet, i: i32, name: []const u8, what: []const u8) f32 {
    return readScalar(j.janet_get(v, j.janet_wrap_integer(i)), name, what);
}

fn readVec3(v: j.Janet, name: []const u8, what: []const u8) [3]f32 {
    const n = seqLen(v) orelse {
        fbl.panicFmt(&msg_buf, "fbl.draw/{s}: {s} must be a number tuple", .{ name, what });
    };
    if (n != 3) {
        fbl.panicFmt(&msg_buf, "fbl.draw/{s}: {s} must have 3 numbers", .{ name, what });
    }
    return .{
        numberAt(v, 0, name, what),
        numberAt(v, 1, name, what),
        numberAt(v, 2, name, what),
    };
}

fn readScalar(v: j.Janet, name: []const u8, what: []const u8) f32 {
    return fbl.finiteFloat(v) orelse
        fbl.panicFmt(&msg_buf, "fbl.draw/{s}: {s} must be a finite number", .{ name, what });
}

fn readPixel(v: j.Janet, name: []const u8, what: []const u8, min: c_int, max: c_int) c_int {
    if (j.janet_checktype(v, j.JANET_NUMBER) != 0) {
        const n = j.janet_unwrap_number(v);
        if (n >= @as(f64, @floatFromInt(min)) and n <= @as(f64, @floatFromInt(max))) return @intFromFloat(n);
    }
    fbl.panicFmt(&msg_buf, "fbl.draw/{s}: {s} must be in {d}..{d}", .{ name, what, min, max });
}

fn readColor(v: j.Janet, name: []const u8) [4]u8 {
    const n = seqLen(v) orelse {
        fbl.panicFmt(&msg_buf, "fbl.draw/{s}: color must be [r g b] or [r g b a]", .{name});
    };
    if (n != 3 and n != 4) {
        fbl.panicFmt(&msg_buf, "fbl.draw/{s}: color must have 3 or 4 numbers", .{name});
    }
    var c: [4]u8 = .{ 255, 255, 255, 255 };
    for (0..@intCast(n)) |i| {
        const raw = numberAt(v, @intCast(i), name, "color");
        if (!(raw >= 0 and raw <= 255)) {
            fbl.panicFmt(&msg_buf, "fbl.draw/{s}: color entries must be in 0-255", .{name});
        }
        c[i] = @intFromFloat(raw);
    }
    return c;
}

fn push(item: draw.Item) j.Janet {
    const queue = registered.?;
    if (queue.push(item)) |_| {
        return j.janet_wrap_nil();
    } else |_| {
        if (item.kind == .text) queue.allocator.free(item.text);
        j.janet_panic("fbl.draw: out of memory queueing a draw");
    }
}

// 3-arg or 4-arg (optional rotation quaternion). Raw cfuns: jz.cfun
// fixes arity, while a rotation knob must stay optional for existing
// scripts.
fn cfunCubeRaw(comptime kind: draw.Kind, comptime name: []const u8, argc: i32, argv: [*c]j.Janet) j.Janet {
    if (argc != 3 and argc != 4) j.janet_arity(argc, 3, 4);
    var rot: [4]f32 = .{ 0, 0, 0, 1 };
    if (argc == 4) rot = quatIfSet(argv[3], name);
    return push(.{
        .kind = kind,
        .pos = readVec3(argv[0], name, "pos"),
        .params = readVec3(argv[1], name, "he"),
        .color = readColor(argv[2], name),
        .rot = rot,
    });
}

fn cfunCube(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    return cfunCubeRaw(.cube, "cube!", argc, argv);
}

fn cfunCubeWires(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    return cfunCubeRaw(.cube_wires, "cube-wires!", argc, argv);
}

// Optional 4th argument: rotation quaternion [x y z w]; nil -> identity.
fn quatIfSet(v: j.Janet, comptime name: []const u8) [4]f32 {
    if (j.janet_checktype(v, j.JANET_NIL) != 0) return .{ 0, 0, 0, 1 };
    if (j.janet_checktype(v, j.JANET_TUPLE) == 0 and j.janet_checktype(v, j.JANET_ARRAY) == 0) {
        fbl.panicFmt(&msg_buf, "fbl.draw/{s}: rot must be a number tuple", .{name});
    }
    if (j.janet_length(v) != 4) {
        fbl.panicFmt(&msg_buf, "fbl.draw/{s}: rot must have 4 numbers", .{name});
    }
    var q: [4]f32 = undefined;
    inline for (0..4) |i| q[i] = numberAt(v, @intCast(i), name, "rot");
    const ql = @sqrt(q[0] * q[0] + q[1] * q[1] + q[2] * q[2] + q[3] * q[3]);
    if (ql > 0) {
        q = .{ q[0] / ql, q[1] / ql, q[2] / ql, q[3] / ql };
    } else {
        return .{ 0, 0, 0, 1 };
    }
    return q;
}

fn cfunSphere(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_arity(argc, 3, 4);
    var item: draw.Item = .{
        .kind = .sphere,
        .pos = readVec3(argv[0], "sphere!", "pos"),
        .params = .{ readScalar(argv[1], "sphere!", "radius"), 0, 0 },
        .color = readColor(argv[2], "sphere!"),
    };
    if (argc == 4) {
        if (j.janet_checktype(argv[3], j.JANET_NUMBER) == 0)
            j.janet_panic("fbl.draw/sphere!: position-source must be an entity id");
        const id = j.janet_unwrap_number(argv[3]);
        if (!(id >= 1 and id <= std.math.maxInt(u32) and id == @floor(id)))
            j.janet_panic("fbl.draw/sphere!: position-source must be an entity id");
        item.position_source = @fromBackingInt(@intCast(@as(u32, @intFromFloat(id))));
    }
    return push(item);
}

fn sphereWires(pos: j.Janet, radius: j.Janet, color: j.Janet) j.Janet {
    return push(.{
        .kind = .sphere_wires,
        .pos = readVec3(pos, "sphere-wires!", "pos"),
        .params = .{ readScalar(radius, "sphere-wires!", "radius"), 0, 0 },
        .color = readColor(color, "sphere-wires!"),
    });
}

fn capsule(pos: j.Janet, half_height: j.Janet, radius: j.Janet, color: j.Janet) j.Janet {
    return push(.{
        .kind = .capsule,
        .pos = readVec3(pos, "capsule!", "pos"),
        .params = .{
            readScalar(half_height, "capsule!", "half-height"),
            readScalar(radius, "capsule!", "radius"),
            0,
        },
        .color = readColor(color, "capsule!"),
    });
}

fn cylinder(pos: j.Janet, half_height: j.Janet, radius: j.Janet, color: j.Janet) j.Janet {
    return push(.{
        .kind = .cylinder,
        .pos = readVec3(pos, "cylinder!", "pos"),
        .params = .{
            readScalar(half_height, "cylinder!", "half-height"),
            readScalar(radius, "cylinder!", "radius"),
            0,
        },
        .color = readColor(color, "cylinder!"),
    });
}

fn line(from: j.Janet, to: j.Janet, color: j.Janet) j.Janet {
    return push(.{
        .kind = .line,
        .pos = readVec3(from, "line!", "from"),
        .params = readVec3(to, "line!", "to"),
        .color = readColor(color, "line!"),
    });
}

fn plane(pos: j.Janet, hx_hz: j.Janet, color: j.Janet) j.Janet {
    const n = seqLen(hx_hz) orelse {
        fbl.panicFmt(&msg_buf, "fbl.draw/plane!: [hx hz] must be a number tuple", .{});
    };
    if (n != 2) {
        fbl.panicFmt(&msg_buf, "fbl.draw/plane!: [hx hz] must have 2 numbers", .{});
    }
    return push(.{
        .kind = .plane,
        .pos = readVec3(pos, "plane!", "pos"),
        .params = .{
            numberAt(hx_hz, 0, "plane!", "hx hz"),
            numberAt(hx_hz, 1, "plane!", "hx hz"),
            0,
        },
        .color = readColor(color, "plane!"),
    });
}

fn grid(rows: j.Janet, spacing: j.Janet) j.Janet {
    return push(.{
        .kind = .grid,
        .params = .{ readScalar(spacing, "grid!", "spacing"), 0, 0 },
        .pixels = .{ readPixel(rows, "grid!", "rows", 0, 65535), 0, 0 },
    });
}

fn circleWires(center: j.Janet, radius: j.Janet, color: j.Janet) j.Janet {
    if (seqLen(center) != 2) j.janet_panic("fbl.draw/circle-wires!: center must have 2 numbers");
    const r = readScalar(radius, "circle-wires!", "radius");
    if (r <= 0) j.janet_panic("fbl.draw/circle-wires!: radius must be positive");
    return push(.{
        .kind = .circle_wires,
        .pos = .{
            numberAt(center, 0, "circle-wires!", "center"),
            numberAt(center, 1, "circle-wires!", "center"),
            0,
        },
        .params = .{ r, 0, 0 },
        .color = readColor(color, "circle-wires!"),
    });
}

fn queueRectangle(kind: draw.Kind, name: []const u8, bounds: j.Janet, color: j.Janet) j.Janet {
    if (seqLen(bounds) != 4) fbl.panicFmt(&msg_buf, "fbl.draw/{s}: bounds must be [x y width height]", .{name});
    const width = numberAt(bounds, 2, name, "width");
    const height = numberAt(bounds, 3, name, "height");
    if (width <= 0 or height <= 0) fbl.panicFmt(&msg_buf, "fbl.draw/{s}: width and height must be positive", .{name});
    return push(.{
        .kind = kind,
        .pos = .{ numberAt(bounds, 0, name, "x"), numberAt(bounds, 1, name, "y"), 0 },
        .params = .{ width, height, 0 },
        .color = readColor(color, name),
    });
}

fn rectangle(bounds: j.Janet, color: j.Janet) j.Janet {
    return queueRectangle(.rectangle, "rectangle!", bounds, color);
}

fn rectangleWires(bounds: j.Janet, color: j.Janet) j.Janet {
    return queueRectangle(.rectangle_wires, "rectangle-wires!", bounds, color);
}

fn text(msg: j.Janet, x: j.Janet, y: j.Janet, size: j.Janet, color: j.Janet) j.Janet {
    const pixels = [3]c_int{
        readPixel(x, "text!", "x", std.math.minInt(c_int), std.math.maxInt(c_int)),
        readPixel(y, "text!", "y", std.math.minInt(c_int), std.math.maxInt(c_int)),
        readPixel(size, "text!", "size", 1, std.math.maxInt(c_int)),
    };
    const rgba = readColor(color, "text!");
    const s = j.janet_to_string(msg);
    const head = j.janet_string_head(s);
    const bytes = s[0..@intCast(head.*.length)];
    // The queue owns text bytes: copy out of the janet GC heap onto the
    // host allocator with a trailing NUL for DrawText.
    const copied = registered.?.allocator.dupeSentinel(u8, bytes, 0) catch
        j.janet_panic("fbl.draw: out of memory queueing a draw");
    return push(.{
        .kind = .text,
        .pixels = pixels,
        .color = rgba,
        .text = copied,
    });
}

test "draw cfuns queue geometry and text" {
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.draw/cube! [0 0 0] [1 1 1] [300 0 0])"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.draw/cube! [0 0 0] [1 1 1] [300 0 0] [0 0 0 1])"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.draw/cube! [0 0 0] [1 1 1] [1 0 0] [0 0 0])"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.draw/sphere! [0 0 0] :r [10 20 30])"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.draw/grid! 1e30 1)"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.draw/text! \"hi\" 10 20 1e30 [0 255 0])"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.draw/circle-wires! [10 20 30] 6 [255 0 0])"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.draw/circle-wires! [10 20] 0 [255 0 0])"));

    _ = try engine.eval("(fbl.draw/cube! [1 2 3] [1 1 1] [255 0 0 128])");
    _ = try engine.eval("(fbl.draw/cube! [0 0 0] [1 1 1] [255 0 0] [0 0 0.70710678 0.70710678])");
    _ = try engine.eval("(fbl.draw/line! [0 0 0] [1 2 3] [10 20 30])");
    _ = try engine.eval("(fbl.draw/grid! 12 1)");
    _ = try engine.eval("(fbl.draw/text! \"hi\" 10 20 24 [0 255 0])");
    _ = try engine.eval("(fbl.draw/circle-wires! [10.5 20] 6 [255 0 0 128])");
    const items = engine.draw.items.items;
    try std.testing.expectEqual(@as(usize, 6), items.len);
    try std.testing.expectEqual(draw.Kind.cube, items[0].kind);
    try std.testing.expectEqual(@as(f32, 2), items[0].pos[1]);
    try std.testing.expectEqual(@as(u8, 128), items[0].color[3]);
    try std.testing.expectApproxEqAbs(@as(f32, 0.70710678), items[1].rot[2], 0.0001);
    try std.testing.expectEqual(draw.Kind.line, items[2].kind);
    try std.testing.expectEqual(@as(f32, 3), items[2].params[2]);
    try std.testing.expectEqual(draw.Kind.grid, items[3].kind);
    try std.testing.expectEqual(draw.Kind.text, items[4].kind);
    try std.testing.expectEqualStrings("hi", items[4].text);
    try std.testing.expectEqual(draw.Kind.circle_wires, items[5].kind);
    try std.testing.expectEqual([3]f32{ 10.5, 20, 0 }, items[5].pos);
    try std.testing.expectEqual(@as(f32, 6), items[5].params[0]);
    try std.testing.expectEqual(@as(u8, 128), items[5].color[3]);

    engine.draw.clear();
    try std.testing.expectEqual(@as(usize, 0), engine.draw.len());
}
