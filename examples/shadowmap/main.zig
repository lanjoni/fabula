// Port of the official raylib [shaders] example "shadowmap rendering"
// (directional light, ortho shadow map, 9-tap PCF). Native and web were
// verified against the original C example compiled with the vendored
// raylib 6.2. Two web-only engine techniques earned in that comparison
// are replicated here (docs/journal.md 2026-12-02):
// 1. The shadow map needs a raw GLES3 depth texture (DEPTH_COMPONENT24)
//    on web: raylib's ES2 helper returns a depth renderbuffer, which
//    cannot attach as a texture, leaving the FBO incomplete.
// 2. The skinned robot.glb meshes ship without TEXCOORD_0; raylib's ES2
//    no-VAO DrawMesh enables the texcoord attribute unconditionally, so
//    those draws bind no buffer and WebGL drops the robot entirely.
//    Zeroed texcoord VBOs replace the desktop VAO default-attribute path.
// Headless verification: FABULA_SHOT=<frames>,<path.png>.
const std = @import("std");
const builtin = @import("builtin");
const rl = @import("raylib_h");
const rm = @import("raymath");
const camera_mod = @import("camera");
const render_stats = @import("render_stats");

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

// Raw GLES entry points for the web depth-texture fix; on web these
// resolve to the same WebGL2 context rlgl drives.
extern fn glGenTextures(n: c_int, ids: [*]c_uint) void;
extern fn glBindTexture(target: c_uint, id: c_uint) void;
extern fn glTexParameteri(target: c_uint, pname: c_uint, param: c_int) void;
extern fn glTexImage2D(target: c_uint, level: c_int, internal: c_int, w: c_int, h: c_int, border: c_int, format: c_uint, typ: c_uint, pixels: ?*const anyopaque) void;
extern fn malloc(size: usize) ?*anyopaque;
extern fn free(ptr: ?*anyopaque) void;
extern fn rlLoadVertexBuffer(data: ?*const anyopaque, size: c_int, dynamic: bool) c_uint;

const gl_texture_2d: c_uint = 0x0DE1;
const gl_depth_component: c_uint = 0x1902;
const gl_depth_component24: c_int = 0x81A6;
const gl_unsigned_int: c_uint = 0x1405;
const gl_nearest: c_int = 0x2600;
const gl_min_filter: c_uint = 0x2801;
const gl_mag_filter: c_uint = 0x2800;
const gl_wrap_s: c_uint = 0x2802;
const gl_wrap_t: c_uint = 0x2803;
const gl_clamp_to_edge: c_int = 0x812F;

// rlgl fns compiled into raylib but absent from raylib.h.
extern fn rlLoadFramebuffer() c_uint;
extern fn rlEnableFramebuffer(id: c_uint) void;
extern fn rlDisableFramebuffer() void;
extern fn rlFramebufferComplete(id: c_uint) bool;
extern fn rlFramebufferAttach(id: c_uint, tex_id: c_uint, attach_type: c_int, tex_type: c_int, mip: c_int) void;
extern fn rlUnloadFramebuffer(id: c_uint) void;
extern fn rlClearColor(r: u8, g: u8, b: u8, a: u8) void;
extern fn rlClearScreenBuffers() void;
extern fn rlViewport(x: c_int, y: c_int, w: c_int, h: c_int) void;
extern fn rlActiveTextureSlot(slot: c_int) void;
extern fn rlEnableTexture(id: c_uint) void;
extern fn rlDisableTexture() void;
extern fn rlEnableShader(id: c_uint) void;
extern fn rlSetUniform(loc: c_int, value: ?*const anyopaque, uniform_type: c_int, count: c_int) void;
extern fn rlDrawRenderBatchActive() void;
extern fn rlLoadTextureDepth(w: c_int, h: c_int, use_render_buffer: bool) c_uint;
extern fn rlGetMatrixModelview() rl.Matrix;
extern fn rlGetMatrixProjection() rl.Matrix;
// rlgl.h framebuffer attachment enums.
const attach_depth: c_int = 100;
const attach_tex2d: c_int = 100;

const is_web = builtin.cpu.arch.isWasm();

const shadow_size: c_int = 1024;
const tex_slot: c_int = 10;

const vs_gl33 =
    \\#version 330
    \\in vec3 vertexPosition;
    \\in vec2 vertexTexCoord;
    \\in vec3 vertexNormal;
    \\in vec4 vertexColor;
    \\uniform mat4 mvp;
    \\uniform mat4 matModel;
    \\uniform mat4 matNormal;
    \\out vec3 fragPosition;
    \\out vec2 fragTexCoord;
    \\out vec4 fragColor;
    \\out vec3 fragNormal;
    \\void main() {
    \\    fragPosition = vec3(matModel*vec4(vertexPosition, 1.0));
    \\    fragTexCoord = vertexTexCoord;
    \\    fragColor = vertexColor;
    \\    fragNormal = normalize(vec3(matNormal*vec4(vertexNormal, 1.0)));
    \\    gl_Position = mvp*vec4(vertexPosition, 1.0);
    \\}
;

const fs_gl33 =
    \\#version 330
    \\in vec3 fragPosition;
    \\in vec2 fragTexCoord;
    \\in vec3 fragNormal;
    \\out vec4 finalColor;
    \\uniform sampler2D texture0;
    \\uniform vec4 colDiffuse;
    \\uniform vec3 lightDir;
    \\uniform vec4 lightColor;
    \\uniform vec4 ambient;
    \\uniform vec3 viewPos;
    \\uniform mat4 lightVP;
    \\uniform sampler2D shadowMap;
    \\uniform int shadowMapResolution;
    \\void main() {
    \\    vec4 texelColor = texture(texture0, fragTexCoord);
    \\    vec3 lightDot = vec3(0.0);
    \\    vec3 normal = normalize(fragNormal);
    \\    vec3 viewD = normalize(viewPos - fragPosition);
    \\    vec3 specular = vec3(0.0);
    \\    vec3 l = -lightDir;
    \\    float NdotL = max(dot(normal, l), 0.0);
    \\    lightDot += lightColor.rgb*NdotL;
    \\    float specCo = 0.0;
    \\    if (NdotL > 0.0) specCo = pow(max(0.0, dot(viewD, reflect(-(l), normal))), 16.0);
    \\    specular += specCo;
    \\    finalColor = (texelColor*((colDiffuse + vec4(specular, 1.0))*vec4(lightDot, 1.0)));
    \\    vec4 fragPosLightSpace = lightVP*vec4(fragPosition, 1);
    \\    fragPosLightSpace.xyz /= fragPosLightSpace.w;
    \\    fragPosLightSpace.xyz = (fragPosLightSpace.xyz + 1.0)/2.0;
    \\    vec2 sampleCoords = fragPosLightSpace.xy;
    \\    float curDepth = fragPosLightSpace.z;
    \\    float bias = max(0.0002*(1.0 - dot(normal, l)), 0.00002) + 0.00001;
    \\    int shadowCounter = 0;
    \\    const int numSamples = 9;
    \\    vec2 texelSize = vec2(1.0/float(shadowMapResolution));
    \\    float sampleDepth0 = texture2D(shadowMap, sampleCoords).r;
    \\    for (int x = -1; x <= 1; x++) {
    \\        for (int y = -1; y <= 1; y++) {
    \\            float sampleDepth = texture(shadowMap, sampleCoords + texelSize*vec2(x, y)).r;
    \\            if (curDepth - bias > sampleDepth) shadowCounter++;
    \\        }
    \\    }
    \\    finalColor = mix(finalColor, vec4(0, 0, 0, 1), float(shadowCounter)/float(numSamples));
    \\    finalColor += texelColor*(ambient/10.0)*colDiffuse;
    \\    finalColor = pow(finalColor, vec4(1.0/2.2));
    \\}
;

const vs_es2 =
    \\#version 100
    \\attribute vec3 vertexPosition;
    \\attribute vec2 vertexTexCoord;
    \\attribute vec3 vertexNormal;
    \\attribute vec4 vertexColor;
    \\uniform mat4 mvp;
    \\uniform mat4 matModel;
    \\uniform mat4 matNormal;
    \\varying vec3 fragPosition;
    \\varying vec2 fragTexCoord;
    \\varying vec4 fragColor;
    \\varying vec3 fragNormal;
    \\void main() {
    \\    fragPosition = vec3(matModel*vec4(vertexPosition, 1.0));
    \\    fragTexCoord = vertexTexCoord;
    \\    fragColor = vertexColor;
    \\    fragNormal = normalize(vec3(matNormal*vec4(vertexNormal, 1.0)));
    \\    gl_Position = mvp*vec4(vertexPosition, 1.0);
    \\}
;

const fs_es2 =
    \\#version 100
    \\precision highp float;
    \\varying vec3 fragPosition;
    \\varying vec2 fragTexCoord;
    \\varying vec3 fragNormal;
    \\uniform sampler2D texture0;
    \\uniform vec4 colDiffuse;
    \\uniform vec3 lightDir;
    \\uniform vec4 lightColor;
    \\uniform vec4 ambient;
    \\uniform vec3 viewPos;
    \\uniform mat4 lightVP;
    \\uniform sampler2D shadowMap;
    \\uniform int shadowMapResolution;
    \\void main() {
    \\    vec4 texelColor = texture2D(texture0, fragTexCoord);
    \\    vec3 lightDot = vec3(0.0);
    \\    vec3 normal = normalize(fragNormal);
    \\    vec3 viewD = normalize(viewPos - fragPosition);
    \\    vec3 specular = vec3(0.0);
    \\    vec3 l = -lightDir;
    \\    float NdotL = max(dot(normal, l), 0.0);
    \\    lightDot += lightColor.rgb*NdotL;
    \\    float specCo = 0.0;
    \\    if (NdotL > 0.0) specCo = pow(max(0.0, dot(viewD, reflect(-(l), normal))), 16.0);
    \\    specular += specCo;
    \\    vec4 finalColor = (texelColor*((colDiffuse + vec4(specular, 1.0))*vec4(lightDot, 1.0)));
    \\    vec4 fragPosLightSpace = lightVP*vec4(fragPosition, 1);
    \\    fragPosLightSpace.xyz /= fragPosLightSpace.w;
    \\    fragPosLightSpace.xyz = (fragPosLightSpace.xyz + 1.0)/2.0;
    \\    vec2 sampleCoords = fragPosLightSpace.xy;
    \\    float curDepth = fragPosLightSpace.z;
    \\    float bias = max(0.0008*(1.0 - dot(normal, l)), 0.00008);
    \\    int shadowCounter = 0;
    \\    const int numSamples = 9;
    \\    vec2 texelSize = vec2(1.0/float(shadowMapResolution));
    \\    for (int x = -1; x <= 1; x++) {
    \\        for (int y = -1; y <= 1; y++) {
    \\            float sampleDepth = texture2D(shadowMap, sampleCoords + texelSize*vec2(x, y)).r;
    \\            if (curDepth - bias > sampleDepth) shadowCounter++;
    \\        }
    \\    }
    \\    finalColor = mix(finalColor, vec4(0, 0, 0, 1), float(shadowCounter)/float(numSamples));
    \\    finalColor += texelColor*(ambient/10.0)*colDiffuse;
    \\    finalColor = pow(finalColor, vec4(1.0/2.2));
    \\    gl_FragColor = finalColor;
    \\}
;

const robot_path = if (is_web) "/robot.glb" else "assets/examples/robot.glb";

fn shadowShader() rl.Shader {
    if (is_web) return rl.LoadShaderFromMemory(vs_es2.ptr, fs_es2.ptr);
    return rl.LoadShaderFromMemory(vs_gl33.ptr, fs_gl33.ptr);
}

fn v3(x: f32, y: f32, z: f32) rl.Vector3 {
    return .{ .x = x, .y = y, .z = z };
}
fn v3of(p: [3]f32) rl.Vector3 {
    return .{ .x = p[0], .y = p[1], .z = p[2] };
}
fn toRmV(v: rl.Vector3) rm.Vector3 {
    return .{ .x = v.x, .y = v.y, .z = v.z };
}
// raymath declares its own (layout-identical) Matrix struct.
fn toRlM(m: rm.Matrix) rl.Matrix {
    return @bitCast(m);
}
fn toRmM(m: rl.Matrix) rm.Matrix {
    return @bitCast(m);
}
fn dot(a: [3]f32, b: [3]f32) f32 {
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}
fn norm(a: [3]f32) [3]f32 {
    const l = dot(a, a);
    return .{ a[0] / @sqrt(l), a[1] / @sqrt(l), a[2] / @sqrt(l) };
}
// raymath acting matrices use the GL column-major convention; use the
// committed bindings (rm) for every matrix product, never inline multiplies.

// Zeroed texcoord VBOs for meshes whose glTF data has no TEXCOORD_0
// (desktop covers those with a VAO default attribute value).
fn fixupTexcoords(model: *rl.Model) void {
    for (0..@intCast(model.meshCount)) |i| {
        const mesh = &model.meshes[i];
        if (mesh.vboId == null or mesh.texcoords != null) continue;
        if (mesh.vboId[1] != 0) continue;
        const floats: usize = @intCast(mesh.vertexCount * 2);
        const bytes = floats * @sizeOf(f32);
        const mem = malloc(bytes) orelse @panic("shadowmap: oom");
        const zeros: [*]f32 = @ptrCast(@alignCast(mem));
        @memset(zeros[0..floats], 0);
        mesh.vboId[1] = rlLoadVertexBuffer(mem, @intCast(bytes), false);
        free(mem);
    }
}

// Same scene for both passes: platform, cube, robot, in that order.
const y_up = v3(0, 1, 0);

fn drawScene(platform: *rl.Model, cube: *rl.Model, robot: *rl.Model) void {
    rl.DrawModelEx(platform.*, v3(0, 0, 0), y_up, 0.0, v3(1, 1, 1), rl.BLUE);
    rl.DrawModelEx(cube.*, v3(1.5, 1.0, -1.5), y_up, 0.0, v3(1, 1, 1), rl.WHITE);
    rl.DrawModelEx(robot.*, v3(0, 0.5, 0), y_up, 0.0, v3(1, 1, 1), rl.RED);
}

fn run() void {
    const shot = nativeShotArgs();
    const width: c_int = 800;
    const height: c_int = 450;

    rl.SetConfigFlags(rl.FLAG_MSAA_4X_HINT);
    rl.InitWindow(width, height, "fabula shadowmap");
    defer rl.CloseWindow();
    rl.SetTargetFPS(targetFps());

    const shader = shadowShader();
    defer rl.UnloadShader(shader);
    const view_pos_loc = rl.GetShaderLocation(shader, "viewPos");
    shader.locs[rl.SHADER_LOC_VECTOR_VIEW] = view_pos_loc;
    const light_dir_loc = rl.GetShaderLocation(shader, "lightDir");
    const light_col_loc = rl.GetShaderLocation(shader, "lightColor");
    const lightvp_loc = rl.GetShaderLocation(shader, "lightVP");
    const shadow_map_loc = rl.GetShaderLocation(shader, "shadowMap");
    const resolution_loc = rl.GetShaderLocation(shader, "shadowMapResolution");
    const ambient_loc = rl.GetShaderLocation(shader, "ambient");

    var light_dir: [3]f32 = .{ 0.35, -1.0, -0.35 };
    const light_color = [4]f32{ 1.0, 1.0, 1.0, 1.0 };
    const ambient = [4]f32{ 0.1, 0.1, 0.1, 1.0 };
    const resolution: c_int = shadow_size;
    rl.SetShaderValue(shader, light_col_loc, &light_color, rl.SHADER_UNIFORM_VEC4);
    rl.SetShaderValue(shader, resolution_loc, &resolution, rl.SHADER_UNIFORM_INT);
    rl.SetShaderValue(shader, ambient_loc, &ambient, rl.SHADER_UNIFORM_VEC4);

    var platform = rl.LoadModelFromMesh(rl.GenMeshCube(10.0, 1.0, 10.0));
    defer rl.UnloadModel(platform);
    platform.materials[0].shader = shader;
    var cube = rl.LoadModelFromMesh(rl.GenMeshCube(1.0, 1.0, 1.0));
    defer rl.UnloadModel(cube);
    cube.materials[0].shader = shader;
    var robot = rl.LoadModel(robot_path);
    defer rl.UnloadModel(robot);
    for (0..@intCast(robot.materialCount)) |i| robot.materials[i].shader = shader;
    if (is_web) fixupTexcoords(&robot);

    var anim_count: c_int = 0;
    const anims = rl.LoadModelAnimations(robot_path, &anim_count);
    defer rl.UnloadModelAnimations(anims, anim_count);
    const dance = anims[0];
    var anim_frame: f32 = 0;

    // Depth-only shadow FBO (no color attachment, as in the original).
    // Web branch: raw GLES3 depth texture, since raylib's ES2 helper
    // returns an unusable renderbuffer. rlUnloadFramebuffer deletes the
    // attached texture with the FBO on both paths.
    const shadow_fbo = rlLoadFramebuffer();
    if (shadow_fbo == 0) @panic("shadowmap: fbo failed");
    var depth_tex: c_uint = 0;
    if (is_web) {
        var ids = [1]c_uint{0};
        glGenTextures(1, &ids);
        depth_tex = ids[0];
        glBindTexture(gl_texture_2d, depth_tex);
        glTexImage2D(gl_texture_2d, 0, gl_depth_component24, shadow_size, shadow_size, 0, gl_depth_component, gl_unsigned_int, null);
        glTexParameteri(gl_texture_2d, gl_min_filter, gl_nearest);
        glTexParameteri(gl_texture_2d, gl_mag_filter, gl_nearest);
        glTexParameteri(gl_texture_2d, gl_wrap_s, gl_clamp_to_edge);
        glTexParameteri(gl_texture_2d, gl_wrap_t, gl_clamp_to_edge);
    } else {
        depth_tex = rlLoadTextureDepth(shadow_size, shadow_size, false);
    }
    rlFramebufferAttach(shadow_fbo, depth_tex, attach_depth, attach_tex2d, 0);
    if (!rlFramebufferComplete(shadow_fbo)) @panic("shadowmap: fbo incomplete");
    defer rlUnloadFramebuffer(shadow_fbo);

    var stats = render_stats.State{};
    stats.setMeshes(2 + @as(u32, @intCast(robot.meshCount)));

    // Engine camera drives the view (auto-orbit matches the original's
    // CAMERA_ORBITAL); wheel zoom comes free.
    var orbit = camera_mod.Orbit{ .yaw = 0.785, .pitch = 0.615, .dist = 17.32 };
    var cam = rl.Camera{
        .position = v3of(orbit.position()),
        .target = .{ .x = 0, .y = 0, .z = 0 },
        .up = .{ .x = 0, .y = 1, .z = 0 },
        .fovy = 45.0,
        .projection = rl.CAMERA_PERSPECTIVE,
    };
    // The light camera exists only for BeginMode3D to install the light
    // view/projection matrices (fovy 20 at square aspect = ortho +-10,
    // raylib's default near/far 0.05/4000; matches the original).
    var light_cam = rl.Camera{
        .position = v3(0, 15, 0),
        .target = .{ .x = 0, .y = 0, .z = 0 },
        .up = .{ .x = 0, .y = 1, .z = 0 },
        .fovy = 20.0,
        .projection = rl.CAMERA_ORTHOGRAPHIC,
    };

    var frames: usize = 0;
    while (!rl.WindowShouldClose()) {
        stats.beginFrame();
        const dt = rl.GetFrameTime();
        orbit.yaw += 0.5 * dt; // raylib CAMERA_ORBITAL auto-orbit speed
        orbit.zoom(rl.GetMouseWheelMove());
        cam.position = v3of(orbit.position());
        rl.SetShaderValue(shader, view_pos_loc, &cam.position, rl.SHADER_UNIFORM_VEC3);

        anim_frame = @mod(anim_frame + 1, @as(f32, @floatFromInt(dance.keyframeCount)));
        rl.UpdateModelAnimation(robot, dance, anim_frame);

        // Arrow keys rotate the light (clamped, as in the original).
        const key_speed: f32 = 3.0;
        if (rl.IsKeyDown(rl.KEY_LEFT) and light_dir[0] < 0.6) light_dir[0] += key_speed * dt;
        if (rl.IsKeyDown(rl.KEY_RIGHT) and light_dir[0] > -0.6) light_dir[0] -= key_speed * dt;
        if (rl.IsKeyDown(rl.KEY_UP) and light_dir[2] < 0.6) light_dir[2] += key_speed * dt;
        if (rl.IsKeyDown(rl.KEY_DOWN) and light_dir[2] > -0.6) light_dir[2] -= key_speed * dt;
        light_dir = norm(light_dir);
        rl.SetShaderValue(shader, light_dir_loc, &light_dir, rl.SHADER_UNIFORM_VEC3);

        const light_pos = v3of(.{ -15.0 * light_dir[0], -15.0 * light_dir[1], -15.0 * light_dir[2] });

        // PASS 1: depth from the light's point of view. The shadow map
        // slot is still bound while its FBO is written (as in the
        // original); the sampled value only affects the discarded color
        // output, so the feedback loop is harmless.
        light_cam.position = light_pos;
        rlEnableFramebuffer(shadow_fbo);
        rlClearColor(255, 255, 255, 255);
        rlClearScreenBuffers();
        rlViewport(0, 0, shadow_size, shadow_size);
        rl.BeginMode3D(light_cam);
        // Light VP captured from the matrices BeginMode3D just installed
        // (as in the original C example, which also reads them back after
        // BeginMode3D). Building them separately can silently disagree
        // with the raster: BeginMode3D picks the projection aspect from
        // raylib's window framebuffer size even when the shadow FBO's
        // viewport is square (the manual FBO path never flips raylib into
        // texture mode), so a hand-rolled +-10 ortho displaced every
        // sampled shadow and stretched the maps by the window ratio.
        const light_vp = toRlM(rm.MatrixMultiply(toRmM(rlGetMatrixModelview()), toRmM(rlGetMatrixProjection())));
        rl.SetShaderValueMatrix(shader, lightvp_loc, light_vp);
        drawScene(&platform, &cube, &robot);
        rlDrawRenderBatchActive();
        rl.EndMode3D();
        rlDisableFramebuffer();
        rlViewport(0, 0, rl.GetScreenWidth(), rl.GetScreenHeight());

        // PASS 2: scene from the camera, sampling the shadow map.
        rl.BeginDrawing();
        defer rl.EndDrawing();
        rl.ClearBackground(.{ .r = 245, .g = 245, .b = 245, .a = 255 });
        rlActiveTextureSlot(tex_slot);
        rlEnableTexture(depth_tex);
        rlEnableShader(shader.id);
        rlSetUniform(shadow_map_loc, @ptrCast(&tex_slot), rl.SHADER_UNIFORM_SAMPLER2D, 1);
        rl.BeginMode3D(cam);
        drawScene(&platform, &cube, &robot);
        stats.recordMesh(@intCast(platform.meshes[0].triangleCount));
        stats.recordMesh(@intCast(cube.meshes[0].triangleCount));
        for (0..@intCast(robot.meshCount)) |i| {
            stats.recordMesh(@intCast(robot.meshes[i].triangleCount));
        }
        rl.EndMode3D();
        rlActiveTextureSlot(tex_slot);
        rlDisableTexture();

        rl.DrawText("Use the arrow keys to rotate the light!", 10, 10, 30, rl.RED);
        rl.DrawText("fabula shadowmap (raylib example port: directional PCF)", 10, height - 44, 12, rl.GRAY);
        var buf: [64]u8 = undefined;
        const label = std.fmt.bufPrintZ(&buf, "FPS: {d}", .{rl.GetFPS()}) catch "FPS: ?";
        rl.DrawText(label.ptr, 10, 48, 18, rl.RED);

        stats.endFrame(@intCast(rl.GetFPS()));
        if (!is_web and envFlag("FABULA_STATS") and frames % 60 == 0) {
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

pub fn main() void {
    run();
}

fn emscriptenMain(argc: c_int, argv: [*][*:0]u8) callconv(.c) c_int {
    _ = argc;
    _ = argv;
    run();
    return 0;
}
comptime {
    @export(&emscriptenMain, .{ .name = "__main_argc_argv" });
}
