// Port of the official raylib [shaders] example "shadowmap rendering",
// migrated to the engine shadow modules (docs/journal.md 2026-12-02):
// render_shadow.Pass owns the depth-only FBO, the raw GLES3 depth
// texture (web) and the light frame; lit_shader's fixed-slot shadow
// term replaces the example's custom PCF shader (single-tap compare,
// no specular — this is now the engine default lighting).
// Kept from the port: platform + cube + animated robot.glb, arrow keys
// rotate the light, engine camera auto-orbit, render/stats adapter.
// The robot.glb meshes ship without TEXCOORD_0; zeroed texcoord VBOs
// cover the ES2 no-VAO unconditional texcoord enable (docs/journal.md).
// Headless verification: FABULA_SHOT=<frames>,<path.png>.
const std = @import("std");
const builtin = @import("builtin");
const rl = @import("raylib_h");
const lit_shader = @import("lit_shader");
const render_stats = @import("render_stats");
const render_shadow = @import("render_shadow");
const camera_mod = @import("camera");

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

const is_web = builtin.cpu.arch.isWasm();
const robot_path = if (is_web) "/robot.glb" else "assets/examples/robot.glb";

// Console: stdout reaches the web console through emscripten.
extern fn printf(fmt: [*:0]const u8, ...) c_int;

extern fn malloc(size: usize) ?*anyopaque;
extern fn free(ptr: ?*anyopaque) void;
extern fn rlLoadVertexBuffer(data: ?*const anyopaque, size: c_int, dynamic: bool) c_uint;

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
// Bounds feed the shadow caster frame; generous margins cover the
// animated dance pose.
const scene_min: [3]f32 = .{ -5.5, 0, -5.5 };
const scene_max: [3]f32 = .{ 5.5, 4, 5.5 };
const y_up = rl.Vector3{ .x = 0, .y = 1, .z = 0 };

fn drawScene(platform: *rl.Model, cube: *rl.Model, robot: *rl.Model) void {
    rl.DrawModelEx(platform.*, .{ .x = 0, .y = 0, .z = 0 }, y_up, 0.0, .{ .x = 1, .y = 1, .z = 1 }, rl.BLUE);
    rl.DrawModelEx(cube.*, .{ .x = 1.5, .y = 1.0, .z = -1.5 }, y_up, 0.0, .{ .x = 1, .y = 1, .z = 1 }, rl.WHITE);
    rl.DrawModelEx(robot.*, .{ .x = 0, .y = 0.5, .z = 0 }, y_up, 0.0, .{ .x = 1, .y = 1, .z = 1 }, rl.RED);
}

// PASS 1 helper: swap every material to the engine depth shader, draw,
// restore. The rig's casts_shadow flag decides whether the pass runs;
// render/stats keeps counting the scene pass only.
// shadow uniforms upload EVERY frame: the arrow keys move the light, so
// a set-once latch leaves the compare matrix stale while the depth map
// re-rasterizes (the set-once trap only suits static lights).
fn shadowPass(platform: *rl.Model, cube: *rl.Model, robot: *rl.Model, pass: *const render_shadow.Pass, caster: render_shadow.Caster, lit: rl.Shader, locs: lit_shader.ShadowLocs, first: *bool) void {
    const models = [_]*rl.Model{ platform, cube, robot };
    for (models) |model| {
        for (0..@intCast(model.materialCount)) |i|
            model.materials[i].shader = pass.depth_shader;
    }
    const light_vp = pass.begin(caster);
    drawScene(platform, cube, robot);
    pass.end();
    for (models) |model| {
        for (0..@intCast(model.materialCount)) |i|
            model.materials[i].shader = lit;
    }
    lit_shader.setShadow(lit, locs, light_vp, (render_shadow.Settings{}).bias, true);
    if (!first.*) {
        first.* = true;
        // Depth map self-check: an empty (1.0) center means the pass
        // drew nothing; -1 = readback unsupported (web).
        const dc = pass.readCenter();
        if (dc >= 0) {
            _ = printf("shadowmap: depth map center=%.4f\n", dc);
        } else {
            _ = printf("shadowmap: depth map readback unsupported here\n");
        }
    }
}

fn run() void {
    const shot = nativeShotArgs();
    const width: c_int = 800;
    const height: c_int = 450;

    rl.SetConfigFlags(rl.FLAG_MSAA_4X_HINT);
    rl.InitWindow(width, height, "fabula shadowmap");
    defer rl.CloseWindow();
    rl.SetTargetFPS(targetFps());

    // Engine lit shader: directional + ambient + the fixed-slot shadow
    // term (uniforms always present; disabled = identical to pre-shadow).
    const lit = lit_shader.load();
    if (lit.id == 0) @panic("shadowmap: shader load failed");
    defer rl.UnloadShader(lit);
    const cfg: lit_shader.Config = .{
        .dir = .{ -0.35, 1.0, -0.35 }, // to-light, matching the original
        .light_color = .{ 1.0, 1.0, 1.0, 1.0 },
        .ambient = .{ 0.1, 0.1, 0.1, 1.0 },
    };
    lit_shader.setConfig(lit, if (envFlag("FABULA_UNLIT")) lit_shader.unlit_config else cfg);
    const locs = lit_shader.shadowLocs(lit);
    lit_shader.setGamma(lit, locs, true); // the original's warm/bright tone
    lit_shader.setShadowStrength(lit, locs, 0.25); // darker than default
    const light_dir_loc = rl.GetShaderLocation(lit, "lightDir");

    const shadow_settings = render_shadow.Settings{};
    var pass: ?render_shadow.Pass = null;
    var shadows_enabled = render_shadow.knobEnabled();
    if (shadows_enabled) {
        if (render_shadow.Pass.init(shadow_settings)) |p| {
            pass = p;
            _ = printf("shadowmap: shadows on (depth map %dx%d)\n", shadow_settings.size, shadow_settings.size);
        } else |_| {
            shadows_enabled = false;
            _ = printf("shadowmap: shadow FBO failed, rendering shadowless\n");
        }
    } else {
        _ = printf("shadowmap: shadows off (FABULA_SHADOWS=0)\n");
    }
    defer if (pass) |*p| p.deinit();

    var platform = rl.LoadModelFromMesh(rl.GenMeshCube(10.0, 1.0, 10.0));
    defer rl.UnloadModel(platform);
    var cube = rl.LoadModelFromMesh(rl.GenMeshCube(1.0, 1.0, 1.0));
    defer rl.UnloadModel(cube);
    var robot = rl.LoadModel(robot_path);
    defer rl.UnloadModel(robot);
    if (is_web) fixupTexcoords(&robot);
    const models = [_]*rl.Model{ &platform, &cube, &robot };
    for (models) |model| {
        for (0..@intCast(model.materialCount)) |i|
            model.materials[i].shader = lit;
    }

    var anim_count: c_int = 0;
    const anims = rl.LoadModelAnimations(robot_path, &anim_count);
    defer rl.UnloadModelAnimations(anims, anim_count);
    const dance = anims[0];
    var anim_frame: f32 = 0;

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

    if (!shadows_enabled) {
        const identity = rl.Matrix{ .m0 = 1, .m5 = 1, .m10 = 1, .m15 = 1 };
        lit_shader.setShadow(lit, locs, identity, 0.0, false);
    }
    var shadow_set = !shadows_enabled;

    // Arrow keys move the light exactly like the original example:
    // accumulate x/z at 3/s with the +-0.6 clamps, then normalize.
    var travel: [3]f32 = .{ 0.35, -1.0, -0.35 };

    var frames: usize = 0;
    while (!rl.WindowShouldClose()) {
        stats.beginFrame();
        const dt = rl.GetFrameTime();
        const key_speed: f32 = 0.05 * 60.0; // 3 units/s, as the original
        if (rl.IsKeyDown(rl.KEY_LEFT) and travel[0] < 0.6) travel[0] += key_speed * dt;
        if (rl.IsKeyDown(rl.KEY_RIGHT) and travel[0] > -0.6) travel[0] -= key_speed * dt;
        if (rl.IsKeyDown(rl.KEY_UP) and travel[2] < 0.6) travel[2] += key_speed * dt;
        if (rl.IsKeyDown(rl.KEY_DOWN) and travel[2] > -0.6) travel[2] -= key_speed * dt;
        travel = norm(travel);
        lit_shader.setSpecular(lit, locs, cam.position); // camera-orbit glints
        orbit.yaw += 0.5 * dt; // raylib CAMERA_ORBITAL auto-orbit speed
        orbit.zoom(rl.GetMouseWheelMove());
        cam.position = v3of(orbit.position());

        anim_frame = @mod(anim_frame + 1, @as(f32, @floatFromInt(dance.keyframeCount)));
        rl.UpdateModelAnimation(robot, dance, anim_frame);

        // The engine shader wants the to-light vector (the original's
        // `lightDir` is the travel direction).
        const to_light: [3]f32 = .{ -travel[0], -travel[1], -travel[2] };
        rl.SetShaderValue(lit, light_dir_loc, &to_light, rl.SHADER_UNIFORM_VEC3);

        // PASS 1: depth map, when the rig's caster is enabled.
        if (pass) |*p| {
            const caster = render_shadow.Caster.fromBounds(to_light, scene_min, scene_max, shadow_settings);
            shadowPass(&platform, &cube, &robot, p, caster, lit, locs, &shadow_set);
        }

        // PASS 2: scene from the camera, sampling the shadow map.
        rl.BeginDrawing();
        defer rl.EndDrawing();
        rl.ClearBackground(.{ .r = 245, .g = 245, .b = 245, .a = 255 });
        rl.BeginMode3D(cam);
        if (pass) |*p| p.bindSampler(lit, locs.sampler);
        drawScene(&platform, &cube, &robot);
        stats.recordMesh(@intCast(platform.meshes[0].triangleCount));
        stats.recordMesh(@intCast(cube.meshes[0].triangleCount));
        for (0..@intCast(robot.meshCount)) |i| {
            stats.recordMesh(@intCast(robot.meshes[i].triangleCount));
        }
        rl.EndMode3D();

        rl.DrawText("Use the arrow keys to rotate the light!", 10, 10, 30, rl.RED);
        rl.DrawText("fabula shadowmap (engine shadow pass)", 10, height - 44, 12, rl.GRAY);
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

fn v3of(p: [3]f32) rl.Vector3 {
    return .{ .x = p[0], .y = p[1], .z = p[2] };
}

fn norm(v: [3]f32) [3]f32 {
    const l = @sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);
    return .{ v[0] / l, v[1] / l, v[2] / l };
}

extern fn rlDrawRenderBatchActive() void;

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
