const std = @import("std");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");
const ui = @import("ui.zig");

// The fbl.render font and texture cfuns (docs/protocol.md render/).
// Handles cross to the host loading hooks; drawing goes through the
// fbl.draw queue.

var registered: ?*ui.State = null;

pub fn register(env: [*c]j.JanetTable, s: *ui.State) fbl.Error!void {
    registered = s;
    const mod = try fbl.module(env, "render");
    j.janet_def(mod, "load-font!", j.janet_wrap_cfunction(&cfunLoadFont), "(fbl.render/load-font! path size)\n\nLoad a TTF font at a base pixel size and return a font handle. Use the handle with fbl.draw/text! and fbl.draw/text-size. Release it with fbl.render/unload-font!.");
    j.janet_def(mod, "unload-font!", j.janet_wrap_cfunction(&cfunUnloadFont), "(fbl.render/unload-font! handle)\n\nRelease a font handle.");
    j.janet_def(mod, "load-texture!", j.janet_wrap_cfunction(&cfunLoadTexture), "(fbl.render/load-texture! path)\n\nLoad an image file as a texture and return a texture handle. Use it with fbl.draw/texture! and fbl.draw/sprite!. Release it with fbl.render/unload-texture!.");
    j.janet_def(mod, "unload-texture!", j.janet_wrap_cfunction(&cfunUnloadTexture), "(fbl.render/unload-texture! handle)\n\nRelease a texture handle.");
    j.janet_def(mod, "texture-size", j.janet_wrap_cfunction(&cfunTextureSize), "(fbl.render/texture-size handle)\n\nReturn a texture handle's pixel size as [w h].");
    j.janet_def(mod, "set-ui-scale!", j.janet_wrap_cfunction(&cfunSetUiScale), "(fbl.render/set-ui-scale! scale)\n\nSet the overlay UI scale (default 1, range 0.25 to 8). 2D fbl.draw calls queued after this call use UI units multiplied by the scale: positions, sizes, radii, line widths, font sizes, spacing, wrap widths, texture destination sizes, and rotation origins. 3D draws, camera projection, pointer input, and render resolution stay in viewport pixels.");
    j.janet_def(mod, "ui-scale", j.janet_wrap_cfunction(&cfunUiScale), "(fbl.render/ui-scale) -> n\n\nReturn the current overlay UI scale (default 1).");
    try fbl.merge(env, "render");
}

pub fn clearRegistered(s: *ui.State) void {
    if (registered == s) registered = null;
}

var msg_buf: [256]u8 = undefined;

fn state() *ui.State {
    return registered orelse j.janet_panic("ui state not initialized");
}

fn cfunLoadFont(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const st = state();
    const path = pathOf(argv[0], "load-font!");
    if (j.janet_checktype(argv[1], j.JANET_NUMBER) == 0)
        j.janet_panic("fbl.render/load-font!: size must be a number");
    const raw = j.janet_unwrap_number(argv[1]);
    if (!(raw >= 1 and raw <= 512 and @floor(raw) == raw))
        j.janet_panic("fbl.render/load-font!: size must be an integer in 1..512");
    const handle = st.loadFont(path, @floatCast(raw)) catch |err| switch (err) {
        error.UiUnavailable => j.janet_panic("fbl.render/load-font!: UI system unavailable"),
        error.InvalidArg => j.janet_panic("fbl.render/load-font!: invalid font size"),
        error.LoadFailed => {
            const msg = std.mem.printSentinel(&msg_buf, "fbl.render/load-font!: cannot load {s}", .{path}, 0) catch
                "fbl.render/load-font!: cannot load font";
            j.janet_panic(msg.ptr);
        },
        error.OutOfMemory => j.janet_panic("fbl.render/load-font!: out of memory"),
    };
    return j.janet_wrap_integer(@intCast(handle));
}

fn cfunUnloadFont(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const handle = idOf(argv[0], "unload-font!");
    state().unloadFont(handle) catch |err| opFail(err, "unload-font!");
    return j.janet_wrap_nil();
}

fn cfunLoadTexture(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = state();
    const path = pathOf(argv[0], "load-texture!");
    const handle = st.loadTexture(path) catch |err| switch (err) {
        error.UiUnavailable => j.janet_panic("fbl.render/load-texture!: UI system unavailable"),
        error.InvalidArg => j.janet_panic("fbl.render/load-texture!: invalid texture"),
        error.LoadFailed => {
            const msg = std.mem.printSentinel(&msg_buf, "fbl.render/load-texture!: cannot load {s}", .{path}, 0) catch
                "fbl.render/load-texture!: cannot load texture";
            j.janet_panic(msg.ptr);
        },
        error.OutOfMemory => j.janet_panic("fbl.render/load-texture!: out of memory"),
    };
    return j.janet_wrap_integer(@intCast(handle));
}

fn cfunUnloadTexture(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const handle = idOf(argv[0], "unload-texture!");
    state().unloadTexture(handle) catch |err| opFail(err, "unload-texture!");
    return j.janet_wrap_nil();
}

fn cfunTextureSize(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const handle = idOf(argv[0], "texture-size");
    const size = state().textureSize(handle) orelse
        j.janet_panic("fbl.render/texture-size: unknown texture handle");
    const tuple = j.janet_tuple_begin(2);
    tuple[0] = j.janet_wrap_number(size[0]);
    tuple[1] = j.janet_wrap_number(size[1]);
    return j.janet_wrap_tuple(j.janet_tuple_end(tuple));
}

fn cfunSetUiScale(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    if (j.janet_checktype(argv[0], j.JANET_NUMBER) == 0)
        j.janet_panic("fbl.render/set-ui-scale!: scale must be a number");
    const raw = j.janet_unwrap_number(argv[0]);
    if (!std.math.isFinite(raw) or raw < ui.min_ui_scale or raw > ui.max_ui_scale)
        j.janet_panic("fbl.render/set-ui-scale!: scale must be finite and in 0.25..8");
    if (!state().setScale(@floatCast(raw)))
        j.janet_panic("fbl.render/set-ui-scale!: scale must be finite and in 0.25..8");
    return j.janet_wrap_nil();
}

fn cfunUiScale(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    _ = argc;
    _ = argv;
    return j.janet_wrap_number(state().scale());
}

fn idOf(v: j.Janet, fname: []const u8) u32 {
    if (j.janet_checktype(v, j.JANET_NUMBER) == 0)
        fbl.panicFmt(&msg_buf, "fbl.render/{s} expects a handle", .{fname});
    const n = j.janet_unwrap_number(v);
    if (!(n >= 1 and @floor(n) == n and n <= std.math.maxInt(u32)))
        fbl.panicFmt(&msg_buf, "fbl.render/{s}: unknown handle", .{fname});
    return @intFromFloat(n);
}

fn opFail(err: ui.OpError, fname: []const u8) noreturn {
    switch (err) {
        error.UiUnavailable => fbl.panicFmt(&msg_buf, "fbl.render/{s}: UI system unavailable", .{fname}),
        error.UnknownHandle => fbl.panicFmt(&msg_buf, "fbl.render/{s}: unknown handle", .{fname}),
        error.InvalidArg => fbl.panicFmt(&msg_buf, "fbl.render/{s}: invalid argument", .{fname}),
        error.OutOfMemory => fbl.panicFmt(&msg_buf, "fbl.render/{s}: out of memory", .{fname}),
    }
}

fn pathOf(v: j.Janet, fname: []const u8) [:0]const u8 {
    if (j.janet_checktype(v, j.JANET_STRING) == 0 and j.janet_checktype(v, j.JANET_SYMBOL) == 0)
        fbl.panicFmt(&msg_buf, "fbl.render/{s}: expected an asset path", .{fname});
    const path = j.janet_getstring(&v, 0);
    const bytes = path[0..@intCast(j.janet_string_head(path).*.length)];
    if (bytes.len == 0 or std.mem.indexOfScalar(u8, bytes, 0) != null)
        fbl.panicFmt(&msg_buf, "fbl.render/{s}: expected a nonempty asset path", .{fname});
    return path[0..bytes.len :0];
}

// --- tests ---

const testing = std.testing;

test "render ui cfuns load fonts and textures through host hooks" {
    var stub = ui.TestHooks{};
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    engine.ui.setHooks(stub.hooks());

    try testing.expectError(error.EvalFailed, engine.eval("(fbl.render/load-font! :bad 16)"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.render/load-font! \"fonts/demo.ttf\" 0)"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.render/load-font! \"fonts/demo.ttf\" 16.5)"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.render/load-font! \"fonts/demo.ttf\" 513)"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.render/load-font! \"missing.ttf\" 16)"));

    const f = try engine.eval("(fbl.render/load-font! \"fonts/demo.ttf\" 24)");
    try testing.expectEqual(@as(c_int, 1), j.janet_unwrap_integer(f));
    try testing.expectEqual(@as(f32, 24), stub.loaded_font_size);
    const t = try engine.eval("(fbl.render/load-texture! \"sprites/sheet.png\")");
    try testing.expectEqual(@as(c_int, 2), j.janet_unwrap_integer(t));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.render/load-texture! \"missing.png\")"));
    try testing.expect(try engine.evalBoolean("(= (fbl.render/texture-size 2) [64 32])"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.render/texture-size 1)"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.render/texture-size 99)"));

    _ = try engine.eval("(fbl.render/unload-font! 1)");
    try testing.expectEqual(@as(?u32, 1), stub.unloaded_font);
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.render/unload-font! 1)"));
    _ = try engine.eval("(fbl.render/unload-texture! 2)");
    try testing.expectEqual(@as(?u32, 2), stub.unloaded_texture);
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.render/unload-texture! 2)"));
}
