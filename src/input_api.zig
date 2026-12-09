const std = @import("std");
const input = @import("input.zig");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");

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
            "Install the action bindings. Actions are keywords. Game codes are raw device codes (raylib key/mouse-button numbers, gamepad axis indices). Gamepad button and axis maps must be configured together or the config is rejected; one code may not bind two actions. Re-configuring replaces all previous bindings.",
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
            "invalid input config: :button->action and :axis-index->action must be configured together, and a code may not bind two actions",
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
    const msg = std.fmt.bufPrintZ(&buf, "{s}: unknown action :{s}", .{ fname, name }) catch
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
