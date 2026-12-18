const std = @import("std");
const input = @import("input.zig");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");
const jz = @import("jz.zig");

// The fbl.input/ cfuns (docs/protocol.md). The engine owns one input
// State per booted environment; cfuns reach it through this module handle.
// Scripts only see the registered Janet functions.

var registered: ?*input.State = null;

pub fn register(env: [*c]j.JanetTable, s: *input.State) fbl.Error!void {
    registered = s;
    const mod = try fbl.module(env, "input");
    const configure_fn = j.janet_wrap_cfunction(&cfunConfigure);
    j.janet_def(
        mod,
        "configure!",
        configure_fn,
        "(fbl.input/configure! {:key->action {code :action} ... :button->action {...} :axis-index->action {...}})\n\n" ++
            "Install action bindings. Actions are keywords. Keys, mouse buttons, and gamepad axes use raylib codes. Add 256 to a raylib gamepad button code. Mouse buttons can be configured on their own. Gamepad mappings require both button and axis maps. Re-configuring replaces the previous bindings.",
    );
    j.janet_def(mod, "configure", configure_fn, "(fbl.input/configure bindings)\n\nCompatibility alias for fbl.input/configure!.");
    j.janet_def(
        mod,
        "pressed?",
        j.janet_wrap_cfunction(&cfunPressed),
        "(fbl.input/pressed? action)\n\nTrue while any source of the action is currently held.",
    );
    j.janet_def(
        mod,
        "just-pressed?",
        j.janet_wrap_cfunction(&cfunJustPressed),
        "(fbl.input/just-pressed? action)\n\nTrue on the frame the action first became held. Flags clear at the end of the frame.",
    );
    j.janet_def(
        mod,
        "pointer-pos",
        j.janet_wrap_cfunction(&cfunPointerPos),
        "(fbl.input/pointer-pos) -> [x y] or nil\n\nCurrent pointer position in viewport pixels, or nil when the pointer is outside the viewport.",
    );
    j.janet_def(mod, "pointer-delta", j.janet_wrap_cfunction(jz.cfun("pointer-delta", pointerDelta)), "(fbl.input/pointer-delta)\n\nReturn pointer movement [dx dy] in pixels since the last update.");
    j.janet_def(mod, "axis", j.janet_wrap_cfunction(jz.cfun("axis", axis)), "(fbl.input/axis action)\n\nReturn the strongest signed gamepad axis value bound to an action, from -1 to 1.");
    j.janet_def(mod, "pointer-captured?", j.janet_wrap_cfunction(jz.cfun("pointer-captured?", pointerCaptured)), "(fbl.input/pointer-captured?)\n\nReturn true while the window has captured the pointer.");
    j.janet_def(mod, "set-pointer-capture!", j.janet_wrap_cfunction(jz.cfun("set-pointer-capture!", setPointerCapture)), "(fbl.input/set-pointer-capture! enabled?)\n\nRequest or release relative pointer capture. In the browser, click the canvas to capture the pointer.");
    j.janet_def(mod, "chars", j.janet_wrap_cfunction(jz.cfun("chars", chars)), "(fbl.input/chars) -> string\n\nUTF-8 text entered this frame for menus and text fields. Empty when nothing was typed. Flags clear at the end of the frame like just-pressed.");
    // Re-merge so the merged prefix bindings see the cfuns just bound.
    try fbl.merge(env, "input");
}

pub fn clearRegistered(s: *input.State) void {
    if (registered == s) registered = null;
}

fn cfunConfigure(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = registered orelse j.janet_panic("input state not initialized");
    if (!fbl.isMap(argv[0]))
        j.janet_panic("fbl.input/configure! expects a table or struct");
    configure(st, argv[0]) catch |err| switch (err) {
        error.InvalidMap => j.janet_panic("fbl.input/configure!: binding maps must be tables or structs"),
        error.InvalidCode => j.janet_panic("fbl.input/configure!: binding keys must be integer device codes"),
        error.InvalidAction => j.janet_panic("fbl.input/configure!: action values must be keywords or symbols"),
        error.HalfConfiguredGamepad => j.janet_panic(
            "invalid input config: gamepad mappings require button and axis maps, and a code may not bind two actions",
        ),
        error.OutOfMemory => j.janet_panic("out of memory configuring input"),
    };
    return j.janet_wrap_nil();
}

const ConfigError = input.Config.Error || error{ InvalidMap, InvalidCode, InvalidAction };

fn configure(st: *input.State, cfg: j.Janet) ConfigError!void {
    const action_count = st.names.count();
    errdefer st.truncateActions(action_count);
    var keys = std.ArrayListUnmanaged(input.KeyBind).empty;
    var buttons = std.ArrayListUnmanaged(input.ButtonBind).empty;
    var axes = std.ArrayListUnmanaged(input.AxisBind).empty;
    defer keys.deinit(st.allocator);
    defer buttons.deinit(st.allocator);
    defer axes.deinit(st.allocator);

    try readMap(cfg, "key->action", st, .key, &keys);
    try readMap(cfg, "button->action", st, .button, &buttons);
    try readMap(cfg, "axis-index->action", st, .axis, &axes);

    try st.replaceBindings(&.{
        .keys = keys.items,
        .buttons = buttons.items,
        .axes = axes.items,
    });
}

fn readMap(
    cfg: j.Janet,
    field_name: [*:0]const u8,
    st: *input.State,
    comptime kind: ConfigKey,
    out: anytype,
) ConfigError!void {
    const field = j.janet_get(cfg, j.janet_ckeywordv(field_name));
    if (j.janet_checktype(field, j.JANET_NIL) != 0) return;
    if (!fbl.isMap(field)) return error.InvalidMap;
    var key = j.janet_wrap_nil();
    while (true) {
        key = j.janet_next(field, key);
        if (j.janet_checktype(key, j.JANET_NIL) != 0) break;
        const code = codeOf(key) orelse return error.InvalidCode;
        const name = fbl.valueName(j.janet_get(field, key)) orelse return error.InvalidAction;
        const action = try st.action(name);
        switch (kind) {
            .key => try out.append(st.allocator, .{ .key = code, .action = action }),
            .button => try out.append(st.allocator, .{ .button = code, .action = action }),
            .axis => try out.append(st.allocator, .{ .axis = code, .action = action }),
        }
    }
}

const ConfigKey = enum { key, button, axis };

fn codeOf(v: j.Janet) ?u32 {
    if (j.janet_checktype(v, j.JANET_NUMBER) == 0) return null;
    const n = j.janet_unwrap_number(v);
    if (!(n >= 0 and n < 100000 and @floor(n) == n)) return null;
    return @intFromFloat(n);
}

fn actionArg(st: *input.State, v: j.Janet, fname: [*:0]const u8) input.Action {
    const name = fbl.valueName(v) orelse j.janet_panicf("fbl.input/%s expects an action keyword", fname);
    if (st.lookup(name)) |a| return a;
    var buf: [128]u8 = undefined;
    const msg = std.mem.printSentinel(&buf, "{s}: unknown action :{s}", .{ fname, name }, 0) catch
        "unknown input action";
    j.janet_panic(msg.ptr);
}

fn cfunPressed(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = registered orelse j.janet_panic("input state not initialized");
    const a = actionArg(st, argv[0], "pressed?");
    return j.janet_wrap_boolean(@intFromBool(st.held(a)));
}

fn cfunJustPressed(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = registered orelse j.janet_panic("input state not initialized");
    const a = actionArg(st, argv[0], "just-pressed?");
    return j.janet_wrap_boolean(@intFromBool(st.justPressed(a)));
}

fn cfunPointerPos(argc: i32, _: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 0);
    const st = registered orelse j.janet_panic("input state not initialized");
    return tuple2(st.pointer_pos orelse return j.janet_wrap_nil());
}

fn pointerDelta() j.Janet {
    return tuple2(registered.?.pointer_delta);
}

fn axis(action: j.Janet) f64 {
    const st = registered.?;
    return st.axis(actionArg(st, action, "fbl.input/axis"));
}

fn pointerCaptured() bool {
    return registered.?.pointer_captured;
}

fn chars() j.Janet {
    const st = registered.?;
    var buf: [64 * 4]u8 = undefined;
    var n: usize = 0;
    for (st.chars()) |cp| {
        n += encodeUtf8(cp, buf[n..]);
    }
    return j.janet_wrap_string(j.janet_string(&buf, @intCast(n)));
}

fn encodeUtf8(cp: u32, out: []u8) usize {
    if (cp < 0x80) {
        out[0] = @intCast(cp);
        return 1;
    }
    if (cp < 0x800) {
        out[0] = @intCast(0xC0 | (cp >> 6));
        out[1] = @intCast(0x80 | (cp & 0x3F));
        return 2;
    }
    if (cp < 0x10000) {
        out[0] = @intCast(0xE0 | (cp >> 12));
        out[1] = @intCast(0x80 | ((cp >> 6) & 0x3F));
        out[2] = @intCast(0x80 | (cp & 0x3F));
        return 3;
    }
    out[0] = @intCast(0xF0 | (cp >> 18));
    out[1] = @intCast(0x80 | ((cp >> 12) & 0x3F));
    out[2] = @intCast(0x80 | ((cp >> 6) & 0x3F));
    out[3] = @intCast(0x80 | (cp & 0x3F));
    return 4;
}

fn setPointerCapture(enabled: bool) void {
    registered.?.capture_requested = enabled;
}

fn tuple2(pos: [2]f32) j.Janet {
    const tuple = j.janet_tuple_begin(2);
    for (pos, 0..) |coordinate, i| tuple[i] = j.janet_wrap_number(coordinate);
    return j.janet_wrap_tuple(j.janet_tuple_end(tuple));
}

test "pointer cfun returns viewport coordinates only while present" {
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    try std.testing.expect(try engine.evalBoolean("(nil? (fbl.input/pointer-pos))"));
    engine.input.poll(.{ .keys = &.{}, .pointer_pos = .{ 12.5, 34 } });
    try std.testing.expect(try engine.evalBoolean(
        "(let [[x y] (fbl.input/pointer-pos)] (and (= x 12.5) (= y 34)))",
    ));
    engine.input.poll(.{ .keys = &.{} });
    try std.testing.expect(try engine.evalBoolean("(nil? (fbl.input/pointer-pos))"));
}

test "relative pointer capture and signed axes reach Janet" {
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    _ = try engine.eval("(fbl.input/configure! {:button->action {271 :start} :axis-index->action {0 :strafe}})");
    _ = try engine.eval("(fbl.input/set-pointer-capture! true)");
    try std.testing.expect(engine.input.capture_requested);
    try std.testing.expect(try engine.evalBoolean("(not (fbl.input/pointer-captured?))"));
    engine.input.poll(.{ .keys = &.{}, .axes = &.{-0.75}, .pointer_delta = .{ 12, -3 }, .pointer_captured = true });
    try std.testing.expect(try engine.evalBoolean(
        \\(let [[dx dy] (fbl.input/pointer-delta)]
        \\  (and (fbl.input/pointer-captured?) (= dx 12) (= dy -3)
        \\       (= -0.75 (fbl.input/axis :strafe)) (not (fbl.input/pressed? :strafe))))
    ));
    engine.input.poll(.{ .keys = &.{} });
    try std.testing.expect(try engine.evalBoolean("(= 0 (fbl.input/axis :strafe))"));
}

test "chars cfun returns typed UTF-8 text and clears at end of frame" {
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    engine.input.poll(.{ .keys = &.{} });
    try std.testing.expect(try engine.evalBoolean("(= \"\" (fbl.input/chars))"));
    engine.input.poll(.{ .keys = &.{}, .chars = &.{ 72, 105, 0xE9 } });
    try std.testing.expect(try engine.evalBoolean("(= \"Hi\xC3\xA9\" (fbl.input/chars))"));
    engine.input.endFrame();
    try std.testing.expect(try engine.evalBoolean("(= \"\" (fbl.input/chars))"));
    // Invalid codepoints from a device feed are dropped.
    engine.input.poll(.{ .keys = &.{}, .chars = &.{ 0, 0xD800, 0x110000, 65 } });
    try std.testing.expect(try engine.evalBoolean("(= \"A\" (fbl.input/chars))"));
}
