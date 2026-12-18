const std = @import("std");

// Action-based input, engine side of the protocol's input/ namespace.
//
// Apps query actions, never raw keys: key/button/axis bindings are data
// configured once. The pure logic here is target-independent; a tiny
// adapter (in the app) maps raylib's per-frame raw state into a Poll and
// calls endFrame() after the game update callbacks.
//
// Convention from docs/protocol.md: gamepad bindings are optional, but
// button and axis maps are required together or the config is invalid.

pub const Action = u16;
pub const gamepad_button_base: u32 = 256;

pub const KeyBind = struct { key: u32, action: Action };
pub const ButtonBind = struct { button: u32, action: Action };
pub const AxisBind = struct { axis: u32, action: Action };

pub const Config = struct {
    keys: []const KeyBind = &.{},
    buttons: []const ButtonBind = &.{},
    axes: []const AxisBind = &.{},

    pub const Error = error{ HalfConfiguredGamepad, OutOfMemory };

    // Gamepad maps required together or neither; also rejects duplicate
    // bindings of a single key/button/axis to two actions.
    pub fn validate(self: *const Config) Error!void {
        const has_axes = self.axes.len > 0;
        if (has_axes and self.buttons.len == 0) return error.HalfConfiguredGamepad;
        for (self.keys, 0..) |a, i| {
            for (self.keys[i + 1 ..]) |b| {
                if (a.key == b.key and a.action != b.action) return error.HalfConfiguredGamepad;
            }
        }
        for (self.buttons, 0..) |a, i| {
            if (!has_axes and a.button >= gamepad_button_base) return error.HalfConfiguredGamepad;
            for (self.buttons[i + 1 ..]) |b| {
                if (a.button == b.button and a.action != b.action) return error.HalfConfiguredGamepad;
            }
        }
        for (self.axes, 0..) |a, i| {
            for (self.axes[i + 1 ..]) |b| {
                if (a.axis == b.axis and a.action != b.action) return error.HalfConfiguredGamepad;
            }
        }
    }
};

pub const State = struct {
    allocator: std.mem.Allocator,

    names: std.StringArrayHashMapUnmanaged(void) = .empty,
    key_to_action: std.AutoHashMapUnmanaged(u32, Action) = .empty,
    button_to_action: std.AutoHashMapUnmanaged(u32, Action) = .empty,
    axis_to_action: std.AutoHashMapUnmanaged(u32, Action) = .empty,

    // Dense per-action state; index == Action value.
    held_flags: []bool = &.{},
    desired: []bool = &.{},
    just_pressed: []bool = &.{},
    axis_values: []f32 = &.{},
    pointer_pos: ?[2]f32 = null,
    pointer_delta: [2]f32 = .{ 0, 0 },
    capture_requested: bool = false,
    pointer_captured: bool = false,
    chars_buf: [64]u32 = undefined,
    char_count: usize = 0,

    pub fn init(allocator: std.mem.Allocator) State {
        return .{ .allocator = allocator };
    }

    pub fn deinit(self: *State) void {
        for (self.names.keys()) |name| self.allocator.free(name);
        self.names.deinit(self.allocator);
        self.key_to_action.deinit(self.allocator);
        self.button_to_action.deinit(self.allocator);
        self.axis_to_action.deinit(self.allocator);
        if (self.held_flags.len > 0) self.allocator.free(self.held_flags);
        if (self.desired.len > 0) self.allocator.free(self.desired);
        if (self.just_pressed.len > 0) self.allocator.free(self.just_pressed);
        if (self.axis_values.len > 0) self.allocator.free(self.axis_values);
        self.* = undefined;
    }

    // Intern an action name; identical names share the id. The name is
    // copied: Janet keywords/symbols are GC-managed and may move or be
    // collected, so the map must own its keys.
    pub fn action(self: *State, name: []const u8) std.mem.Allocator.Error!Action {
        if (self.lookup(name)) |a| return a;
        const id = std.math.cast(Action, self.names.count()) orelse return error.OutOfMemory;
        const owned = try self.allocator.dupe(u8, normalize(name));
        errdefer self.allocator.free(owned);
        try self.names.put(self.allocator, owned, {});
        return id;
    }

    pub fn lookup(self: *const State, name: []const u8) ?Action {
        const id = self.names.getIndex(normalize(name)) orelse return null;
        return @intCast(id);
    }

    pub fn truncateActions(self: *State, count: usize) void {
        while (self.names.count() > count) {
            self.allocator.free(self.names.pop().?.key);
        }
    }

    pub fn resetBindings(self: *State) void {
        self.key_to_action.clearRetainingCapacity();
        self.button_to_action.clearRetainingCapacity();
        self.axis_to_action.clearRetainingCapacity();
    }

    pub fn bind(self: *State, config: *const Config) Config.Error!void {
        try self.applyBindings(config, false);
    }

    pub fn replaceBindings(self: *State, config: *const Config) Config.Error!void {
        try self.applyBindings(config, true);
    }

    fn applyBindings(self: *State, config: *const Config, replace: bool) Config.Error!void {
        try config.validate();
        try self.key_to_action.ensureUnusedCapacity(self.allocator, @intCast(config.keys.len));
        try self.button_to_action.ensureUnusedCapacity(self.allocator, @intCast(config.buttons.len));
        try self.axis_to_action.ensureUnusedCapacity(self.allocator, @intCast(config.axes.len));
        try self.resizeState(self.names.count());
        if (replace) self.resetBindings();
        for (config.keys) |b| self.key_to_action.putAssumeCapacity(b.key, b.action);
        for (config.buttons) |b| self.button_to_action.putAssumeCapacity(b.button, b.action);
        for (config.axes) |b| self.axis_to_action.putAssumeCapacity(b.axis, b.action);
    }

    fn resizeState(self: *State, n: usize) std.mem.Allocator.Error!void {
        if (self.held_flags.len >= n) return;
        const held_flags = try self.allocator.alloc(bool, n);
        errdefer self.allocator.free(held_flags);
        const desired = try self.allocator.alloc(bool, n);
        errdefer self.allocator.free(desired);
        const just_pressed = try self.allocator.alloc(bool, n);
        errdefer self.allocator.free(just_pressed);
        const axis_values = try self.allocator.alloc(f32, n);
        const old_len = self.held_flags.len;
        @memcpy(held_flags[0..old_len], self.held_flags);
        @memcpy(just_pressed[0..old_len], self.just_pressed);
        @memcpy(axis_values[0..old_len], self.axis_values);
        @memset(held_flags[old_len..], false);
        @memset(just_pressed[old_len..], false);
        @memset(axis_values[old_len..], 0);
        self.allocator.free(self.held_flags);
        self.allocator.free(self.desired);
        self.allocator.free(self.just_pressed);
        self.allocator.free(self.axis_values);
        self.held_flags = held_flags;
        self.desired = desired;
        self.just_pressed = just_pressed;
        self.axis_values = axis_values;
    }

    // Update action state from one frame of raw device state.
    // Axis value is pressed above 0.5 (analog trigger style).
    pub const Poll = struct {
        keys: []const u32,
        buttons: []const u32 = &.{},
        axes: []const f32 = &.{},
        pointer_pos: ?[2]f32 = null,
        pointer_delta: [2]f32 = .{ 0, 0 },
        pointer_captured: bool = false,
        chars: []const u32 = &.{},
    };

    // OR semantics: an action is held when any of its sources is pressed.
    pub fn poll(self: *State, p: Poll) void {
        self.pointer_pos = p.pointer_pos;
        self.pointer_delta = p.pointer_delta;
        self.pointer_captured = p.pointer_captured;
        self.char_count = 0;
        for (p.chars) |cp| {
            if (self.char_count == self.chars_buf.len) break;
            if (cp == 0 or cp > 0x10FFFF or (cp >= 0xD800 and cp <= 0xDFFF)) continue;
            self.chars_buf[self.char_count] = cp;
            self.char_count += 1;
        }
        @memset(self.desired[0..self.held_flags.len], false);
        @memset(self.axis_values, 0);
        var it = self.key_to_action.iterator();
        while (it.next()) |kv| {
            if (isPressed(p.keys, kv.key_ptr.*)) self.desired[kv.value_ptr.*] = true;
        }
        var bit = self.button_to_action.iterator();
        while (bit.next()) |kv| {
            if (isPressed(p.buttons, kv.key_ptr.*)) self.desired[kv.value_ptr.*] = true;
        }
        var ait = self.axis_to_action.iterator();
        while (ait.next()) |kv| {
            const index = kv.key_ptr.*;
            if (index >= p.axes.len) continue;
            const value = p.axes[index];
            if (!std.math.isFinite(value)) continue;
            const action_id = kv.value_ptr.*;
            if (value > 0.5) self.desired[action_id] = true;
            const signed = std.math.clamp(value, -1, 1);
            const previous = self.axis_values[action_id];
            if (@abs(signed) > @abs(previous) or (@abs(signed) == @abs(previous) and signed > previous))
                self.axis_values[action_id] = signed;
        }
        for (self.desired[0..self.held_flags.len], 0..) |want, a| {
            const was_held = self.held_flags[a];
            self.held_flags[a] = want;
            if (want and !was_held) self.just_pressed[a] = true;
        }
    }

    fn isPressed(codes: []const u32, code: u32) bool {
        for (codes) |c| {
            if (c == code) return true;
        }
        return false;
    }

    // Action names exclude the leading ':' of Janet keywords.
    fn normalize(name: []const u8) []const u8 {
        return if (name.len > 0 and name[0] == ':') name[1..] else name;
    }

    pub fn held(self: *const State, a: Action) bool {
        return a < self.held_flags.len and self.held_flags[a];
    }

    pub fn axis(self: *const State, a: Action) f32 {
        return if (a < self.axis_values.len) self.axis_values[a] else 0;
    }

    pub fn justPressed(self: *const State, a: Action) bool {
        return a < self.just_pressed.len and self.just_pressed[a];
    }

    // Clears just-pressed flags; runs after the game update callbacks
    // (docs/protocol.md: flags clear at end of frame).
    pub fn endFrame(self: *State) void {
        @memset(self.just_pressed, false);
        self.char_count = 0;
    }

    pub fn chars(self: *const State) []const u32 {
        return self.chars_buf[0..self.char_count];
    }
};

fn expectAction(state: *State, name: []const u8) !Action {
    return state.action(name);
}

fn expectBool(expected: bool, actual: bool) !void {
    try std.testing.expectEqual(expected, actual);
}

test "gamepad maps required together" {
    const cfg_ok = Config{ .buttons = &.{
        .{ .button = 0, .action = 0 },
    }, .axes = &.{
        .{ .axis = 0, .action = 0 },
    } };
    try cfg_ok.validate();

    const cfg_half = Config{ .buttons = &.{
        .{ .button = gamepad_button_base + 1, .action = 0 },
    } };
    try std.testing.expectError(error.HalfConfiguredGamepad, cfg_half.validate());
}

test "key press flows to just-pressed then clears at end of frame" {
    var s = State.init(std.testing.allocator);
    defer s.deinit();
    const toggle = try s.action("toggle-wires");
    const cfg = Config{ .keys = &.{
        .{ .key = 70, .action = toggle },
    } };
    try s.bind(&cfg);

    s.poll(.{ .keys = &.{} });
    try expectBool(false, s.justPressed(toggle));
    s.endFrame();

    s.poll(.{ .keys = &.{70} });
    try expectBool(true, s.held(toggle));
    try expectBool(true, s.justPressed(toggle));

    s.endFrame();
    try expectBool(true, s.held(toggle));
    try expectBool(false, s.justPressed(toggle));
}

test "duplicate binding of one key to two actions is invalid" {
    const cfg = Config{ .keys = &.{
        .{ .key = 1, .action = 0 },
        .{ .key = 1, .action = 1 },
    } };
    try std.testing.expectError(error.HalfConfiguredGamepad, cfg.validate());
}

test "axis above threshold presses action" {
    var s = State.init(std.testing.allocator);
    defer s.deinit();
    const run = try s.action("run");
    try s.bind(&Config{ .axes = &.{
        .{ .axis = 2, .action = run },
        .{ .axis = 3, .action = run },
    }, .buttons = &.{
        .{ .button = 5, .action = run },
    } });
    s.poll(.{ .keys = &.{}, .buttons = &.{}, .axes = &.{ 0.0, 0.0, 0.7, 0.0 } });
    try expectBool(true, s.held(run));
    s.poll(.{ .keys = &.{}, .buttons = &.{}, .axes = &.{ 0.0, 0.0, 0.2, 0.0 } });
    try expectBool(false, s.held(run));
}
