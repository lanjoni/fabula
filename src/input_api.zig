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
    j.janet_def(
        mod,
        "configure",
        j.janet_wrap_cfunction(&cfunConfigure),
        "(fbl.input/configure {:key->action {code :action} ... :button->action {...} :axis-index->action {...}})\n\n" ++
            "Install the action bindings. Actions are keywords. Game codes are raw device codes (raylib key/mouse-button numbers, gamepad axis indices). Gamepad button and axis maps must be configured together or the config is rejected; one code may not bind two actions. Re-configuring replaces all previous bindings.",
    );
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
    const cfg = asStruct(argv[0]) orelse
        j.janet_panic("fbl.input/configure expects a table or struct");

    var keys = std.ArrayListUnmanaged(input.KeyBind).empty;
    var buttons = std.ArrayListUnmanaged(input.ButtonBind).empty;
    var axes = std.ArrayListUnmanaged(input.AxisBind).empty;
    defer keys.deinit(fbl.allocator);
    defer buttons.deinit(fbl.allocator);
    defer axes.deinit(fbl.allocator);

    readMap(cfg, "key->action", st, .key, &keys) catch |err| bindErr(err);
    readMap(cfg, "button->action", st, .button, &buttons) catch |err| bindErr(err);
    readMap(cfg, "axis-index->action", st, .axis, &axes) catch |err| bindErr(err);

    st.resetBindings();
    st.bind(&.{
        .keys = keys.items,
        .buttons = buttons.items,
        .axes = axes.items,
    }) catch |err| switch (err) {
        error.HalfConfiguredGamepad => j.janet_panic(
            "invalid input config: :button->action and :axis-index->action must be configured together, and a code may not bind two actions",
        ),
        error.OutOfMemory => j.janet_panic("out of memory configuring input"),
    };
    return j.janet_wrap_nil();
}

// Note: janet_panic is noreturn via longjmp, so pending defer-freeing of
// the binding lists above is skipped on the error path. Config errors are
// small and rare; the memory is bounded by the invalid config size.
fn bindErr(err: anyerror) noreturn {
    switch (err) {
        error.OutOfMemory => j.janet_panic("out of memory reading input config"),
        else => unreachable,
    }
}

fn readMap(
    cfg: j.JanetStruct,
    field_name: [*:0]const u8,
    st: *input.State,
    comptime kind: ConfigKey,
    out: anytype,
) !void {
    const field = j.janet_struct_get(cfg, j.janet_ckeywordv(field_name));
    if (j.janet_checktype(field, j.JANET_NIL) != 0) return;
    const entries = asStruct(field) orelse
        j.janet_panicf("fbl.input/configure: :%s must be a table or struct", field_name);
    if (entries == null) return;
    // Struct/table KV arrays contain empty slots; walk with janet_next.
    var key = j.janet_wrap_nil();
    while (true) {
        key = j.janet_next(j.janet_wrap_struct(entries), key);
        if (j.janet_checktype(key, j.JANET_NIL) != 0) break;
        const kv_key = key;
        const value = j.janet_get(j.janet_wrap_struct(entries), kv_key);
        const code = codeOf(kv_key) orelse j.janet_panic("fbl.input/configure: binding keys must be numbers");
        const action = try actionFor(st, value);
        switch (kind) {
            .key => try out.append(fbl.allocator, .{ .key = code, .action = action }),
            .button => try out.append(fbl.allocator, .{ .button = code, .action = action }),
            .axis => try out.append(fbl.allocator, .{ .axis = code, .action = action }),
        }
    }
}

const ConfigKey = enum { key, button, axis };

// {:map ...} literals are structs; table arguments work too.
fn asStruct(v: j.Janet) ?j.JanetStruct {
    if (j.janet_checktype(v, j.JANET_TABLE) != 0)
        return j.janet_table_to_struct(j.janet_unwrap_table(v));
    if (j.janet_checktype(v, j.JANET_STRUCT) != 0)
        return j.janet_unwrap_struct(v);
    return null;
}

fn actionFor(st: *input.State, v: j.Janet) !input.Action {
    const name = readName(v) orelse j.janet_panic("fbl.input/configure: action values must be keywords or symbols");
    return st.action(name) catch error.OutOfMemory;
}

// Keyword/symbol bytes; stored data has no leading ':' (normalized in
// input.State.action).
fn readName(v: j.Janet) ?[]const u8 {
    var ptr: [*c]const u8 = null;
    if (j.janet_checktype(v, j.JANET_KEYWORD) != 0) {
        ptr = j.janet_unwrap_keyword(v);
    } else if (j.janet_checktype(v, j.JANET_SYMBOL) != 0) {
        ptr = j.janet_unwrap_symbol(v);
    } else {
        return null;
    }
    const head = j.janet_string_head(ptr);
    return ptr[0..@intCast(head.*.length)];
}

fn codeOf(v: j.Janet) ?u32 {
    if (j.janet_checktype(v, j.JANET_NUMBER) == 0) return null;
    const n = j.janet_unwrap_number(v);
    if (!(n >= 0 and n < 100000 and @floor(n) == n)) return null;
    return @intFromFloat(n);
}

fn actionArg(st: *input.State, v: j.Janet, fname: [*:0]const u8) input.Action {
    const name = readName(v) orelse j.janet_panicf("fbl.input/%s expects an action keyword", fname);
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
