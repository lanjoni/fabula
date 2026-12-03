// Phase 1 milestone: window, input, camera, glTF mesh loading.
// Loads the Crocotile test fixture and displays it with a drag/wheel
// orbit camera under the engine lit shader (lit_shader) and the default
// light budget rig (lighting). Feed render_stats to back render/stats.
// Headless verification: FABULA_SHOT=<frames>,<path.png> screenshots
// after N frames and exits.
const std = @import("std");
const rl = @import("raylib_h");
const lit_shader = @import("lit_shader");
const render_stats = @import("render_stats");
const lighting = @import("lighting");
const render_shadow = @import("render_shadow");

extern fn getenv(name: [*:0]const u8) ?[*:0]u8;

// Console on wasm goes through emscripten's stdout (minshell routes it
// to console.log); native printf lands on stdout too.
extern fn printf(fmt: [*:0]const u8, ...) c_int;

// FABULA_MAXFPS=<n> overrides the 60 fps cap; 0 uncaps (raylib target 0).
fn targetFps() c_int {
    const v = getenv("FABULA_MAXFPS") orelse return 60;
    return std.fmt.parseInt(c_int, std.mem.span(v), 10) catch 60;
}

// FABULA_UNLIT=1 compares against the lit default (flat texture colors).
// FABULA_STATS=1 prints the live render/stats snapshot every 60 frames.
// FABULA_SHADOWDBG=1 draws the depth map as a corner overlay (the light's
// view of the scene; an empty map is a white square).
fn envFlag(name: [*:0]const u8) bool {
    const v = getenv(name) orelse return false;
    return std.mem.eql(u8, std.mem.span(v), "1");
}

// rlgl state fns are compiled into raylib but not declared in raylib.h.
extern fn rlDisableBackfaceCulling() void;
extern fn rlEnableBackfaceCulling() void;
extern fn rlDrawRenderBatchActive() void;

// Web entry point: emscripten's callMain invokes `__main_argc_argv`; native
// builds use `main` directly. See docs/journal.md Phase 0 session 2.
pub fn main() void {
    run() catch @panic("gltf-view: run failed");
}

fn emscriptenMain(argc: c_int, argv: [*][*:0]u8) callconv(.c) c_int {
    _ = argc;
    _ = argv;
    run() catch @panic("gltf-view: run failed");
    return 0;
}
comptime {
    @export(&emscriptenMain, .{ .name = "__main_argc_argv" });
}

const Shot = struct {
    frames: usize,
    path: [:0]const u8,
};

fn nativeShotArgs() ?Shot {
    const v = getenv("FABULA_SHOT") orelse return null;
    const text = std.mem.span(v);
    const comma = std.mem.indexOfScalar(u8, text, ',') orelse return null;
    const frames = std.fmt.parseInt(usize, text[0..comma], 10) catch return null;
    return .{ .frames = frames, .path = text[comma + 1 ..] };
}

// Engine camera (src/camera.zig) drives the view; the app only feeds it
// pointer deltas and maps the orbit position onto raylib's Camera.
fn v3(p: [3]f32) rl.Vector3 {
    return .{ .x = p[0], .y = p[1], .z = p[2] };
}

fn f3(v: rl.Vector3) [3]f32 {
    return .{ v.x, v.y, v.z };
}

// Simple directional + ambient lighting; raylib's default shader is unlit.
// Discards below the material's alpha cutoff (glTF alphaMode MASK): without
// discard, transparent texels still write depth and occlude the foliage
// tier behind them. Standard uniform/attribute names so raylib auto-fills
// the matrix/sampler locations. Web links as ES2 (WebGL2), desktop GL 3.3.
//
// Moved to src/lit_shader.zig so the engine and examples share one copy.
const lit_vs_gl33 =
    \\#version 330
    \\in vec3 vertexPosition;
    \\in vec2 vertexTexCoord;
    \\in vec3 vertexNormal;
    \\in vec4 vertexColor;
    \\uniform mat4 mvp;
    \\uniform mat4 matNormal;
    \\out vec2 fragTexCoord;
    \\out vec4 fragColor;
    \\out vec3 fragNormal;
    \\void main() {
    \\    fragTexCoord = vertexTexCoord;
    \\    fragColor = vertexColor;
    \\    fragNormal = vec3(matNormal * vec4(vertexNormal, 1.0));
    \\    gl_Position = mvp * vec4(vertexPosition, 1.0);
    \\}
;

const lit_fs_gl33 =
    \\#version 330
    \\in vec2 fragTexCoord;
    \\in vec4 fragColor;
    \\in vec3 fragNormal;
    \\out vec4 finalColor;
    \\uniform sampler2D texture0;
    \\uniform vec4 colDiffuse;
    \\uniform vec3 lightDir;
    \\uniform vec4 lightColor;
    \\uniform vec4 ambient;
    \\void main() {
    \\    vec4 texelColor = texture(texture0, fragTexCoord);
    \\    if (texelColor.a < 0.01) discard;
    \\    float ndl = max(dot(normalize(fragNormal), normalize(lightDir)), 0.0);
    \\    finalColor = texelColor * colDiffuse * fragColor * (ambient + lightColor * ndl);
    \\}
;

const lit_vs_es2 =
    \\#version 100
    \\precision highp float;
    \\attribute vec3 vertexPosition;
    \\attribute vec2 vertexTexCoord;
    \\attribute vec3 vertexNormal;
    \\attribute vec4 vertexColor;
    \\uniform mat4 mvp;
    \\uniform mat4 matNormal;
    \\varying vec2 fragTexCoord;
    \\varying vec4 fragColor;
    \\varying vec3 fragNormal;
    \\void main() {
    \\    fragTexCoord = vertexTexCoord;
    \\    fragColor = vertexColor;
    \\    fragNormal = vec3(matNormal * vec4(vertexNormal, 1.0));
    \\    gl_Position = mvp * vec4(vertexPosition, 1.0);
    \\}
;

const lit_fs_es2 =
    \\#version 100
    \\precision highp float;
    \\varying vec2 fragTexCoord;
    \\varying vec4 fragColor;
    \\varying vec3 fragNormal;
    \\uniform sampler2D texture0;
    \\uniform vec4 colDiffuse;
    \\uniform vec3 lightDir;
    \\uniform vec4 lightColor;
    \\uniform vec4 ambient;
    \\void main() {
    \\    vec4 texelColor = texture2D(texture0, fragTexCoord);
    \\    if (texelColor.a < 0.01) discard;
    \\    float ndl = max(dot(normalize(fragNormal), normalize(lightDir)), 0.0);
    \\    gl_FragColor = texelColor * colDiffuse * fragColor * (ambient + lightColor * ndl);
    \\}
;

const es2 = @import("builtin").cpu.arch.isWasm();

fn litShader() rl.Shader {
    if (es2) return rl.LoadShaderFromMemory(lit_vs_es2.ptr, lit_fs_es2.ptr);
    return rl.LoadShaderFromMemory(lit_vs_gl33.ptr, lit_fs_gl33.ptr);
}

fn run() !void {
    const shot = nativeShotArgs();
    const shadow_dbg = envFlag("FABULA_SHADOWDBG");
    const width: c_int = 960;
    const height: c_int = 600;

    rl.SetConfigFlags(rl.FLAG_MSAA_4X_HINT);
    rl.InitWindow(width, height, "fabula gltf-view");
    defer rl.CloseWindow();

    rl.SetTargetFPS(targetFps());

    // Light budget policy (architecture.md): one shadow-casting
    // directional by default; ambient is free. The budget's caster slot
    // drives the render pass here (render_shadow): one directional +
    // ambient scene cost, alpha-discard depth to keep foliage shadows.
    var rig = lighting.Rig{};
    if (rig.add(.{ .kind = .directional, .casts_shadow = true }).warning) |w| {
        if (!@import("builtin").cpu.arch.isWasm()) std.debug.print("light budget: {s}\n", .{@tagName(w)});
    }
    var stats = render_stats.State{};

    // Compiled as wasm32-freestanding on web (os tag is not .emscripten);
    // the model is preloaded at the FS root by scripts/wasm.
    const model_path: [*:0]const u8 =
        if (@import("builtin").cpu.arch.isWasm()) "waterfallGuide18.gltf" else "assets/test/croctile/waterfallGuide18.gltf";
    const model = rl.LoadModel(model_path);
    if (!rl.IsModelValid(model)) return error.ModelLoadFailed;
    defer rl.UnloadModel(model);

    const lit = lit_shader.load();
    if (lit.id == 0) return error.ShaderLoadFailed;
    defer rl.UnloadShader(lit);
    lit_shader.setConfig(lit, if (envFlag("FABULA_UNLIT")) lit_shader.unlit_config else lit_shader.default_config);
    var mi: usize = 0;
    while (mi < @as(usize, @intCast(model.materialCount))) : (mi += 1) {
        model.materials[mi].shader = lit;
    }
    stats.setMeshes(@intCast(model.meshCount));

    // Shadow pass: the rig's flagged caster runs it; FABULA_SHADOWS=0
    // (or an FBO failure, which degrades gracefully) leaves shadowEnabled
    // at 0 — identical output and frame cost to the shadowless shader.
    const shadow_settings = render_shadow.Settings{};
    var shadow_pass: ?render_shadow.Pass = null;
    var shadows_enabled = render_shadow.knobEnabled();
    if (shadows_enabled) {
        if (render_shadow.Pass.init(shadow_settings)) |p| {
            shadow_pass = p;
            _ = printf("gltf-view: shadows on (depth map %dx%d)\n", shadow_settings.size, shadow_settings.size);
        } else |_| {
            shadows_enabled = false;
            _ = printf("gltf-view: shadow FBO failed, rendering shadowless\n");
        }
    } else {
        _ = printf("gltf-view: shadows off (FABULA_SHADOWS=0)\n");
    }
    defer if (shadow_pass) |*p| p.deinit();

    // Frame the whole scene: merge per-mesh bounds, orbit around the center.
    var min = rl.Vector3{ .x = std.math.floatMax(f32), .y = std.math.floatMax(f32), .z = std.math.floatMax(f32) };
    var max = rl.Vector3{ .x = -std.math.floatMax(f32), .y = -std.math.floatMax(f32), .z = -std.math.floatMax(f32) };
    for (model.meshes[0..@intCast(model.meshCount)]) |mesh| {
        const bb = rl.GetMeshBoundingBox(mesh);
        min.x = @min(min.x, bb.min.x);
        min.y = @min(min.y, bb.min.y);
        min.z = @min(min.z, bb.min.z);
        max.x = @max(max.x, bb.max.x);
        max.y = @max(max.y, bb.max.y);
        max.z = @max(max.z, bb.max.z);
    }
    const center = rl.Vector3{
        .x = (min.x + max.x) / 2.0,
        .y = (min.y + max.y) / 2.0,
        .z = (min.z + max.z) / 2.0,
    };
    const size = @max(@max(max.x - min.x, max.y - min.y), max.z - min.z);

    // Static directional caster: one light frame for the whole scene.
    const caster = render_shadow.Caster.fromBounds(lit_shader.default_config.dir, f3(min), f3(max), shadow_settings);
    const shadow_locs = lit_shader.shadowLocs(lit);
    if (!shadows_enabled) {
        const identity = rl.Matrix{ .m0 = 1, .m5 = 1, .m10 = 1, .m15 = 1 };
        lit_shader.setShadow(lit, shadow_locs, identity, 0.0, false);
    }
    var shadow_set = !shadows_enabled;

    var orbit = @import("camera").Orbit{};
    orbit.frame(f3(center), size);

    var camera = rl.Camera{
        .position = v3(orbit.position()),
        .target = center,
        .up = .{ .x = 0, .y = 1, .z = 0 },
        .fovy = 45.0,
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
        camera.position = v3(orbit.position());

        rl.BeginDrawing();
        defer rl.EndDrawing();

        rl.ClearBackground(rl.SKYBLUE);

        // glTF doubleSided materials are not tracked per-mesh in raylib;
        // mirrored leaf quads (CW winding) vanish under backface culling.
        // The shadow pass keeps culling off too: those same quads must
        // write depth for the canopy to self-shadow correctly.
        rlDisableBackfaceCulling();

        // PASS 1: depth from the light, alpha-discard semantics kept.
        // Draws are engine-internal, so render/stats keeps counting the
        // scene pass only.
        if (shadow_pass) |*pass| {
            var swi: usize = 0;
            while (swi < @as(usize, @intCast(model.materialCount))) : (swi += 1) {
                model.materials[swi].shader = pass.depth_shader;
            }
            const light_vp = pass.begin(caster);
            const pass_ident = rl.Matrix{ .m0 = 1, .m5 = 1, .m10 = 1, .m15 = 1 };
            var psi: usize = 0;
            while (psi < @as(usize, @intCast(model.meshCount))) : (psi += 1) {
                rl.DrawMesh(model.meshes[psi], model.materials[@intCast(model.meshMaterial[psi])], pass_ident);
            }
            pass.end();
            var rwi: usize = 0;
            while (rwi < @as(usize, @intCast(model.materialCount))) : (rwi += 1) {
                model.materials[rwi].shader = lit;
            }
            if (!shadow_set) {
                lit_shader.setShadow(lit, shadow_locs, light_vp, shadow_settings.bias, true);
                shadow_set = true;
                // Depth map self-check: the scene center sits mid-map, so
                // an empty (1.0) center means the depth pass drew nothing.
                // -1 = the readback is not supported (web).
                const dc = pass.readCenter();
                if (dc >= 0) {
                    _ = printf("gltf-view: depth map center=%.4f\n", dc);
                } else {
                    _ = printf("gltf-view: depth map readback unsupported here\n");
                }
            }
        }

        rl.BeginMode3D(camera);
        // DrawModel expands to one DrawMesh per mesh; expand it here to
        // feed render/stats per draw (the grid is debug geometry, not
        // counted).
        const ident = rl.Matrix{ .m0 = 1, .m5 = 1, .m10 = 1, .m15 = 1 };
        if (shadow_pass) |*pass| pass.bindSampler(lit, shadow_locs.sampler);
        var smi: usize = 0;
        while (smi < @as(usize, @intCast(model.meshCount))) : (smi += 1) {
            const mat = model.materials[@intCast(model.meshMaterial[smi])];
            rl.DrawMesh(model.meshes[smi], mat, ident);
            stats.recordMesh(@intCast(model.meshes[smi].triangleCount));
        }
        rl.DrawGrid(20, size / 10.0);
        rl.EndMode3D();
        rlEnableBackfaceCulling();

        rl.DrawText("fabula gltf-view: drag to orbit, wheel to zoom", 10, 10, 18, rl.DARKGREEN);
        if (shadow_dbg and shadow_pass != null) {
            const d = shadow_pass.?;
            const map = rl.Texture{ .id = d.depth_tex, .width = d.size, .height = d.size, .mipmaps = 1, .format = 0 };
            const dst = rl.Rectangle{ .x = @floatFromInt(width - 148), .y = 52, .width = 96, .height = 96 };
            const src = rl.Rectangle{ .x = 0, .y = 0, .width = @floatFromInt(d.size), .height = @floatFromInt(d.size) };
            rl.DrawTexturePro(map, src, dst, .{ .x = 0, .y = 0 }, 0, .{ .r = 255, .g = 255, .b = 255, .a = 255 });
        }
        var fps_buf: [16]u8 = undefined;
        const fps = try std.fmt.bufPrintZ(&fps_buf, "FPS: {d}", .{rl.GetFPS()});
        rl.DrawText(fps.ptr, 10, 34, 18, rl.DARKGREEN);

        stats.endFrame(@intCast(rl.GetFPS()));
        if (!@import("builtin").cpu.arch.isWasm() and envFlag("FABULA_STATS") and frames % 60 == 0) {
            const s = stats.read();
            std.debug.print("render/stats: fps={d} draw-calls={d} triangles={d} meshes={d} ms/frame={d:.2}\n", .{
                s.fps, s.draw_calls, s.triangles, s.meshes, rl.GetFrameTime() * 1000.0,
            });
        }
        frames += 1;
        if (shot) |s| {
            if (frames >= s.frames) {
                // The 2D label quads still sit in raylib's render batch
                // (EndDrawing flushes them too late for the read).
                rlDrawRenderBatchActive();
                rl.TakeScreenshot(s.path.ptr);
                break;
            }
        }
    }
}
