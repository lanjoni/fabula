// Shared host harness (docs/protocol.md "Host harness"): the only Zig a
// game writes is one host.run call. Owns window + present, device feeds
// (keys/buttons/axes -> fbl.input), the engine boot and the FABULA_*
// debug knobs (FABULA_SHOT, FABULA_MAXFPS). Scene updates, physics steps
// and script drawing hooks land with the engine loop sessions.
const std = @import("std");
const eng = @import("engine");
const rl = @import("raylib_h");

extern fn getenv(name: [*:0]const u8) ?[*:0]u8;
// raylib holds the 2D batch until EndDrawing flushes; the FABULA_SHOT
// gate needs the pixels on screen already.
extern fn rlDrawRenderBatchActive() void;

pub const Opts = struct {
    title: [:0]const u8,
    // Game script root: the game decides where its scripts live. Imports
    // resolve under it (module path template <scripts>/:all:.janet) and
    // main defaults to <scripts>/main.janet — no magic paths.
    scripts: []const u8 = "scripts",
    main: ?[]const u8 = null,
    // Engine-owned fbl.<ns> editor stubs (vendored engine files).
    fbl_lib: []const u8 = "scripts/lib",
    // Host hook after boot, before the main script evals: registers game
    // cfuns (Engine.define) against the game's own namespace.
    setup: ?*const fn (*eng.Engine) anyerror!void = null,
    width: c_int = 960,
    height: c_int = 600,
    clear_color: rl.Color = rl.SKYBLUE,
};

// FABULA_MAXFPS=<n> overrides the 60 fps cap; 0 uncaps (raylib target 0).
fn targetFps() c_int {
    const v = getenv("FABULA_MAXFPS") orelse return 60;
    return std.fmt.parseInt(c_int, std.mem.span(v), 10) catch 60;
}

const Shot = struct {
    frames: usize,
    path: [:0]const u8,
};

fn shotArgs() ?Shot {
    const v = getenv("FABULA_SHOT") orelse return null;
    const text = std.mem.span(v);
    const comma = std.mem.indexOfScalar(u8, text, ',') orelse return null;
    const frames = std.fmt.parseInt(usize, text[0..comma], 10) catch return null;
    return .{ .frames = frames, .path = text[comma + 1 ..] };
}

pub fn run(opts: Opts) !void {
    const shot = shotArgs();

    var e = try eng.Engine.boot(.{ .fbl_lib = opts.fbl_lib });
    defer e.shutdown();
    if (opts.setup) |setup| try setup(&e);

    // Imports resolve under the game's script root; main defaults there.
    var pbuf: [512]u8 = undefined;
    const path_insert = std.fmt.bufPrintZ(&pbuf, "(array/insert module/paths 0 [\"{s}/:all:.janet\" :source nil])", .{opts.scripts}) catch return error.OutOfMemory;
    _ = try e.eval(path_insert);
    var mbuf: [512]u8 = undefined;
    const main = opts.main orelse (std.fmt.bufPrint(&mbuf, "{s}/main.janet", .{opts.scripts}) catch return error.OutOfMemory);
    // Script errors print their value through the engine's eval path and
    // surface here as an error — never as a crash.
    _ = try e.evalFile(main);

    rl.InitWindow(opts.width, opts.height, opts.title.ptr);
    defer rl.CloseWindow();
    rl.SetTargetFPS(targetFps());

    // Device adapter state: held key/button codes and axis values, read
    // fresh every frame below.
    var held_keys: [384]u32 = undefined;
    var key_count: usize = 0;
    var held_buttons: [8]u32 = undefined;
    var button_count: usize = 0;
    var axes: [16]f32 = .{0} ** 16;

    var frames: usize = 0;
    while (!rl.WindowShouldClose()) {
        key_count = 0;
        for (0..held_keys.len) |code| {
            if (rl.IsKeyDown(@intCast(code))) {
                held_keys[key_count] = @intCast(code);
                key_count += 1;
            }
        }
        button_count = 0;
        for (0..held_buttons.len) |b| {
            if (rl.IsMouseButtonDown(@intCast(b))) {
                held_buttons[button_count] = @intCast(b);
                button_count += 1;
            }
        }
        if (rl.IsGamepadAvailable(0)) {
            const reported = rl.GetGamepadAxisCount(0);
            const n: usize = if (reported <= 0) 0 else @min(@as(usize, @intCast(reported)), axes.len);
            for (0..n) |i| {
                axes[i] = rl.GetGamepadAxisMovement(0, @intCast(i));
            }
        } else {
            @memset(&axes, 0);
        }
        e.input.poll(.{
            .keys = held_keys[0..key_count],
            .buttons = held_buttons[0..button_count],
            .axes = &axes,
        });

        e.render.beginFrame();

        rl.BeginDrawing();
        defer rl.EndDrawing();
        rl.ClearBackground(opts.clear_color);

        // Engine auto-draw of :mesh entities and fbl.draw batches arrive
        // with later sessions; nothing renders yet.

        e.render.endFrame(@intCast(@max(0, rl.GetFPS())));

        // Protocol: just-pressed flags clear at end of frame, after the
        // update callbacks.
        e.input.endFrame();

        frames += 1;
        if (shot) |s| {
            if (frames >= s.frames) {
                rlDrawRenderBatchActive();
                rl.TakeScreenshot(s.path.ptr);
                break;
            }
        }
    }
}
