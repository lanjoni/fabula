// The light budget's shadow-caster slot's render pass: a depth-only FBO
// from the light, rasterized with the glTF alpha-discard semantics —
// transparent texels must discard in the shadow pass too, or canopy
// quads occlude their own tier. Off-path is zero-cost: rigs without a
// flagged casts_shadow light skip the pass, and FABULA_SHADOWS=0 forces
// it off (the lit shader keeps shadowEnabled=0, identical output).
const std = @import("std");
const rl = @import("raylib_h");
const rm = @import("raymath");

pub const Settings = struct {
    size: c_int = 1024,
    // Same cutoff the lit shader discards at; shared meaning, not shared
    // storage (one comptime constant each) until the importer reads
    // glTF alphaMode MASK per material.
    alpha_cutoff: f32 = 0.01,
    // Depth-delta base, slope-scaled in the lit shader (lit_shader's
    // NDC bias scales hyperbolically; ortho maps are linear).
    bias: f32 = 0.002,
    // Scene radius factor the light camera's fovy must cover. Bounds
    // give a half-diagonal of 0.87 size for an axis-aligned box.
    fovy_margin: f32 = 2.0,
};

pub const Error = error{ FboFailed, FboIncomplete };

pub const Caster = struct {
    kind: enum { ortho, perspective } = .ortho,
    pos: [3]f32,
    target: [3]f32,
    dir: [3]f32, // to-light direction, normalized (lit shader's lightDir)
    fovy: f32, // ortho height / cone angle in degrees
    near: f32 = 0.1,
    far: f32 = 1000.0,

    // Light frame covering an axis-aligned scene for a directional
    // light. The light sits along +dir (the to-light vector) far enough
    // that a tight near plane cannot clip the scene; the camera looks
    // back along -dir.
    pub fn fromBounds(dir: [3]f32, min: [3]f32, max: [3]f32, settings: Settings) Caster {
        const d = norm(dir);
        const span = .{ max[0] - min[0], max[1] - min[1], max[2] - min[2] };
        const size = @max(span[0], @max(span[1], span[2]));
        const target: [3]f32 = .{
            (min[0] + max[0]) / 2.0,
            (min[1] + max[1]) / 2.0,
            (min[2] + max[2]) / 2.0,
        };
        const dist = size * 2.5;
        return .{
            .pos = .{ target[0] + d[0] * dist, target[1] + d[1] * dist, target[2] + d[2] * dist },
            .target = target,
            .dir = d,
            .fovy = size * settings.fovy_margin,
        };
    }

    // The budgeted caster slot as a shadowed spot: fovy is the cone
    // angle, near pulls close to the bulb. Far must exceed the lit
    // range generously (range*2): at ~range*1.2 the map's ground
    // portion clipped (white hole beyond far in the map dump).
    pub fn fromSpot(pos: [3]f32, target: [3]f32, fovy: f32, range: f32) Caster {
        const d = norm(.{ target[0] - pos[0], target[1] - pos[1], target[2] - pos[2] });
        return .{
            .kind = .perspective,
            .pos = pos,
            .target = target,
            .dir = d,
            .fovy = fovy,
            .near = 0.1,
            .far = range * 2.0,
        };
    }
};

fn norm(v: [3]f32) [3]f32 {
    const l = v[0] * v[0] + v[1] * v[1] + v[2] * v[2];
    return if (l > 0) .{ v[0] / @sqrt(l), v[1] / @sqrt(l), v[2] / @sqrt(l) } else v;
}

const vs_gl33 =
    \\#version 330
    \\in vec3 vertexPosition;
    \\in vec2 vertexTexCoord;
    \\uniform mat4 mvp;
    \\out vec2 fragTexCoord;
    \\void main() {
    \\    fragTexCoord = vertexTexCoord;
    \\    gl_Position = mvp * vec4(vertexPosition, 1.0);
    \\}
;

const fs_gl33 =
    \\#version 330
    \\in vec2 fragTexCoord;
    \\out vec4 finalColor;
    \\uniform sampler2D texture0;
    \\uniform float alphaCutoff;
    \\void main() {
    \\    vec4 texelColor = texture(texture0, fragTexCoord);
    \\    if (texelColor.a < alphaCutoff) discard;
    \\    finalColor = vec4(1.0);
    \\}
;

const vs_es2 =
    \\#version 100
    \\precision highp float;
    \\attribute vec3 vertexPosition;
    \\attribute vec2 vertexTexCoord;
    \\uniform mat4 mvp;
    \\varying vec2 fragTexCoord;
    \\void main() {
    \\    fragTexCoord = vertexTexCoord;
    \\    gl_Position = mvp * vec4(vertexPosition, 1.0);
    \\}
;

const fs_es2 =
    \\#version 100
    \\precision highp float;
    \\varying vec2 fragTexCoord;
    \\uniform sampler2D texture0;
    \\uniform float alphaCutoff;
    \\void main() {
    \\    vec4 texelColor = texture2D(texture0, fragTexCoord);
    \\    if (texelColor.a < alphaCutoff) discard;
    \\    gl_FragColor = vec4(1.0);
    \\}
;

const es2 = @import("builtin").cpu.arch.isWasm();

// rlgl state fns compiled into raylib but absent from raylib.h.
extern fn rlEnableFramebuffer(id: c_uint) void;
extern fn rlDisableFramebuffer() void;
extern fn rlClearColor(r: u8, g: u8, b: u8, a: u8) void;
extern fn rlClearScreenBuffers() void;
extern fn rlViewport(x: c_int, y: c_int, w: c_int, h: c_int) void;
extern fn rlEnableDepthTest() void;
extern fn rlLoadFramebuffer() c_uint;
extern fn rlGetShaderIdDefault() c_uint;
extern fn rlFramebufferAttach(id: c_uint, tex_id: c_uint, attach_type: c_int, tex_type: c_int, mip: c_int) void;
extern fn rlFramebufferComplete(id: c_uint) bool;
extern fn rlUnloadFramebuffer(id: c_uint) void;
extern fn rlLoadTextureDepth(w: c_int, h: c_int, use_render_buffer: bool) c_uint;
extern fn rlSetMatrixProjection(mat: rl.Matrix) void;
extern fn rlGetMatrixModelview() rl.Matrix;
extern fn rlSetUniform(loc: c_int, value: ?*const anyopaque, uniform_type: c_int, count: c_int) void;
extern fn rlEnableShader(id: c_uint) void;
extern fn rlDrawRenderBatchActive() void;
// rlgl.h framebuffer attachment enums.
const attach_depth: c_int = 100;
const attach_tex2d: c_int = 100;

// Raw GLES3 depth texture (resolves the web renderbuffer fallback; core
// DEPTH_COMPONENT24 needs no extension on WebGL2, and desktop GL 3.3
// accepts the same upload). Used by the web branch of loadDepthTexture.
extern fn glGenTextures(n: c_int, ids: [*]c_uint) void;
extern fn glBindTexture(target: c_uint, id: c_uint) void;
extern fn glTexImage2D(target: c_uint, level: c_int, internal: c_int, w: c_int, h: c_int, border: c_int, format: c_uint, typ: c_uint, pixels: ?*const anyopaque) void;
extern fn glTexParameteri(target: c_uint, pname: c_uint, param: c_int) void;
const gl_texture_2d: c_uint = 0x0DE1;
const gl_texture0: c_uint = 0x84C0;
const gl_depth_component: c_uint = 0x1902;
const gl_depth_component24: c_int = 0x81A6;
const gl_unsigned_int: c_uint = 0x1405;
const gl_nearest: c_uint = 0x2600;
const gl_min_filter: c_uint = 0x2801; // GL_TEXTURE_MIN_FILTER (0x2601 is GL_LINEAR!)
const gl_mag_filter: c_uint = 0x2800;
const gl_clamp_to_edge: c_int = 0x812F;
const gl_wrap_s: c_uint = 0x2802;
const gl_wrap_t: c_uint = 0x2803;

extern fn glActiveTexture(unit: c_uint) void;
const gl_depth_component_f: c_uint = 0x1902;
const gl_float_t: c_uint = 0x1406;
const gl_none: c_uint = 0x0000;
extern fn glReadBuffer(mode: c_uint) void;
extern fn glReadPixels(x: c_int, y: c_int, w: c_int, h: c_int, format: c_uint, t: c_uint, data: *anyopaque) void;
extern fn glGetError() c_uint;

fn loadDepthTexture(size: c_int) c_uint {
    if (es2) {
        var ids = [1]c_uint{0};
        glGenTextures(1, &ids);
        const id = ids[0];
        glBindTexture(gl_texture_2d, id);
        glTexImage2D(gl_texture_2d, 0, gl_depth_component24, size, size, 0, gl_depth_component, gl_unsigned_int, null);
        glTexParameteri(gl_texture_2d, gl_min_filter, gl_nearest);
        glTexParameteri(gl_texture_2d, gl_mag_filter, gl_nearest);
        glTexParameteri(gl_texture_2d, gl_wrap_s, gl_clamp_to_edge);
        glTexParameteri(gl_texture_2d, gl_wrap_t, gl_clamp_to_edge);
        return id;
    }
    return rlLoadTextureDepth(size, size, false);
}

pub const Pass = struct {
    fbo: c_uint,
    depth_tex: c_uint,
    depth_shader: rl.Shader,
    size: c_int,
    alpha_cutoff: f32,

    // Needs a live GL context (after InitWindow). An incomplete FBO is
    // an error so callers can degrade to shadowless like shadow-boxes'
    // web fallback.
    pub fn init(settings: Settings) Error!Pass {
        const fbo = rlLoadFramebuffer();
        if (fbo == 0) return error.FboFailed;
        errdefer rlUnloadFramebuffer(fbo);
        const depth_tex = loadDepthTexture(settings.size);
        if (depth_tex == 0) return error.FboFailed;
        rlFramebufferAttach(fbo, depth_tex, attach_depth, attach_tex2d, 0);
        if (!rlFramebufferComplete(fbo)) return error.FboIncomplete;
        const shader: rl.Shader = if (es2)
            rl.LoadShaderFromMemory(vs_es2.ptr, fs_es2.ptr)
        else
            rl.LoadShaderFromMemory(vs_gl33.ptr, fs_gl33.ptr);
        if (shader.id == 0 or shader.id == rlGetShaderIdDefault()) return error.FboFailed;
        rl.SetShaderValue(shader, rl.GetShaderLocation(shader, "alphaCutoff"), &settings.alpha_cutoff, rl.SHADER_UNIFORM_FLOAT);
        return .{
            .fbo = fbo,
            .depth_tex = depth_tex,
            .depth_shader = shader,
            .size = settings.size,
            .alpha_cutoff = settings.alpha_cutoff,
        };
    }

    pub fn deinit(self: *const Pass) void {
        rl.UnloadShader(self.depth_shader);
        rlUnloadFramebuffer(self.fbo);
    }

    /// Binds the FBO, clears it and installs the light camera. Returns
    /// the light VP: captured from the matrices BeginMode3D installed,
    /// with a square ortho (tight near/far) forced via
    /// rlSetMatrixProjection — BeginMode3D alone would pick the aspect
    /// and raylib's far default from the window framebuffer; this
    /// capture forces a tight square ortho and full depth resolution.
    pub fn begin(self: *const Pass, caster: Caster) rl.Matrix {
        const to_target: [3]f32 = .{
            caster.target[0] - caster.pos[0],
            caster.target[1] - caster.pos[1],
            caster.target[2] - caster.pos[2],
        };
        const l = @sqrt(dot3(to_target, to_target));
        const proj = switch (caster.kind) {
            .ortho => blk: {
                const half = caster.fovy / 2.0;
                break :blk rm.MatrixOrtho(-half, half, -half, half, @max(0.01, l - half), l + half);
            },
            .perspective => rm.MatrixPerspective(std.math.degreesToRadians(caster.fovy), 1.0, caster.near, caster.far),
        };

        rlEnableFramebuffer(self.fbo);
        rlClearColor(255, 255, 255, 255);
        rlClearScreenBuffers();
        // The 2D path leaves depth testing off between frames; without
        // this the depth pass rasterizes last-draw-wins garbage and the
        // map disagrees with the compare.
        rlEnableDepthTest();
        rlViewport(0, 0, self.size, self.size);
        // A near-vertical view direction is parallel to world up: the
        // look-at degenerates (cross(up, dir) ~ 0) and kills the map.
        // Aiming down is the coverage pattern for wide casters, so fall
        // back to a horizontal up instead.
        var up: [3]f32 = .{ 0, 1, 0 };
        if (dot3(to_target, to_target) < 3.0 * to_target[1] * to_target[1]) up = .{ 0, 0, -1 };
        rl.BeginMode3D(.{
            .position = .{ .x = caster.pos[0], .y = caster.pos[1], .z = caster.pos[2] },
            .target = .{ .x = caster.target[0], .y = caster.target[1], .z = caster.target[2] },
            .up = .{ .x = up[0], .y = up[1], .z = up[2] },
            .fovy = caster.fovy,
            .projection = rl.CAMERA_ORTHOGRAPHIC,
        });
        const proj_rl: rl.Matrix = @as(*const rl.Matrix, @ptrCast(&proj)).*;
        rlSetMatrixProjection(proj_rl);
        const view = rlGetMatrixModelview();
        const view_rm: rm.Matrix = @as(*const rm.Matrix, @ptrCast(&view)).*;
        const light_vp = rm.MatrixMultiply(view_rm, proj);
        return @as(*const rl.Matrix, @ptrCast(&light_vp)).*;
    }

    pub fn end(self: *const Pass) void {
        _ = self;
        rlDrawRenderBatchActive();
        rl.EndMode3D();
        rlDisableFramebuffer();
        rlViewport(0, 0, rl.GetScreenWidth(), rl.GetScreenHeight());
    }

    /// Binds the FBO for readback diagnostics. Returns the depth at the
    /// map center (raw-GL readback must run INSIDE the binding —
    /// shadow-boxes' lesson); ~0 means empty, < 1 means geometry.
    /// Depth-only FBOs sample with READ_BUFFER NONE — without it Firefox
    /// refuses the call ("READ_BUFFER attachment is not defined"),
    /// Chrome just returns 0.
    pub fn readCenter(self: *const Pass) f32 {
        // Drain stale errors first so the check reflects this readback.
        _ = glGetError();
        rlEnableFramebuffer(self.fbo);
        glReadBuffer(gl_none);
        var d: f32 = 0;
        glReadPixels(@divTrunc(self.size, 2), @divTrunc(self.size, 2), 1, 1, gl_depth_component_f, gl_float_t, @ptrCast(&d));
        rlDisableFramebuffer();
        // Chromium's WebGL2 rejects the DEPTH_COMPONENT readback (the
        // buffer stays 0); callers should treat a GL error as n/a.
        return if (glGetError() != 0) -1 else d;
    }

    /// Binds the depth map for the lit shader's `shadowMap` sampler,
    /// outside raylib's batch (its registration is wiped by every flush;
    /// a GL-level unit-1 binding persists and raylib never touches
    /// unit 1 — the shadow-boxes pattern).
    pub fn bindSampler(self: *const Pass, shader: rl.Shader, sampler_loc: c_int) void {
        glActiveTexture(gl_texture0 + 1);
        glBindTexture(gl_texture_2d, self.depth_tex);
        _ = rlEnableShader(shader.id);
        var unit: c_int = 1;
        rlSetUniform(sampler_loc, &unit, rl.SHADER_UNIFORM_SAMPLER2D, 1);
    }
};

fn dot3(a: [3]f32, b: [3]f32) f32 {
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}

// FABULA_SHADOWS=0 forces the pass off for enabled casters. Native apps
// read the shell; web bundles read Module.ENV (the page can bake
// FABULA_SHADOWS=0 in at build time — minshell leaves it unset).
pub fn knobEnabled() bool {
    return parseKnob(getenv("FABULA_SHADOWS"));
}

extern fn getenv(name: [*:0]const u8) ?[*:0]u8;

fn parseKnob(value: ?[*:0]u8) bool {
    const v = value orelse return true;
    return !std.mem.eql(u8, std.mem.span(v), "0");
}

test "caster frames the bounds along the to-light direction" {
    const s = Settings{};
    // Unit cube at the origin, light towards +z.
    const c = Caster.fromBounds(.{ 0, 0, 1 }, .{ -1, -1, -1 }, .{ 1, 1, 1 }, s);
    try std.testing.expectEqual([3]f32{ 0, 0, 5 }, c.pos);
    try std.testing.expectEqual(@as(f32, 4.0), c.fovy);

    // Non-unit, non-axis direction: normalized, light past the target.
    const dir = norm(.{ 0.28, 0.55, 0.9 });
    const min: [3]f32 = .{ 10, 0, 0 };
    const max: [3]f32 = .{ 12, 2, 2 };
    const off = Caster.fromBounds(.{ 0.28, 0.55, 0.9 }, min, max, s);
    for (off.dir, dir) |a, b| try std.testing.expectApproxEqAbs(b, a, 1e-6);
    const target: [3]f32 = .{ 11, 1, 1 };
    for (off.pos, 0..) |p, i|
        try std.testing.expectApproxEqAbs(target[i] + dir[i] * 5.0, p, 1e-5);
}

test "knob: unset or any value but 0 keeps shadows on" {
    try std.testing.expect(parseKnob(null));
    try std.testing.expect(parseKnob(@constCast("1")));
    try std.testing.expect(parseKnob(@constCast("")));
    try std.testing.expect(!parseKnob(@constCast("0")));
}

test "spot caster frames from the bulb through the target" {
    const c = Caster.fromSpot(.{ 6, 8, 0 }, .{ 0, 0, 0 }, 45.0, 24.0);
    try std.testing.expectEqual(@backingInt(c.kind), 1); // perspective
    const dir = norm(.{ -6, -8, 0 });
    for (c.dir, dir) |a, b| try std.testing.expectApproxEqAbs(b, a, 1e-6);
    // Far must exceed the lit range generously or the ground clips.
    try std.testing.expectApproxEqAbs(@as(f32, 48.0), c.far, 1e-5);
}
