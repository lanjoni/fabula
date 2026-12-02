// Light budget defaults (docs/protocol.md render/, architecture.md
// "Rendering performance policy"): one shadow-casting directional light,
// ambient free, a small non-shadow point/spot budget. Floors, not
// ceilings: over-budget lights are still admitted (per-light escape
// flags), the violation is flagged once instead of spamming per frame.
const std = @import("std");

pub const Kind = enum { directional, point, spot };

pub const Light = struct {
    kind: Kind = .directional,
    casts_shadow: bool = false,
    enabled: bool = true,
};

pub const Budget = struct {
    shadow_casters: u32 = 1,
    non_shadow_point_spot: u32 = 4,
};

pub const Warning = enum {
    shadow_over_budget,
    point_spot_over_budget,
};

pub const Admission = struct {
    accepted: bool,
    warning: ?Warning = null,
};

pub const MAX_LIGHTS = 16;

pub const Rig = struct {
    budget: Budget = .{},
    lights: [MAX_LIGHTS]Light = [_]Light{.{}} ** MAX_LIGHTS,
    count: u32 = 0,
    warned_shadow: bool = false,
    warned_point_spot: bool = false,

    pub fn add(self: *Rig, light: Light) Admission {
        if (self.count >= MAX_LIGHTS) return .{ .accepted = false };
        // Over-budget lights still take their slot; the warning latches
        // once per violation kind for the rig's lifetime.
        var warning: ?Warning = null;
        if (light.casts_shadow and self.shadowCasters() + 1 > self.budget.shadow_casters and !self.warned_shadow) {
            self.warned_shadow = true;
            warning = .shadow_over_budget;
        }
        if ((light.kind == .point or light.kind == .spot) and
            self.pointSpots() + 1 > self.budget.non_shadow_point_spot and
            !self.warned_point_spot)
        {
            self.warned_point_spot = true;
            warning = .point_spot_over_budget;
        }
        self.lights[self.count] = light;
        self.count += 1;
        return .{ .accepted = true, .warning = warning };
    }

    pub fn shadowCasters(self: *const Rig) u32 {
        var n: u32 = 0;
        for (self.lights[0..self.count]) |l| {
            if (l.enabled and l.casts_shadow) n += 1;
        }
        return n;
    }

    pub fn pointSpots(self: *const Rig) u32 {
        var n: u32 = 0;
        for (self.lights[0..self.count]) |l| {
            if (l.enabled and (l.kind == .point or l.kind == .spot)) n += 1;
        }
        return n;
    }
};

test "default budget takes one shadow-casting directional" {
    var rig = Rig{};
    const a = rig.add(.{ .kind = .directional, .casts_shadow = true });
    try std.testing.expect(a.accepted);
    try std.testing.expect(a.warning == null);
    try std.testing.expectEqual(@as(u32, 1), rig.shadowCasters());
}

test "second shadow-caster warns exactly once but stays admitted" {
    var rig = Rig{};
    _ = rig.add(.{ .kind = .directional, .casts_shadow = true });
    const second = rig.add(.{ .kind = .point, .casts_shadow = true });
    try std.testing.expect(second.accepted);
    try std.testing.expectEqual(Warning.shadow_over_budget, second.warning.?);
    try std.testing.expectEqual(@as(u32, 2), rig.shadowCasters());
    const third = rig.add(.{ .kind = .point, .casts_shadow = true });
    try std.testing.expect(third.accepted);
    try std.testing.expect(third.warning == null); // latch keeps it quiet
}

test "point/spot count is budgeted with a one-time warning" {
    var rig = Rig{};
    _ = rig.add(.{ .kind = .directional, .casts_shadow = true });
    var i: u32 = 0;
    while (i < 4) : (i += 1) {
        const a = rig.add(.{ .kind = .point });
        try std.testing.expect(a.accepted);
        try std.testing.expect(a.warning == null);
    }
    const fifth = rig.add(.{ .kind = .spot, .casts_shadow = false });
    try std.testing.expectEqual(Warning.point_spot_over_budget, fifth.warning.?);
    try std.testing.expect((rig.add(.{ .kind = .point })).warning == null);
    // A second shadow-caster rides a different latch.
    try std.testing.expectEqual(Warning.shadow_over_budget, (rig.add(.{ .kind = .spot, .casts_shadow = true })).warning.?);
}

test "full rig refuses further lights" {
    var rig = Rig{};
    var i: u32 = 0;
    while (i < MAX_LIGHTS) : (i += 1) {
        try std.testing.expect((rig.add(.{ .kind = .point })).accepted);
    }
    try std.testing.expect(!(rig.add(.{ .kind = .spot })).accepted);
}
