const std = @import("std");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");

// Raylib keyboard and mouse button codes for fbl.input/configure!
// (docs/protocol.md). Values mirror raylib 6.2's KeyboardKey and
// MouseButton enums so scripts never hardcode numeric input codes.

pub const Entry = struct {
    name: [:0]const u8,
    code: u16,
};

pub const entries = [_]Entry{
    .{ .name = "null", .code = 0 },
    .{ .name = "apostrophe", .code = 39 },
    .{ .name = "comma", .code = 44 },
    .{ .name = "minus", .code = 45 },
    .{ .name = "period", .code = 46 },
    .{ .name = "slash", .code = 47 },
    .{ .name = "zero", .code = 48 },
    .{ .name = "one", .code = 49 },
    .{ .name = "two", .code = 50 },
    .{ .name = "three", .code = 51 },
    .{ .name = "four", .code = 52 },
    .{ .name = "five", .code = 53 },
    .{ .name = "six", .code = 54 },
    .{ .name = "seven", .code = 55 },
    .{ .name = "eight", .code = 56 },
    .{ .name = "nine", .code = 57 },
    .{ .name = "semicolon", .code = 59 },
    .{ .name = "equal", .code = 61 },
    .{ .name = "a", .code = 65 },
    .{ .name = "b", .code = 66 },
    .{ .name = "c", .code = 67 },
    .{ .name = "d", .code = 68 },
    .{ .name = "e", .code = 69 },
    .{ .name = "f", .code = 70 },
    .{ .name = "g", .code = 71 },
    .{ .name = "h", .code = 72 },
    .{ .name = "i", .code = 73 },
    .{ .name = "j", .code = 74 },
    .{ .name = "k", .code = 75 },
    .{ .name = "l", .code = 76 },
    .{ .name = "m", .code = 77 },
    .{ .name = "n", .code = 78 },
    .{ .name = "o", .code = 79 },
    .{ .name = "p", .code = 80 },
    .{ .name = "q", .code = 81 },
    .{ .name = "r", .code = 82 },
    .{ .name = "s", .code = 83 },
    .{ .name = "t", .code = 84 },
    .{ .name = "u", .code = 85 },
    .{ .name = "v", .code = 86 },
    .{ .name = "w", .code = 87 },
    .{ .name = "x", .code = 88 },
    .{ .name = "y", .code = 89 },
    .{ .name = "z", .code = 90 },
    .{ .name = "left-bracket", .code = 91 },
    .{ .name = "backslash", .code = 92 },
    .{ .name = "right-bracket", .code = 93 },
    .{ .name = "grave", .code = 96 },
    .{ .name = "space", .code = 32 },
    .{ .name = "escape", .code = 256 },
    .{ .name = "enter", .code = 257 },
    .{ .name = "tab", .code = 258 },
    .{ .name = "backspace", .code = 259 },
    .{ .name = "insert", .code = 260 },
    .{ .name = "delete", .code = 261 },
    .{ .name = "right", .code = 262 },
    .{ .name = "left", .code = 263 },
    .{ .name = "down", .code = 264 },
    .{ .name = "up", .code = 265 },
    .{ .name = "page-up", .code = 266 },
    .{ .name = "page-down", .code = 267 },
    .{ .name = "home", .code = 268 },
    .{ .name = "end", .code = 269 },
    .{ .name = "caps-lock", .code = 280 },
    .{ .name = "scroll-lock", .code = 281 },
    .{ .name = "num-lock", .code = 282 },
    .{ .name = "print-screen", .code = 283 },
    .{ .name = "pause", .code = 284 },
    .{ .name = "f1", .code = 290 },
    .{ .name = "f2", .code = 291 },
    .{ .name = "f3", .code = 292 },
    .{ .name = "f4", .code = 293 },
    .{ .name = "f5", .code = 294 },
    .{ .name = "f6", .code = 295 },
    .{ .name = "f7", .code = 296 },
    .{ .name = "f8", .code = 297 },
    .{ .name = "f9", .code = 298 },
    .{ .name = "f10", .code = 299 },
    .{ .name = "f11", .code = 300 },
    .{ .name = "f12", .code = 301 },
    .{ .name = "left-shift", .code = 340 },
    .{ .name = "left-control", .code = 341 },
    .{ .name = "left-alt", .code = 342 },
    .{ .name = "left-super", .code = 343 },
    .{ .name = "right-shift", .code = 344 },
    .{ .name = "right-control", .code = 345 },
    .{ .name = "right-alt", .code = 346 },
    .{ .name = "right-super", .code = 347 },
    .{ .name = "kb-menu", .code = 348 },
    .{ .name = "kp-0", .code = 320 },
    .{ .name = "kp-1", .code = 321 },
    .{ .name = "kp-2", .code = 322 },
    .{ .name = "kp-3", .code = 323 },
    .{ .name = "kp-4", .code = 324 },
    .{ .name = "kp-5", .code = 325 },
    .{ .name = "kp-6", .code = 326 },
    .{ .name = "kp-7", .code = 327 },
    .{ .name = "kp-8", .code = 328 },
    .{ .name = "kp-9", .code = 329 },
    .{ .name = "kp-decimal", .code = 330 },
    .{ .name = "kp-divide", .code = 331 },
    .{ .name = "kp-multiply", .code = 332 },
    .{ .name = "kp-subtract", .code = 333 },
    .{ .name = "kp-add", .code = 334 },
    .{ .name = "kp-enter", .code = 335 },
    .{ .name = "kp-equal", .code = 336 },
    .{ .name = "back", .code = 4 },
    .{ .name = "menu", .code = 5 },
    .{ .name = "volume-up", .code = 24 },
    .{ .name = "volume-down", .code = 25 },
    .{ .name = "mouse-left", .code = 0 },
    .{ .name = "mouse-right", .code = 1 },
    .{ .name = "mouse-middle", .code = 2 },
    .{ .name = "mouse-side", .code = 3 },
    .{ .name = "mouse-extra", .code = 4 },
    .{ .name = "mouse-forward", .code = 5 },
    .{ .name = "mouse-back", .code = 6 },
};

pub fn register(env: [*c]j.JanetTable) fbl.Error!void {
    const mod = try fbl.module(env, "keys");
    for (entries) |entry| {
        j.janet_def(mod, entry.name.ptr, j.janet_wrap_integer(entry.code), null);
    }
    // Re-merge so the merged prefix bindings see the constants just bound.
    try fbl.merge(env, "keys");
}

// --- tests ---

const testing = std.testing;

test "keys constants mirror raylib key and mouse codes" {
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    try testing.expect(try engine.evalBoolean("(= fbl.keys/a 65)"));
    try testing.expect(try engine.evalBoolean("(= fbl.keys/space 32)"));
    try testing.expect(try engine.evalBoolean("(= fbl.keys/escape 256)"));
    try testing.expect(try engine.evalBoolean("(= fbl.keys/left-shift 340)"));
    try testing.expect(try engine.evalBoolean("(= fbl.keys/f12 301)"));
    try testing.expect(try engine.evalBoolean("(= fbl.keys/mouse-left 0)"));
    try testing.expect(try engine.evalBoolean("(= fbl.keys/mouse-right 1)"));

    _ = try engine.eval("(fbl.input/configure! {:key->action {fbl.keys/w :forward fbl.keys/escape :quit}})");
    engine.input.poll(.{ .keys = &.{87} });
    try testing.expect(try engine.evalBoolean("(fbl.input/pressed? :forward)"));
    try testing.expect(try engine.evalBoolean("(not (fbl.input/pressed? :quit))"));
}
