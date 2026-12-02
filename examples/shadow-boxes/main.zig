// Phase 1 follow-up: real shadow mapping demo. A dark room of boxes
// under a moving spotlight with one shadow map — the shadow pass the
// light budget's single shadow-caster slot refers to. Proves the depth
// FBO + depth-texture compare technique on GL 3.3 and WebGL2 before
// the engine render system adopts it.
// Headless verification: FABULA_SHOT=<frames>,<path.png>.
const std = @import("std");
const rl = @import("raylib_h");
const camera_mod = @import("camera");
const render_stats = @import("render_stats");
const em_alloc = @import("em_alloc");
const rm = @import("raymath");

// raymath declares its own (layout-identical) Matrix struct.
fn toRl(m: rm.Matrix) rl.Matrix {
    return @bitCast(m);
}

extern fn getenv(name: [*:0]const u8) ?[*:0]u8;

fn targetFps() c_int {
    const v = getenv("FABULA_MAXFPS") orelse return 60;
    return std.fmt.parseInt(c_int, std.mem.span(v), 10) catch 60;
}
fn envFlag(name: [*:0]const u8) bool {
    const v = getenv(name) orelse return false;
    return std.mem.eql(u8, std.mem.span(v), "1");
}

const Shot = struct { frames: usize, path: [:0]const u8 };
fn nativeShotArgs() ?Shot {
    const v = getenv("FABULA_SHOT") orelse return null;
    const text = std.mem.span(v);
    const comma = std.mem.indexOfScalar(u8, text, ',') orelse return null;
    const frames = std.fmt.parseInt(usize, text[0..comma], 10) catch return null;
    return .{ .frames = frames, .path = text[comma + 1 ..] };
}

// rlgl fns compiled into raylib but absent from raylib.h.
extern fn rlEnableFramebuffer(id: c_uint) void;
extern fn rlDisableFramebuffer() void;
extern fn rlClearScreenBuffers() void;
extern fn rlClearColor(r: u8, g: u8, b: u8, a: u8) void;
extern fn rlUnloadFramebuffer(id: c_uint) void;
extern fn rlFramebufferComplete(id: c_uint) bool;
extern fn rlLoadFramebuffer() c_uint;
extern fn rlLoadTextureDepth(w: c_int, h: c_int, use_render_buffer: bool) c_uint;
extern fn rlFramebufferAttach(id: c_uint, tex_id: c_uint, attach_type: c_int, tex_type: c_int, mip: c_int) void;
extern fn rlLoadTexture(data: ?*const anyopaque, w: c_int, h: c_int, format: c_int, mipmaps: c_int) c_uint;
extern fn rlReadTexturePixels(id: c_uint, w: c_int, h: c_int, format: c_int) ?[*]u8;
extern fn free(ptr: ?*anyopaque) void;
extern fn rlEnableDepthTest() void;
extern fn rlEnableShader(id: c_uint) void;
extern fn glActiveTexture(unit: c_uint) void;
extern fn glBindTexture(target: c_uint, id: c_uint) void;
extern fn rlSetUniform(loc: c_int, value: ?*const anyopaque, uniform_type: c_int, count: c_int) void;
extern fn glReadPixels(x: c_int, y: c_int, w: c_int, h: c_int, format: c_uint, t: c_uint, data: *anyopaque) void;
extern fn rlUnloadTexture(id: c_uint) void;
extern fn rlViewport(x: c_int, y: c_int, w: c_int, h: c_int) void;
extern fn rlDrawRenderBatchActive() void;
extern fn rlSetMatrixProjection(mat: rl.Matrix) void;
extern fn rlActiveTextureSlot(slot: c_int) void;
extern fn rlEnableTexture(id: c_uint) void;
// rlgl.h framebuffer attachment enums.
const attach_depth: c_int = 100;
const attach_tex2d: c_int = 100;
// rcamera.h fns (compiled via rcore.c, not declared in raylib.h).
extern fn GetCameraViewMatrix(camera: *const rl.Camera) rl.Matrix;
extern fn GetCameraProjectionMatrix(camera: *const rl.Camera, aspect: f32) rl.Matrix;

fn sub(a: [3]f32, b: [3]f32) [3]f32 {
    return .{ a[0] - b[0], a[1] - b[1], a[2] - b[2] };
}
fn cross(a: [3]f32, b: [3]f32) [3]f32 {
    return .{ a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0] };
}
fn dot(a: [3]f32, b: [3]f32) f32 {
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}
fn norm(a: [3]f32) [3]f32 {
    const l = dot(a, a);
    return if (l > 0) .{ a[0] / @sqrt(l), a[1] / @sqrt(l), a[2] / @sqrt(l) } else a;
}

// Dark scene: near-black ambient + faint moonlight; the moving warm
// spotlight is the only real light and the single shadow-caster. The
// spotlight shader samples the depth FBO (compare z vs stored depth).
const vs_gl33 =
    \\#version 330
    \\in vec3 vertexPosition;
    \\in vec3 vertexNormal;
    \\uniform mat4 mvp;
    \\uniform mat4 matModel;
    \\uniform mat4 matNormal;
    \\out vec3 fragNormal;
    \\out vec3 fragPos;
    \\void main() {
    \\    fragNormal = vec3(matNormal * vec4(vertexNormal, 1.0));
    \\    fragPos = vec3(matModel * vec4(vertexPosition, 1.0));
    \\    gl_Position = mvp * vec4(vertexPosition, 1.0);
    \\}
;

const fs_gl33 =
    \\#version 330
    \\in vec3 fragNormal;
    \\in vec3 fragPos;
    \\out vec4 finalColor;
    \\uniform sampler2D shadowMap;
    \\uniform float dbg;
    \\uniform float shadowEnabled;
    \\uniform mat4 lightVP;
    \\uniform float shadowBias;
    \\uniform vec3 spotPos;
    \\uniform vec3 spotDir;
    \\uniform vec4 spotColor;
    \\uniform float spotRange;
    \\uniform vec2 spotAngles;
    \\uniform vec3 lightDir;
    \\uniform vec4 lightColor;
    \\uniform vec4 ambient;
    \\void main() {
    \\    vec3 n = normalize(fragNormal);
    \\    vec3 lit = ambient.rgb + lightColor.rgb * max(dot(n, normalize(lightDir)), 0.0);
    \\    vec3 L = spotPos - fragPos;
    \\    float d = length(L);
    \\    vec3 Ldir = L / max(d, 0.0001);
    \\    float atten = max(0.0, 1.0 - d / spotRange);
    \\    atten *= atten;
    \\    float cone = dot(-Ldir, spotDir);
    \\    float spot = smoothstep(spotAngles.y, spotAngles.x, cone);
    \\    vec4 lw = lightVP * vec4(fragPos, 1.0);
    \\    vec3 sc = lw.xyz / lw.w * 0.5 + 0.5;
    \\    float inside = (sc.x > 0.0 && sc.x < 1.0 && sc.y > 0.0 && sc.y < 1.0 && sc.z < 1.0) ? 1.0 : 0.0;
    \\    float depth = texture(shadowMap, sc.xy).r;
    \\    if (dbg > 0.5) {
    \\        finalColor = vec4(inside, depth * 4.0 - 3.0, sc.z * 4.0 - 3.0, 1.0);
    \\        return;
    \\    }
    \\    if (spot > 0.0 && atten > 0.0) {
    \\        float slope = 1.0 - max(dot(n, Ldir), 0.0);
    \\        float biasTerm = shadowBias + shadowBias * slope * 3.0;
    \\        float shadow = shadowEnabled * mix(1.0, (sc.z - biasTerm < depth) ? 1.0 : 0.1, inside) + (1.0 - shadowEnabled);
    \\        lit += spotColor.rgb * spotColor.a * max(dot(n, Ldir), 0.0) * atten * spot * shadow;
    \\    }
    \\    finalColor = vec4(lit, 1.0);
    \\}
;

const vs_es2 =
    \\#version 100
    \\precision highp float;
    \\attribute vec3 vertexPosition;
    \\attribute vec3 vertexNormal;
    \\uniform mat4 mvp;
    \\uniform mat4 matModel;
    \\uniform mat4 matNormal;
    \\varying vec3 fragNormal;
    \\varying vec3 fragPos;
    \\void main() {
    \\    fragNormal = vec3(matNormal * vec4(vertexNormal, 1.0));
    \\    fragPos = vec3(matModel * vec4(vertexPosition, 1.0));
    \\    gl_Position = mvp * vec4(vertexPosition, 1.0);
    \\}
;

const fs_es2 =
    \\#version 100
    \\precision highp float;
    \\varying vec3 fragNormal;
    \\varying vec3 fragPos;
    \\uniform sampler2D shadowMap;
    \\uniform float dbg;
    \\uniform float shadowEnabled;
    \\uniform mat4 lightVP;
    \\uniform float shadowBias;
    \\uniform vec3 spotPos;
    \\uniform vec3 spotDir;
    \\uniform vec4 spotColor;
    \\uniform float spotRange;
    \\uniform vec2 spotAngles;
    \\uniform vec3 lightDir;
    \\uniform vec4 lightColor;
    \\uniform vec4 ambient;
    \\void main() {
    \\    vec3 n = normalize(fragNormal);
    \\    vec3 lit = ambient.rgb + lightColor.rgb * max(dot(n, normalize(lightDir)), 0.0);
    \\    vec3 L = spotPos - fragPos;
    \\    float d = length(L);
    \\    vec3 Ldir = L / max(d, 0.0001);
    \\    float atten = max(0.0, 1.0 - d / spotRange);
    \\    atten *= atten;
    \\    float cone = dot(-Ldir, spotDir);
    \\    float spot = smoothstep(spotAngles.y, spotAngles.x, cone);
    \\    vec4 lw = lightVP * vec4(fragPos, 1.0);
    \\    vec3 sc = lw.xyz / lw.w * 0.5 + 0.5;
    \\    float inside = (sc.x > 0.0 && sc.x < 1.0 && sc.y > 0.0 && sc.y < 1.0 && sc.z < 1.0) ? 1.0 : 0.0;
    \\    float depth = texture2D(shadowMap, sc.xy).r;
    \\    if (dbg > 0.5) {
    \\        gl_FragColor = vec4(inside, depth * 4.0 - 3.0, sc.z * 4.0 - 3.0, 1.0);
    \\        return;
    \\    }
    \\    if (spot > 0.0 && atten > 0.0) {
    \\        float slope = 1.0 - max(dot(n, Ldir), 0.0);
    \\        float biasTerm = shadowBias + shadowBias * slope * 3.0;
    \\        float shadow = shadowEnabled * mix(1.0, (sc.z - biasTerm < depth) ? 1.0 : 0.1, inside) + (1.0 - shadowEnabled);
    \\        lit += spotColor.rgb * spotColor.a * max(dot(n, Ldir), 0.0) * atten * spot * shadow;
    \\    }
    \\    gl_FragColor = vec4(lit, 1.0);
    \\}
;

const es2 = @import("builtin").cpu.arch.isWasm();

const shadow_size = 1024;
const light_fovy = 45.0; // spotlight cone, matches the light camera

const Box = struct {
    pos: [3]f32,
    size: [3]f32,
    yaw: f32,
};

// The room: floor + walls implicit (out of light range) and 12 boxes.
const boxes = [_]Box{
    .{ .pos = .{ -3, 1.5, -2 }, .size = .{ 3, 3, 3 }, .yaw = 0.2 },
    .{ .pos = .{ 2.5, 1.0, -3.5 }, .size = .{ 2, 2, 2 }, .yaw = 0.5 },
    .{ .pos = .{ 4.5, 2.25, 1.5 }, .size = .{ 4.5, 4.5, 4.5 }, .yaw = 0.1 },
    .{ .pos = .{ -2, 0.75, 3.0 }, .size = .{ 1.5, 1.5, 1.5 }, .yaw = 0.9 },
    .{ .pos = .{ 0.5, 0.5, -5.0 }, .size = .{ 1, 1, 1 }, .yaw = 0.3 },
    .{ .pos = .{ -5.5, 1.0, 0.5 }, .size = .{ 2, 2, 2 }, .yaw = 0.7 },
    .{ .pos = .{ 1.0, 0.6, 4.5 }, .size = .{ 1.2, 1.2, 1.2 }, .yaw = 1.2 },
    .{ .pos = .{ 3.5, 0.9, -0.5 }, .size = .{ 1.8, 1.8, 1.8 }, .yaw = 0.15 },
    .{ .pos = .{ -4.5, 2.0, -4.0 }, .size = .{ 4, 4, 4 }, .yaw = 0.45 },
    .{ .pos = .{ 5.5, 0.5, 4.5 }, .size = .{ 1, 1, 1 }, .yaw = 0.6 },
    .{ .pos = .{ -1.0, 0.4, 6.0 }, .size = .{ 0.8, 0.8, 0.8 }, .yaw = 0.25 },
    .{ .pos = .{ 6.0, 0.75, -3.0 }, .size = .{ 1.5, 1.5, 1.5 }, .yaw = 0.85 },
};

fn run() !void {
    var range: f32 = 24.0; // spotlight world-space falloff
    _ = &range;
    const shot = nativeShotArgs();
    const width: c_int = 960;
    const height: c_int = 600;
    const is_wasm = es2;

    rl.SetConfigFlags(rl.FLAG_MSAA_4X_HINT);
    rl.InitWindow(width, height, "fabula shadow-boxes");
    defer rl.CloseWindow();
    rl.SetTargetFPS(targetFps());

    // Depth-only FBO for the spotlight's shadow map. A dummy color
    // attachment keeps the FBO complete on desktop GL (draw buffer
    // defaults to a missing GL_COLOR_ATTACHMENT0) and on WebGL2 alike.
    // Desktop gets a depth texture (sampleable); raylib's web path
    // falls back to a depth renderbuffer, which cannot attach as a
    // texture — there shadows degrade to a shadowless light rather
    // than a broken frame.
    const r8g8b8a8: c_int = 7; // PIXELFORMAT_UNCOMPRESSED_R8G8B8A8
    const shadow_fbo = rlLoadFramebuffer();
    const shadow_color_id = rlLoadTexture(null, shadow_size, shadow_size, r8g8b8a8, 1);
    const shadow_tex_id = rlLoadTextureDepth(shadow_size, shadow_size, false);
    rlFramebufferAttach(@intCast(shadow_fbo), shadow_color_id, 0, attach_tex2d, 0); // color 0
    rlFramebufferAttach(@intCast(shadow_fbo), shadow_tex_id, attach_depth, attach_tex2d, 0);
    var shadow_enabled: f32 = 1.0;
    if (!rlFramebufferComplete(@intCast(shadow_fbo))) {
        // Depth is a renderbuffer (web fallback): attach as such and
        // disable the shadow term; the light stays shadowless.
        rlFramebufferAttach(@intCast(shadow_fbo), 0, attach_depth, attach_tex2d, 0);
        rlFramebufferAttach(@intCast(shadow_fbo), shadow_tex_id, attach_depth, 200, 0); // RL_ATTACHMENT_RENDERBUFFER
        if (!rlFramebufferComplete(@intCast(shadow_fbo))) return error.ShadowFboFailed;
        shadow_enabled = 0.0;
    }
    defer rlUnloadFramebuffer(@intCast(shadow_fbo));

    // Ground + boxes as CPU meshes uploaded once.
    var ground_mesh = rl.GenMeshPlane(30, 30, 1, 1);
    rl.UploadMesh(&ground_mesh, false);
    const box_sources = try em_alloc.allocator.alloc(rl.Mesh, boxes.len);
    defer {
        for (box_sources) |*m| rl.UnloadMesh(m.*);
        em_alloc.allocator.free(box_sources);
    }
    for (boxes, 0..) |b, i| {
        box_sources[i] = rl.GenMeshCube(b.size[0], b.size[1], b.size[2]);
        rl.UploadMesh(&box_sources[i], false);
    }

    const spot = litShader();
    if (spot.id == 0) return error.ShaderLoadFailed;
    defer rl.UnloadShader(spot);
    const dark_ambient = [4]f32{ 0.045, 0.05, 0.06, 1.0 };
    const faint_dir = [3]f32{ 0.25, 1.0, 0.35 };
    const faint_color = [4]f32{ 0.05, 0.055, 0.06, 1.0 };
    const spot_color = [4]f32{ 1.0, 0.9, 0.75, 1.7 };
    const bias: f32 = 0.0009; // small NDC base; slope term below fights acne
    const half_cone = light_fovy / 2.0;
    const inner_cos: f32 = @cos(half_cone * 0.8);
    const outer_cos: f32 = @cos(half_cone * 0.97);
    rl.SetShaderValue(spot, rl.GetShaderLocation(spot, "ambient"), &dark_ambient, rl.SHADER_UNIFORM_VEC4);
    rl.SetShaderValue(spot, rl.GetShaderLocation(spot, "lightDir"), &faint_dir, rl.SHADER_UNIFORM_VEC3);
    rl.SetShaderValue(spot, rl.GetShaderLocation(spot, "lightColor"), &faint_color, rl.SHADER_UNIFORM_VEC4);
    rl.SetShaderValue(spot, rl.GetShaderLocation(spot, "shadowBias"), &bias, rl.SHADER_UNIFORM_FLOAT);
    rl.SetShaderValue(spot, rl.GetShaderLocation(spot, "spotColor"), &spot_color, rl.SHADER_UNIFORM_VEC4);
    rl.SetShaderValue(spot, rl.GetShaderLocation(spot, "spotRange"), &range, rl.SHADER_UNIFORM_FLOAT);
    const angles = [2]f32{ inner_cos, outer_cos };
    rl.SetShaderValueV(spot, rl.GetShaderLocation(spot, "spotAngles"), &angles, rl.SHADER_UNIFORM_VEC2, 1);

    rl.SetShaderValue(spot, rl.GetShaderLocation(spot, "shadowEnabled"), &shadow_enabled, rl.SHADER_UNIFORM_FLOAT);
    var dbg: f32 = if (envFlag("FABULA_SHADOWDBG")) 1.0 else 0.0;
    rl.SetShaderValue(spot, rl.GetShaderLocation(spot, "dbg"), &dbg, rl.SHADER_UNIFORM_FLOAT);
    const shadow_loc = rl.GetShaderLocation(spot, "shadowMap");
    const lightvp_loc = rl.GetShaderLocation(spot, "lightVP");
    const spot_pos_loc = rl.GetShaderLocation(spot, "spotPos");
    const spot_dir_loc = rl.GetShaderLocation(spot, "spotDir");

    var stats = render_stats.State{};
    stats.setMeshes(1 + boxes.len);

    var orbit = camera_mod.Orbit{};
    orbit.frame(.{ 0, 2, 0 }, 22.0);
    var cam = rl.Camera{
        .position = v3of(orbit.position()),
        .target = .{ .x = 0, .y = 2, .z = 0 },
        .up = .{ .x = 0, .y = 1, .z = 0 },
        .fovy = 45.0,
        .projection = rl.CAMERA_PERSPECTIVE,
    };
    var light_cam = rl.Camera{
        .position = .{ .x = 6, .y = 10, .z = 6 },
        .target = .{ .x = 0, .y = 0, .z = 0 },
        .up = .{ .x = 0, .y = 1, .z = 0 },
        .fovy = light_fovy,
        .projection = rl.CAMERA_PERSPECTIVE,
    };

    var frames: usize = 0;
    while (!rl.WindowShouldClose()) {
        stats.beginFrame();
        if (rl.IsMouseButtonDown(rl.MOUSE_BUTTON_LEFT)) {
            const d = rl.GetMouseDelta();
            orbit.rotate(d.x, d.y);
        }
        orbit.zoom(rl.GetMouseWheelMove());
        cam.position = v3of(orbit.position());

        // Spotlight orbits the room, always aimed at the center.
        const t: f32 = @floatCast(rl.GetTime() * 0.55);
        const sp = [3]f32{ 6.5 * @cos(t), 7.0, 6.5 * @sin(t) };
        const sdir = norm(.{ 0 - sp[0], 0 - sp[1], 0 - sp[2] });
        rl.SetShaderValue(spot, spot_pos_loc, &sp, rl.SHADER_UNIFORM_VEC3);
        rl.SetShaderValue(spot, spot_dir_loc, &sdir, rl.SHADER_UNIFORM_VEC3);
        const proj = rm.MatrixPerspective(std.math.degreesToRadians(@as(f64, light_fovy)), 1.0, 0.1, range * 1.5);
        light_cam.position = v3of(sp);
        const view = rm.MatrixLookAt(.{ .x = sp[0], .y = sp[1], .z = sp[2] }, .{ .x = 0, .y = 0, .z = 0 }, .{ .x = 0, .y = 1, .z = 0 });
        const light_vp = toRl(rm.MatrixMultiply(view, proj));
        rl.SetShaderValueMatrix(spot, lightvp_loc, light_vp);

        // Shadow pass: depth-only, from the light. The compare matrix
        // above matches because both use this same projection.
        rlEnableFramebuffer(@intCast(shadow_fbo));
        rlClearColor(255, 255, 255, 255);
        rlClearScreenBuffers();
        rlViewport(0, 0, shadow_size, shadow_size);
        rl.BeginMode3D(light_cam);
        rlSetMatrixProjection(toRl(proj));
        rlEnableDepthTest();
        const default_mat = rl.LoadMaterialDefault();
        rl.DrawMesh(ground_mesh, default_mat, toRl(rm.MatrixIdentity()));
        for (boxes, 0..) |b, i| {
            const model = rm.MatrixMultiply(rm.MatrixTranslate(b.pos[0], b.pos[1], b.pos[2]), rm.MatrixRotateY(b.yaw));
            rl.DrawMesh(box_sources[i], default_mat, toRl(model));
        }
        rl.EndMode3D();
        rlDrawRenderBatchActive();
        // Raw-GL depth readback stays available for diagnostics: bind
        // the FBO, glReadPixels(0,0,n,n,GL_DEPTH_COMPONENT,GL_FLOAT).
        rlDisableFramebuffer();
        rlViewport(0, 0, rl.GetScreenWidth(), rl.GetScreenHeight());

        rl.BeginDrawing();
        defer rl.EndDrawing();

        rl.ClearBackground(.{ .r = 12, .g = 14, .b = 18, .a = 255 });
        rl.BeginMode3D(cam);
        // Draw the shadow map as unit 1 manually: raylib's batched
        // sampler registration is wiped by every flush, but a GL-level
        // unit binding persists and is never touched at unit 1.
        const gl_texture_1: c_uint = 0x84C1;
        const gl_texture_2d: c_uint = 0x0DE1;
        glActiveTexture(gl_texture_1);
        glBindTexture(gl_texture_2d, shadow_tex_id);
        rlEnableShader(spot.id);
        var unit_one: c_int = 1;
        rlSetUniform(shadow_loc, &unit_one, 12, 1); // SHADER_UNIFORM_SAMPLER2D
        rl.DrawMesh(ground_mesh, litMaterial(spot, .{ .r = 90, .g = 92, .b = 98, .a = 255 }), toRl(rm.MatrixIdentity()));
        for (boxes, 0..) |b, i| {
            const model = rm.MatrixMultiply(rm.MatrixTranslate(b.pos[0], b.pos[1], b.pos[2]), rm.MatrixRotateY(b.yaw));
            rl.DrawMesh(box_sources[i], litMaterial(spot, .{ .r = 140, .g = 110, .b = 84, .a = 255 }), toRl(model));
            stats.recordMesh(@intCast(box_sources[i].triangleCount));
        }
        rl.EndMode3D();

        rl.DrawText("fabula shadow-boxes: dark room + moving spotlight + shadows", 10, 10, 18, rl.SKYBLUE);
        var buf: [64]u8 = undefined;
        const label = try std.fmt.bufPrintZ(&buf, "FPS: {d}", .{rl.GetFPS()});
        rl.DrawText(label.ptr, 10, 34, 18, rl.SKYBLUE);

        stats.endFrame(@intCast(rl.GetFPS()));
        if (!is_wasm and envFlag("FABULA_STATS") and frames % 60 == 0) {
            const s = stats.read();
            std.debug.print("render/stats: fps={d} draw-calls={d} triangles={d} meshes={d} ms/frame={d:.2}\n", .{ s.fps, s.draw_calls, s.triangles, s.meshes, rl.GetFrameTime() * 1000.0 });
        }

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

fn litMaterial(shader: rl.Shader, color: rl.Color) rl.Material {
    var mat = rl.LoadMaterialDefault();
    mat.shader = shader;
    mat.maps[rl.MATERIAL_MAP_DIFFUSE].color = color;
    return mat;
}

fn v3of(p: [3]f32) rl.Vector3 {
    return .{ .x = p[0], .y = p[1], .z = p[2] };
}

pub fn main() void {
    run() catch @panic("shadow-boxes: run failed");
}

fn emscriptenMain(argc: c_int, argv: [*][*:0]u8) callconv(.c) c_int {
    _ = argc;
    _ = argv;
    run() catch @panic("shadow-boxes: run failed");
    return 0;
}
comptime {
    @export(&emscriptenMain, .{ .name = "__main_argc_argv" });
}

fn litShader() rl.Shader {
    if (es2) return rl.LoadShaderFromMemory(vs_es2.ptr, fs_es2.ptr);
    return rl.LoadShaderFromMemory(vs_gl33.ptr, fs_gl33.ptr);
}
