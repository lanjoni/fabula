const std = @import("std");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");
const camera = @import("camera.zig");
const ent_api = @import("ent_api.zig");

// The fbl.camera/ surface (docs/protocol.md camera/): engine-owning
// modes the scripts pick. The harness feeds the device side each frame
// (pointer deltas while its orbit button is held, pointer pixel
// position, viewport, fovy) and calls tick(); scripts drive modes and
// props through set-mode!/update!. The published pose (pos/target)
// doubles as the harness's rl.Camera source, so follow/first-person
// keep the 3D pass and screen-ray consistent.

var registered: ?*State = null;

pub fn register(env: [*c]j.JanetTable, s: *State) fbl.Error!void {
    registered = s;
    const mod = try fbl.module(env, "camera");
    j.janet_def(mod, "set-mode!", j.janet_wrap_cfunction(&cfunSetMode), "(fbl.camera/set-mode! mode props)\n\nSwitch camera mode. All modes take :fov in degrees. Orbit takes {:center [x y z] :distance d :yaw rad :pitch rad}. Follow takes {:target entity-id :offset [x y z] :lerp rate} and damps toward the target at :lerp per second. First-person takes {:pos [x y z] :yaw rad :pitch rad :roll rad}.");
    j.janet_def(mod, "update!", j.janet_wrap_cfunction(&cfunUpdate), "(fbl.camera/update! props)\n\nUpdate the current mode's knobs (same keys as set-mode!).");
    j.janet_def(mod, "orbit-rotate!", j.janet_wrap_cfunction(&cfunOrbitRotate), "(fbl.camera/orbit-rotate! dx dy)\n\nOrbit rotate by screen-pixel deltas (yaw -= 0.007*dx, pitch clamped). Affects the orbit state; scripts wire pointers themselves (the harness also feeds drag deltas).");
    j.janet_def(mod, "orbit-zoom!", j.janet_wrap_cfunction(&cfunOrbitZoom), "(fbl.camera/orbit-zoom! d)\n\nOrbit zoom by a wheel-like delta (distance *= exp(-d*0.15), clamped).");
    j.janet_def(mod, "pos", j.janet_wrap_cfunction(&cfunPos), "(fbl.camera/pos) -> [x y z]\n\nThe active camera position (the mode's published pose).");
    j.janet_def(mod, "target", j.janet_wrap_cfunction(&cfunTarget), "(fbl.camera/target) -> [x y z]\n\nThe point the active camera looks at.");
    j.janet_def(mod, "screen-ray", j.janet_wrap_cfunction(&cfunScreenRay), "(fbl.camera/screen-ray) / (fbl.camera/screen-ray x y) -> {:pos [x y z] :dir [x y z]}\n\nRay through a screen pixel (default: the current pointer position): pos = camera position, dir = unprojected direction matching raylib's perspective GetScreenToWorldRay at the harness fovy (deg) and viewport. Plane intersections are script math from here.");
    j.janet_def(mod, "aim-direction", j.janet_wrap_cfunction(&cfunAimDirection), "(fbl.camera/aim-direction entity normal) -> [x y z] or nil\n\nProject the mouse ray onto a plane through the entity's displayed position. Return the unit direction from that position to the intersection.");
    j.janet_def(mod, "world-to-screen", j.janet_wrap_cfunction(&cfunWorldToScreen), "(fbl.camera/world-to-screen pos) -> {:pos [x y] :visible bool} or nil\n\nProject a world point to viewport pixels. Returns nil when the point is behind the camera. :visible is true while the projected point is inside the viewport.");
    try fbl.merge(env, "camera");
}

pub fn clearRegistered(s: *State) void {
    if (registered == s) registered = null;
}

pub const Mode = enum { orbit, follow, first_person };

pub const State = struct {
    mode: Mode = .orbit,
    orbit: camera.Orbit = .{},
    // follow
    follow_target: u32 = 0,
    follow_offset: [3]f32 = .{ 0, 12, 12 },
    follow_rate: f32 = 3,
    follow_pos: [3]f32 = .{ 0, 0, 0 },
    follow_have: bool = false,
    // first-person
    fp_pos: [3]f32 = .{ 0, 2, 0 },
    fp_yaw: f32 = 0,
    fp_pitch: f32 = 0,
    fp_roll: f32 = 0,

    // Published pose (pos/target cfuns + harness rl.Camera).
    pos: [3]f32 = .{ 0, 0, 0 },
    target: [3]f32 = .{ 0, 0, 0 },
    up: [3]f32 = .{ 0, 1, 0 },

    // Harness device feed, refreshed per frame.
    pointer: [2]f32 = .{ 0, 0 },
    viewport: [2]f32 = .{ 960, 600 },
    fovy_degrees: f32 = 50,

    // Set by the engine after boot; follow resolves entity poses here.
    ent: ?*ent_api.State = null,
    // A script called set-mode!/update!: the harness's one-shot
    // auto-framing of mesh bounds defers to script-driven camera
    // ownership.
    script_driven: bool = false,

    pub fn deinit(self: *State) void {
        self.* = undefined;
    }

    fn entityPos(self: *State, id: u32) ?[3]f32 {
        const st = self.ent orelse return null;
        const t = st.store.transform(@fromBackingInt(@intCast(id))) orelse return null;
        return st.store.renderTransform(t.*).pos;
    }

    // Per-frame pose publish: harness calls this with the frame dt.
    pub fn tick(self: *State, dt: f32) void {
        self.up = .{ 0, 1, 0 };
        switch (self.mode) {
            .orbit => {
                self.pos = self.orbit.position();
                self.target = self.orbit.target;
            },
            .follow => {
                if (self.entityPos(self.follow_target)) |p| {
                    if (self.follow_have) {
                        const fade = 1.0 - @exp(-self.follow_rate * dt);
                        self.follow_pos[0] += (p[0] - self.follow_pos[0]) * fade;
                        self.follow_pos[1] += (p[1] - self.follow_pos[1]) * fade;
                        self.follow_pos[2] += (p[2] - self.follow_pos[2]) * fade;
                    } else {
                        self.follow_pos = p;
                        self.follow_have = true;
                    }
                    self.target = self.follow_pos;
                    self.pos = .{
                        self.follow_pos[0] + self.follow_offset[0],
                        self.follow_pos[1] + self.follow_offset[1],
                        self.follow_pos[2] + self.follow_offset[2],
                    };
                }
            },
            .first_person => {
                const dir = fpForward(self.fp_yaw, self.fp_pitch);
                self.pos = self.fp_pos;
                self.target = .{
                    self.fp_pos[0] + dir[0],
                    self.fp_pos[1] + dir[1],
                    self.fp_pos[2] + dir[2],
                };
                if (self.fp_roll != 0) {
                    const right = [3]f32{ -@cos(self.fp_yaw), 0, @sin(self.fp_yaw) };
                    const upright = [3]f32{ -right[2] * dir[1], right[2] * dir[0] - right[0] * dir[2], right[0] * dir[1] };
                    for (&self.up, upright, right) |*value, u, r|
                        value.* = u * @cos(self.fp_roll) + r * @sin(self.fp_roll);
                }
            },
        }
    }

    // Pointer deltas feed only the orbit state; other modes keep their
    // pose while drag deltas arrive (scripts wire fp/follow pointers).
    pub fn rotatePointer(self: *State, dx: f32, dy: f32) void {
        self.orbit.rotate(dx, dy);
    }

    pub fn zoomPointer(self: *State, wheel: f32) void {
        self.orbit.zoom(wheel);
    }
};

// First-person forward: yaw around +Y with pitch elevation; +yaw turns
// toward +x at yaw 0 facing +z? Convention: dir = [sin(yaw)*cos(pitch),
// sin(pitch), cos(yaw)*cos(pitch)], matching the orbit's yaw convention
// (yaw 0/pitch 0 faces +z).
fn fpForward(yaw: f32, pitch: f32) [3]f32 {
    const cp = @cos(@min(@max(pitch, -1.55), 1.55));
    return .{ @sin(yaw) * cp, @sin(pitch), @cos(yaw) * cp };
}

fn state() *State {
    return registered orelse j.janet_panic("camera state not initialized");
}

fn tuple3(v: [3]f32) j.Janet {
    const tuple = j.janet_tuple_begin(3);
    inline for (0..3) |i| tuple[@intCast(i)] = j.janet_wrap_number(v[i]);
    return j.janet_wrap_tuple(j.janet_tuple_end(tuple));
}

fn cfunPos(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 0);
    _ = argv;
    return tuple3(state().pos);
}

fn cfunTarget(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 0);
    _ = argv;
    return tuple3(state().target);
}

var msg_buf: [256]u8 = undefined;

fn isDict(v: j.Janet) bool {
    return j.janet_checktype(v, j.JANET_TABLE) != 0 or j.janet_checktype(v, j.JANET_STRUCT) != 0;
}

fn numAt(props: j.Janet, name: [*:0]const u8, comptime fname: []const u8, default: f32) f32 {
    const v = j.janet_get(props, j.janet_ckeywordv(name));
    if (j.janet_checktype(v, j.JANET_NIL) != 0) return default;
    return fbl.finiteFloat(v) orelse fbl.panicFmt(&msg_buf, "fbl.camera/{s}: :{s} must be a finite number", .{ fname, name });
}

fn vec3At(props: j.Janet, name: [*:0]const u8, comptime fname: []const u8, default: [3]f32) [3]f32 {
    const v = j.janet_get(props, j.janet_ckeywordv(name));
    if (j.janet_checktype(v, j.JANET_NIL) != 0) return default;
    return readVec3(v, std.mem.span(name), fname);
}

fn readVec3(v: j.Janet, name: []const u8, comptime fname: []const u8) [3]f32 {
    if (j.janet_checktype(v, j.JANET_TUPLE) == 0 and j.janet_checktype(v, j.JANET_ARRAY) == 0) {
        fbl.panicFmt(&msg_buf, "fbl.camera/{s}: :{s} must be a number tuple", .{ fname, name });
    }
    if (j.janet_length(v) != 3) {
        fbl.panicFmt(&msg_buf, "fbl.camera/{s}: :{s} must have 3 numbers", .{ fname, name });
    }
    var out: [3]f32 = undefined;
    inline for (0..3) |i| {
        const item = j.janet_get(v, j.janet_wrap_integer(@intCast(i)));
        out[i] = fbl.finiteFloat(item) orelse
            fbl.panicFmt(&msg_buf, "fbl.camera/{s}: :{s} entries must be finite numbers", .{ fname, name });
    }
    return out;
}

fn entityIdAt(props: j.Janet, name: [*:0]const u8, comptime fname: []const u8, default: u32) u32 {
    const v = j.janet_get(props, j.janet_ckeywordv(name));
    if (j.janet_checktype(v, j.JANET_NIL) != 0) return default;
    return readEntityId(v, std.mem.span(name), fname);
}

fn readEntityId(v: j.Janet, name: []const u8, comptime fname: []const u8) u32 {
    if (j.janet_checktype(v, j.JANET_NUMBER) == 0) {
        fbl.panicFmt(&msg_buf, "fbl.camera/{s}: :{s} must be an entity id", .{ fname, name });
    }
    const n = j.janet_unwrap_number(v);
    if (!(n >= 1 and @floor(n) == n and n <= std.math.maxInt(u32))) {
        fbl.panicFmt(&msg_buf, "fbl.camera/{s}: :{s} unknown entity id", .{ fname, name });
    }
    return @intFromFloat(n);
}

// Applies the props common to set-mode!/update! for the current mode.
fn applyProps(s: *State, props: j.Janet, comptime fname: []const u8) void {
    const fov = numAt(props, "fov", fname, s.fovy_degrees);
    if (!(fov >= 1 and fov <= 179)) fbl.panicFmt(&msg_buf, "fbl.camera/{s}: :fov must be in 1..179 degrees", .{fname});
    s.fovy_degrees = fov;
    switch (s.mode) {
        .orbit => {
            s.orbit.target = vec3At(props, "center", fname, vec3From(s.orbit.target));
            s.orbit.dist = numAt(props, "distance", fname, s.orbit.dist);
            s.orbit.yaw = numAt(props, "yaw", fname, s.orbit.yaw);
            s.orbit.pitch = std.math.clamp(numAt(props, "pitch", fname, s.orbit.pitch), -1.3, 1.3);
        },
        .follow => {
            const before = s.follow_target;
            s.follow_target = entityIdAt(props, "target", fname, s.follow_target);
            s.follow_offset = vec3At(props, "offset", fname, s.follow_offset);
            s.follow_rate = numAt(props, "lerp", fname, s.follow_rate);
            if (s.follow_rate < 0) s.follow_rate = 0;
            if (s.follow_target != before) s.follow_have = false;
        },
        .first_person => {
            s.fp_pos = vec3At(props, "pos", fname, s.fp_pos);
            s.fp_yaw = numAt(props, "yaw", fname, s.fp_yaw);
            s.fp_pitch = numAt(props, "pitch", fname, s.fp_pitch);
            s.fp_roll = numAt(props, "roll", fname, s.fp_roll);
        },
    }
}

fn vec3From(v: [3]f32) [3]f32 {
    return v;
}

fn cfunSetMode(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const s = state();
    var candidate = s.*;
    candidate.script_driven = true;
    const name = fbl.valueName(argv[0]) orelse
        j.janet_panic("fbl.camera/set-mode!: mode must be a keyword");
    if (std.mem.eql(u8, name, "orbit")) {
        candidate.mode = .orbit;
    } else if (std.mem.eql(u8, name, "follow")) {
        if (candidate.mode != .follow) candidate.follow_have = false;
        candidate.mode = .follow;
    } else if (std.mem.eql(u8, name, "first-person")) {
        candidate.mode = .first_person;
    } else {
        fbl.panicFmt(&msg_buf, "fbl.camera/set-mode!: unknown mode :{s}", .{name});
    }
    if (isDict(argv[1])) {
        applyProps(&candidate, argv[1], "set-mode!");
    } else if (j.janet_checktype(argv[1], j.JANET_NIL) == 0) {
        j.janet_panic("fbl.camera/set-mode!: props must be a table or struct");
    }
    s.* = candidate;
    return j.janet_wrap_nil();
}

fn cfunUpdate(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const s = state();
    if (!isDict(argv[0])) j.janet_panic("fbl.camera/update!: props must be a table or struct");
    var candidate = s.*;
    candidate.script_driven = true;
    applyProps(&candidate, argv[0], "update!");
    s.* = candidate;
    return j.janet_wrap_nil();
}

fn cfunOrbitRotate(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const s = state();
    const extract = struct {
        fn get(v: j.Janet) f32 {
            if (j.janet_checktype(v, j.JANET_NUMBER) == 0)
                j.janet_panic("fbl.camera/orbit-rotate!: deltas must be numbers");
            return @floatCast(j.janet_unwrap_number(v));
        }
    }.get;
    s.rotatePointer(extract(argv[0]), extract(argv[1]));
    return j.janet_wrap_nil();
}

fn cfunOrbitZoom(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const s = state();
    if (j.janet_checktype(argv[0], j.JANET_NUMBER) == 0)
        j.janet_panic("fbl.camera/orbit-zoom!: delta must be a number");
    s.zoomPointer(@floatCast(j.janet_unwrap_number(argv[0])));
    return j.janet_wrap_nil();
}

// Ray through a screen pixel: same NDC convention as raylib's
// GetScreenToWorldRayEx (x = 2px/w - 1, y = 1 - 2py/h) and perspective
// projection with the harness's fovy. Pure math so the engine suite
// stays raylib-free; verified against the C path by the port's click
// marker.
fn screenRayAt(s: *State, px: f32, py: f32) [6]f32 {
    const pos = s.pos;
    const tgt = s.target;
    var fwd = [3]f32{ tgt[0] - pos[0], tgt[1] - pos[1], tgt[2] - pos[2] };
    var fl = fwd[0] * fwd[0] + fwd[1] * fwd[1] + fwd[2] * fwd[2];
    if (fl < 1e-8) {
        fwd = .{ 0, 0, -1 }; // degenerate pose: never a useful ray, but valid
    } else {
        fl = @sqrt(fl);
        fwd = .{ fwd[0] / fl, fwd[1] / fl, fwd[2] / fl };
    }
    // right = normalize(fwd x up) — raylib's MatrixLookAt view basis
    // (facing +z with up +y, screen-right is -x); up = right x fwd.
    var right = [3]f32{
        fwd[1] * s.up[2] - fwd[2] * s.up[1],
        fwd[2] * s.up[0] - fwd[0] * s.up[2],
        fwd[0] * s.up[1] - fwd[1] * s.up[0],
    };
    var rl = right[0] * right[0] + right[1] * right[1] + right[2] * right[2];
    if (rl < 1e-6) {
        right = .{ 1, 0, 0 };
        rl = 1;
    }
    rl = @sqrt(rl);
    right = .{ right[0] / rl, right[1] / rl, right[2] / rl };
    // up = right x fwd (orthonormal, forward-facing).
    const up = [3]f32{
        right[1] * fwd[2] - right[2] * fwd[1],
        right[2] * fwd[0] - right[0] * fwd[2],
        right[0] * fwd[1] - right[1] * fwd[0],
    };
    const w = @max(s.viewport[0], 1);
    const h = @max(s.viewport[1], 1);
    const ndc_x = 2.0 * px / w - 1.0;
    const ndc_y = 1.0 - 2.0 * py / h;
    const t = @tan(s.fovy_degrees * std.math.pi / 180.0 / 2.0);
    const aspect = w / h;
    var dir = [3]f32{
        fwd[0] + right[0] * ndc_x * t * aspect + up[0] * ndc_y * t,
        fwd[1] + right[1] * ndc_x * t * aspect + up[1] * ndc_y * t,
        fwd[2] + right[2] * ndc_x * t * aspect + up[2] * ndc_y * t,
    };
    const dl = @sqrt(dir[0] * dir[0] + dir[1] * dir[1] + dir[2] * dir[2]);
    if (dl > 0) {
        dir = .{ dir[0] / dl, dir[1] / dl, dir[2] / dl };
    }
    return .{ pos[0], pos[1], pos[2], dir[0], dir[1], dir[2] };
}

fn cfunScreenRay(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    if (argc != 0 and argc != 2)
        j.janet_panic("fbl.camera/screen-ray: takes 0 args (pointer pos) or 2 (x y)");
    const s = state();
    var px: f32 = s.pointer[0];
    var py: f32 = s.pointer[1];
    if (argc == 2) {
        for (0..2) |i| {
            if (j.janet_checktype(argv[@intCast(i)], j.JANET_NUMBER) == 0)
                j.janet_panic("fbl.camera/screen-ray: x y must be numbers");
        }
        px = @floatCast(j.janet_unwrap_number(argv[0]));
        py = @floatCast(j.janet_unwrap_number(argv[1]));
    }
    const r = screenRayAt(s, px, py);
    // Intern keys before building the struct (render_stats lesson).
    const kp = j.janet_ckeywordv("pos");
    const kd = j.janet_ckeywordv("dir");
    const stv = j.janet_struct_begin(2);
    j.janet_struct_put(stv, kp, tuple3(.{ r[0], r[1], r[2] }));
    j.janet_struct_put(stv, kd, tuple3(.{ r[3], r[4], r[5] }));
    return j.janet_wrap_struct(j.janet_struct_end(stv));
}

fn cfunAimDirection(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const s = state();
    const id = readEntityId(argv[0], "entity", "aim-direction");
    const pos = s.entityPos(id) orelse j.janet_panic("fbl.camera/aim-direction: unknown entity");
    const normal = readVec3(argv[1], "normal", "aim-direction");
    const n = [3]f64{ normal[0], normal[1], normal[2] };
    const length = @sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2]);
    if (length == 0) j.janet_panic("fbl.camera/aim-direction: normal must be nonzero");
    const unit = [3]f64{ n[0] / length, n[1] / length, n[2] / length };
    const ray = screenRayAt(s, s.pointer[0], s.pointer[1]);
    const dir = [3]f64{ ray[3], ray[4], ray[5] };
    const origin = [3]f64{ ray[0], ray[1], ray[2] };
    const anchor = [3]f64{ pos[0], pos[1], pos[2] };
    const denominator = dir[0] * unit[0] + dir[1] * unit[1] + dir[2] * unit[2];
    if (@abs(denominator) < 1e-6) return j.janet_wrap_nil();
    const distance = ((anchor[0] - origin[0]) * unit[0] + (anchor[1] - origin[1]) * unit[1] + (anchor[2] - origin[2]) * unit[2]) / denominator;
    if (distance <= 0) return j.janet_wrap_nil();
    const offset = [3]f64{
        origin[0] - anchor[0] + dir[0] * distance,
        origin[1] - anchor[1] + dir[1] * distance,
        origin[2] - anchor[2] + dir[2] * distance,
    };
    const reach = @sqrt(offset[0] * offset[0] + offset[1] * offset[1] + offset[2] * offset[2]);
    if (reach < 1e-5) return j.janet_wrap_nil();
    const heading = [3]f32{
        @floatCast(offset[0] / reach),
        @floatCast(offset[1] / reach),
        @floatCast(offset[2] / reach),
    };
    return tuple3(heading);
}

pub const Projected = struct {
    x: f32,
    y: f32,
    visible: bool,
};

// Inverse of screenRayAt: same camera basis and perspective projection,
// so a point on a screen pixel's ray projects back to that pixel.
pub fn worldToScreenAt(s: *const State, point: [3]f32) ?Projected {
    const pos = s.pos;
    const tgt = s.target;
    var fwd = [3]f32{ tgt[0] - pos[0], tgt[1] - pos[1], tgt[2] - pos[2] };
    var fl = fwd[0] * fwd[0] + fwd[1] * fwd[1] + fwd[2] * fwd[2];
    if (fl < 1e-8) {
        fwd = .{ 0, 0, -1 };
    } else {
        fl = @sqrt(fl);
        fwd = .{ fwd[0] / fl, fwd[1] / fl, fwd[2] / fl };
    }
    var right = [3]f32{
        fwd[1] * s.up[2] - fwd[2] * s.up[1],
        fwd[2] * s.up[0] - fwd[0] * s.up[2],
        fwd[0] * s.up[1] - fwd[1] * s.up[0],
    };
    var rl = right[0] * right[0] + right[1] * right[1] + right[2] * right[2];
    if (rl < 1e-6) {
        right = .{ 1, 0, 0 };
        rl = 1;
    }
    rl = @sqrt(rl);
    right = .{ right[0] / rl, right[1] / rl, right[2] / rl };
    const up = [3]f32{
        right[1] * fwd[2] - right[2] * fwd[1],
        right[2] * fwd[0] - right[0] * fwd[2],
        right[0] * fwd[1] - right[1] * fwd[0],
    };
    const rel = [3]f32{ point[0] - pos[0], point[1] - pos[1], point[2] - pos[2] };
    const depth = rel[0] * fwd[0] + rel[1] * fwd[1] + rel[2] * fwd[2];
    if (depth <= 1e-4) return null;
    const w = @max(s.viewport[0], 1);
    const h = @max(s.viewport[1], 1);
    const t = @tan(s.fovy_degrees * std.math.pi / 180.0 / 2.0);
    const aspect = w / h;
    const ndc_x = (rel[0] * right[0] + rel[1] * right[1] + rel[2] * right[2]) / (depth * t * aspect);
    const ndc_y = (rel[0] * up[0] + rel[1] * up[1] + rel[2] * up[2]) / (depth * t);
    const px = (ndc_x + 1.0) * 0.5 * w;
    const py = (1.0 - ndc_y) * 0.5 * h;
    return .{ .x = px, .y = py, .visible = px >= 0 and px <= w and py >= 0 and py <= h };
}

fn tuple2(v: [2]f32) j.Janet {
    const tuple = j.janet_tuple_begin(2);
    tuple[0] = j.janet_wrap_number(v[0]);
    tuple[1] = j.janet_wrap_number(v[1]);
    return j.janet_wrap_tuple(j.janet_tuple_end(tuple));
}

fn cfunWorldToScreen(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const s = state();
    const point = readVec3(argv[0], "pos", "world-to-screen");
    const projected = worldToScreenAt(s, point) orelse return j.janet_wrap_nil();
    const kp = j.janet_ckeywordv("pos");
    const kv = j.janet_ckeywordv("visible");
    const out = j.janet_struct_begin(2);
    j.janet_struct_put(out, kp, tuple2(.{ projected.x, projected.y }));
    j.janet_struct_put(out, kv, j.janet_wrap_boolean(@intFromBool(projected.visible)));
    return j.janet_wrap_struct(j.janet_struct_end(out));
}

test "aim uses the displayed side of a moving entity" {
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    _ = try engine.eval("(fbl.ent/new! :test {:pos [0.07 0 0]})");
    engine.ent.store.transform(@fromBackingInt(@intCast(1))).?.render_pos = .{ 0, 0, 0 };
    engine.cam.pos = .{ 0.035, 5, 5 };
    engine.cam.target = .{ 0.035, 0, 0 };
    engine.cam.pointer = .{ 480, 300 };
    const direction = try engine.eval("(fbl.camera/aim-direction 1 [0 1 0])");
    try std.testing.expectApproxEqAbs(@as(f64, 1), j.janet_unwrap_number(j.janet_unwrap_tuple(direction)[0]), 0.0001);
    try std.testing.expect(try engine.evalBoolean("(nil? (fbl.camera/aim-direction 1 [1 0 0]))"));
}

// --- tests ---

const testing = std.testing;
const c = j;
const test_engine = @import("engine.zig");

test "camera cfuns: modes, props, published pose and screen-ray" {
    const engine = try test_engine.Engine.boot(.{});
    defer engine.shutdown();
    const s = engine.cam;

    try testing.expectError(error.EvalFailed, engine.eval("(fbl.camera/set-mode! :blob {})"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.camera/screen-ray 1)"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.camera/update! {:center [0 0]})"));

    // orbit: props reach the published pose after a tick (target on
    // the center; the pose offset by yaw/pitch).
    _ = try engine.eval("(fbl.camera/set-mode! :orbit {:center [3 0 4] :distance 10})");
    s.tick(1.0 / 60.0);
    const pos = try engine.eval("(fbl.camera/pos)");
    try testing.expectApproxEqAbs(@as(f64, 3 + 10 * @cos(@as(f64, 0.45)) * @sin(@as(f64, 0.7))), c.janet_unwrap_number(c.janet_unwrap_tuple(pos)[0]), 0.01);

    // orbit-rotate!/zoom! move the orbit state (target stays on center).
    _ = try engine.eval("(fbl.camera/orbit-rotate! 50 0)");
    try testing.expect(s.orbit.yaw < 0.7);
    s.tick(0.016);
    const t0 = try engine.eval("(fbl.camera/target)");
    try testing.expectApproxEqAbs(@as(f64, 3), c.janet_unwrap_number(c.janet_unwrap_tuple(t0)[0]), 0.001);

    // follow: target id resolves through the ent store; offset applied,
    // followed point snaps on entry then damps at :lerp per second.
    _ = try engine.eval(
        \\(do (fbl.ent/new! :static {:pos [0 0 0]})
        \\   (fbl.camera/set-mode! :follow {:target (fbl.ent/new! :follower {:pos [10 0 0]})
        \\                                 :offset [0 5 0] :lerp 100})
        \\   nil)
    );
    s.tick(0.016);
    try testing.expectApproxEqAbs(@as(f64, 10), @as(f64, s.follow_pos[0]), 0.001);
    try testing.expectApproxEqAbs(@as(f64, 10), @as(f64, s.target[0]), 0.001);
    try testing.expectApproxEqAbs(@as(f64, 5), @as(f64, s.pos[1]), 0.001);
    // damp: move the followed entity, the point follows at the rate
    // (fade 1-exp(-1) over 1 s).
    _ = try engine.eval("(fbl.camera/update! {:lerp 1})");
    _ = try engine.eval("(do (fbl.ent/set-pos! 2 [12 0 0]) nil)");
    s.tick(1.0);
    try testing.expectApproxEqAbs(@as(f64, 11.26), @as(f64, s.target[0]), 0.05);

    // first-person: pose looks along yaw/pitch from pos (yaw 0 = +z).
    _ = try engine.eval("(fbl.camera/set-mode! :first-person {:pos [1 2 3] :yaw 0 :pitch 0})");
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.camera/set-mode! :orbit {:distance :bad})"));
    try testing.expectEqual(Mode.first_person, s.mode);
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.camera/update! {:pos [9 9 9] :yaw :bad})"));
    s.tick(0.016);
    try testing.expectApproxEqAbs(@as(f64, 2), @as(f64, s.pos[1]), 0.001);
    const tgt = try engine.eval("(fbl.camera/target)");
    try testing.expectApproxEqAbs(@as(f64, 4), c.janet_unwrap_number(c.janet_unwrap_tuple(tgt)[2]), 0.001);

    // screen-ray: center pixel aims at the look target; a corner aims
    // off-axis.
    const ray_c = try engine.eval("(fbl.camera/screen-ray 480 300)");
    const cdir = c.janet_unwrap_tuple(c.janet_get(ray_c, c.janet_ckeywordv("dir")));
    try testing.expectApproxEqAbs(@as(f64, 0), c.janet_unwrap_number(cdir[0]), 0.001);
    try testing.expectApproxEqAbs(@as(f64, 0), c.janet_unwrap_number(cdir[1]), 0.001);
    try testing.expectApproxEqAbs(@as(f64, 1), c.janet_unwrap_number(cdir[2]), 0.001);
    const ray_e = try engine.eval("(fbl.camera/screen-ray 0 0)");
    const edir = c.janet_unwrap_tuple(c.janet_get(ray_e, c.janet_ckeywordv("dir")));
    // No-arg form defaults to the pointer position (0,0 = top-left
    // corner in the un-fed test state) -> same as the explicit corner.
    const ray_p = try engine.eval("(fbl.camera/screen-ray)");
    const pdir = c.janet_unwrap_tuple(c.janet_get(ray_p, c.janet_ckeywordv("dir")));
    try testing.expectApproxEqAbs(c.janet_unwrap_number(edir[0]), c.janet_unwrap_number(pdir[0]), 0.0001);
    try testing.expectApproxEqAbs(c.janet_unwrap_number(edir[1]), c.janet_unwrap_number(pdir[1]), 0.0001);
    try testing.expectApproxEqAbs(c.janet_unwrap_number(edir[2]), c.janet_unwrap_number(pdir[2]), 0.0001);
    try testing.expect(c.janet_unwrap_number(edir[2]) < 0.99); // off-axis at the corner

    _ = try engine.eval("(fbl.camera/update! {:fov 90 :roll 1.5707963268})");
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.camera/update! {:fov 180})"));
    s.tick(0);
    const rolled_ray = screenRayAt(s, 480, 0);
    try testing.expectApproxEqAbs(-@sqrt(@as(f32, 0.5)), rolled_ray[3], 0.0001);
    try testing.expectApproxEqAbs(@as(f32, 0), rolled_ray[4], 0.0001);
    try testing.expectApproxEqAbs(@sqrt(@as(f32, 0.5)), rolled_ray[5], 0.0001);
}

test "world-to-screen projects points and matches the screen-ray inverse" {
    const engine = try test_engine.Engine.boot(.{});
    defer engine.shutdown();
    const s = engine.cam;
    _ = try engine.eval("(fbl.camera/set-mode! :first-person {:pos [0 0 0] :yaw 0 :pitch 0 :fov 50})");
    s.viewport = .{ 960, 600 };
    s.tick(0);
    const center = try engine.eval("(fbl.camera/world-to-screen [0 0 10])");
    const cpos = j.janet_unwrap_tuple(j.janet_get(center, j.janet_ckeywordv("pos")));
    try testing.expectApproxEqAbs(@as(f64, 480), j.janet_unwrap_number(cpos[0]), 0.001);
    try testing.expectApproxEqAbs(@as(f64, 300), j.janet_unwrap_number(cpos[1]), 0.001);
    try testing.expect(try engine.evalBoolean("((fbl.camera/world-to-screen [0 0 10]) :visible)"));
    try testing.expect(try engine.evalBoolean("(nil? (fbl.camera/world-to-screen [0 0 -5]))"));
    // Facing +z with up +y, screen-right is -x.
    const right = try engine.eval("(get-in (fbl.camera/world-to-screen [-1 0 10]) [:pos 0])");
    try testing.expect(j.janet_unwrap_number(right) > 480);
    const off = try engine.eval("(fbl.camera/world-to-screen [-100 0 10])");
    try testing.expect(j.janet_truthy(j.janet_get(off, j.janet_ckeywordv("visible"))) == 0);

    // A point on a corner ray projects back to that corner.
    const ray = screenRayAt(s, 120, 80);
    const point = [3]f32{ ray[0] + ray[3] * 8, ray[1] + ray[4] * 8, ray[2] + ray[5] * 8 };
    const back = worldToScreenAt(s, point).?;
    try testing.expectApproxEqAbs(@as(f32, 120), back.x, 0.01);
    try testing.expectApproxEqAbs(@as(f32, 80), back.y, 0.01);
    try testing.expect(back.visible);
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.camera/world-to-screen [0 0])"));
}
