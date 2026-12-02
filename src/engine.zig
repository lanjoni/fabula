const std = @import("std");
// Generated with `zig translate-c vendor/janet/janet.h` (pinned janet 1.43.1).
const c = @import("janet_h.zig");

pub const ecs = @import("ecs.zig");
pub const input = @import("input.zig");
pub const camera = @import("camera.zig");

// Keep all engine-module decls (and their tests) compiled into the test
// build even when unreferenced.
test {
    std.testing.refAllDecls(@This());
}

pub const Error = error{ JanetInitFailed, EvalFailed };

pub const Engine = struct {
    env: [*c]c.JanetTable,

    pub fn boot() Error!Engine {
        if (c.janet_init() != 0) return error.JanetInitFailed;
        return .{ .env = c.janet_core_env(null) orelse return error.JanetInitFailed };
    }

    pub fn shutdown(self: Engine) void {
        _ = self;
        c.janet_deinit();
    }

    pub fn eval(self: Engine, source: []const u8) Error!c.Janet {
        var out: c.Janet = undefined;
        if (c.janet_dostring(self.env, source.ptr, "eval", &out) != 0) {
            return error.EvalFailed;
        }
        return out;
    }
};

pub const janet_version = c.JANET_VERSION;

test "boot evaluates expressions" {
    const engine = try Engine.boot();
    defer engine.shutdown();
    const result = try engine.eval("(+ 40 2)");
    try std.testing.expectEqual(@as(c_int, 42), c.janet_unwrap_integer(result));
}
