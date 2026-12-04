const std = @import("std");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");
const jz = @import("jz.zig");
const render_assets = @import("render_assets.zig");
const gltf_nodes = @import("gltf_nodes.zig");

// The fbl.render asset cfuns (docs/protocol.md render/): load-gltf +
// gltf-nodes. The GPU half runs through the host loader hook; node data
// (names, transforms, Crocotile extras) parses engine-side and crosses
// to Janet as tables keyed by keywords.

var registered: ?*render_assets.State = null;

pub fn register(env: [*c]j.JanetTable, s: *render_assets.State) fbl.Error!void {
    registered = s;
    const mod = try fbl.module(env, "render");
    j.janet_def(
        mod,
        "load-gltf",
        j.janet_wrap_cfunction(&cfunLoad),
        "(fbl.render/load-gltf path)\n\nLoad a glTF/GLB asset and return an opaque mesh handle. Node data (names, transforms, glTF extras) is available through fbl.render/gltf-nodes. GPU resources release when the last entity using the mesh is destroyed.",
    );
    j.janet_def(
        mod,
        "gltf-nodes",
        j.janet_wrap_cfunction(&cfunNodes),
        "(fbl.render/gltf-nodes handle)\n\nNode tables for a loaded glTF: {:name :extras :pos :rot :scale} in file order (name/extras/pos/rot/scale are nil when the node omits them). extras is a table of the glTF node's custom properties (Crocotile objects export them).",
    );
    // Re-merge so the merged prefix bindings see the cfuns just bound.
    try fbl.merge(env, "render");
}

pub fn clearRegistered(s: *render_assets.State) void {
    if (registered == s) registered = null;
}

var err_buf: [1024]u8 = undefined;

fn cfunLoad(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = registered orelse j.janet_panic("asset state not initialized");
    if (j.janet_checktype(argv[0], j.JANET_STRING) == 0 and
        j.janet_checktype(argv[0], j.JANET_SYMBOL) == 0)
    {
        j.janet_panic("fbl.render/load-gltf expects a path string");
    }
    const s = j.janet_to_string(argv[0]);
    const head = j.janet_string_head(s);
    const path = s[0..@intCast(head.*.length)];
    const handle = st.load(path) catch |err| switch (err) {
        error.LoadFailed, error.ParseFailed => {
            const msg = std.fmt.bufPrintZ(&err_buf, "fbl.render/load-gltf: cannot load {s}", .{path}) catch
                "fbl.render/load-gltf: cannot load asset";
            j.janet_panic(msg.ptr);
        },
        error.OutOfMemory => j.janet_panic("fbl.render/load-gltf: out of memory"),
    };
    return j.janet_wrap_integer(@intCast(handle));
}

fn cfunNodes(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = registered orelse j.janet_panic("asset state not initialized");
    if (j.janet_checktype(argv[0], j.JANET_NUMBER) == 0)
        j.janet_panic("fbl.render/gltf-nodes expects a mesh handle");
    const id = j.janet_unwrap_number(argv[0]);
    if (!(id >= 1 and @floor(id) == id and id <= std.math.maxInt(u32)))
        j.janet_panic("fbl.render/gltf-nodes: unknown mesh handle");
    const doc = st.docOf(@intFromFloat(id)) orelse
        j.janet_panic("fbl.render/gltf-nodes: unknown mesh handle");

    // Top array rooted for the whole build; each node table is rooted
    // while being filled and unrooted once attached to the array.
    const out = j.janet_array(@as(i32, @intCast(doc.nodes.len)));
    const outv = j.janet_wrap_array(out);
    j.janet_gcroot(outv);
    for (doc.nodes) |node| {
        const tv = j.janet_wrap_table(j.janet_table(8));
        j.janet_gcroot(tv);
        j.janet_put(tv, j.janet_ckeywordv("name"), stringOrNull(node.name));
        j.janet_put(tv, j.janet_ckeywordv("pos"), tupleOrNull(node.translation));
        j.janet_put(tv, j.janet_ckeywordv("rot"), tupleOrNull(node.rotation));
        j.janet_put(tv, j.janet_ckeywordv("scale"), tupleOrNull(node.scale));
        j.janet_put(tv, j.janet_ckeywordv("extras"), extraOrNull(node.extras));
        j.janet_array_push(out, tv);
        _ = j.janet_gcunroot(tv);
    }
    _ = j.janet_gcunroot(outv);
    return outv;
}

fn stringOrNull(s: ?[]const u8) j.Janet {
    const bytes = s orelse return j.janet_wrap_nil();
    // janet_string copies the arena-owned bytes into the GC heap.
    return j.janet_wrap_string(j.janet_string(bytes.ptr, @as(i32, @intCast(bytes.len))));
}

fn tupleOrNull(v: anytype) j.Janet {
    const vals = v orelse return j.janet_wrap_nil();
    // tuple_begin allocates once; fills never allocate, so no GC can
    // sweep between creation and return.
    const tuple = j.janet_tuple_begin(@as(i32, @intCast(vals.len)));
    inline for (0..vals.len) |i| tuple[@intCast(i)] = j.janet_wrap_number(vals[i]);
    return j.janet_wrap_tuple(j.janet_tuple_end(tuple));
}
// Json tree -> Janet (objects become tables keyed by keywords; arrays
// tuples; strings/numbers/bools direct). Child containers are built
// bottom-up, rooted at creation, unrooted once attached to the rooted
// parent.
fn extraOrNull(v: ?gltf_nodes.Json) j.Janet {
    const value = v orelse return j.janet_wrap_nil();
    return convert(value);
}

fn convert(v: gltf_nodes.Json) j.Janet {
    return switch (v) {
        .nil => j.janet_wrap_nil(),
        .boolean => |b| j.janet_wrap_boolean(@intFromBool(b)),
        .number => |n| j.janet_wrap_number(n),
        .string => |s| return j.janet_wrap_string(j.janet_string(s.ptr, @as(i32, @intCast(s.len)))),
        .array => |items| {
            const av = j.janet_wrap_array(j.janet_array(@as(i32, @intCast(items.len + 1))));
            j.janet_gcroot(av);
            for (items) |item| {
                const child = convert(item); // rooted while open
                j.janet_array_push(j.janet_unwrap_array(av), child);
                _ = j.janet_gcunroot(child);
            }
            _ = j.janet_gcunroot(av);
            return av;
        },
        .object => |members| {
            const tv = j.janet_wrap_table(j.janet_table(@as(i32, @intCast(members.len + 1))));
            j.janet_gcroot(tv);
            for (members) |m| {
                const child = convert(m.value); // rooted while open
                j.janet_put(tv, keywordOf(m.key), child);
                _ = j.janet_gcunroot(child);
            }
            _ = j.janet_gcunroot(tv);
            return tv;
        },
    };
}

fn convertString(s: []const u8) j.Janet {
    return j.janet_wrap_string(j.janet_string(s.ptr, @intCast(s.len)));
}

var key_buf: [256]u8 = undefined;

fn keywordOf(key: []const u8) j.Janet {
    // Keywords are interned (permanent), so no GC concern. Oversized
    // keys go through a heap copy with an explicit lifetime.
    if (key.len < key_buf.len) {
        // janet_ckeywordv wants NUL-terminated bytes; copy without
        // keeping the allocation alive past the call.
        const z = std.fmt.bufPrintZ(&key_buf, "{s}", .{key}) catch return j.janet_wrap_nil();
        return j.janet_ckeywordv(z.ptr);
    }
    const owned = fbl.allocator.dupeZ(u8, key) catch return j.janet_wrap_nil();
    defer fbl.allocator.free(owned);
    return j.janet_ckeywordv(owned.ptr);
}

test "asset cfuns load the fixture and expose nodes" {
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    const count = try engine.eval(
        "(length (fbl.render/gltf-nodes (fbl.render/load-gltf \"assets/test/croctile/waterfallGuide18.gltf\")))",
    );
    try std.testing.expectEqual(@as(c_int, 33), j.janet_unwrap_integer(count));

    // A named node carries its extras table; access is keyword-keyed.
    const extras = try engine.eval(
        \\((fn [ns]
        \\    (first (filter |(not (nil? ($ :extras))) ns)))
        \\  (fbl.render/gltf-nodes (fbl.render/load-gltf "assets/test/croctile/waterfallGuide18.gltf")))
    );
    try std.testing.expect(j.janet_checktype(extras, j.JANET_TABLE) != 0);

    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.render/load-gltf \"examples/missing.gltf\")"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.render/gltf-nodes 999)"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.render/load-gltf)"));
}
