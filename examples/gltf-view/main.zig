// Phase 1 milestone: window, input, camera, glTF mesh loading.
// Loads the Crocotile test fixture and displays it with a drag/wheel
// orbit camera under simple directional+ambient lighting.
// Headless verification: FABULA_SHOT=<frames>,<path.png> screenshots
// after N frames and exits.
const std = @import("std");
const rl = @import("raylib_h");

extern fn getenv(name: [*:0]const u8) ?[*:0]u8;

// FABULA_MAXFPS=<n> overrides the 60 fps cap; 0 uncaps (raylib target 0).
fn targetFps() c_int {
    const v = getenv("FABULA_MAXFPS") orelse return 60;
    return std.fmt.parseInt(c_int, std.mem.span(v), 10) catch 60;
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
    const width: c_int = 960;
    const height: c_int = 600;

    rl.SetConfigFlags(rl.FLAG_MSAA_4X_HINT);
    rl.InitWindow(width, height, "fabula gltf-view");
    defer rl.CloseWindow();

    rl.SetTargetFPS(targetFps());

    // Compiled as wasm32-freestanding on web (os tag is not .emscripten);
    // the model is preloaded at the FS root by scripts/wasm.
    const model_path: [*:0]const u8 =
        if (@import("builtin").cpu.arch.isWasm()) "waterfallGuide18.gltf" else "assets/test/croctile/waterfallGuide18.gltf";
    const model = rl.LoadModel(model_path);
    if (!rl.IsModelValid(model)) return error.ModelLoadFailed;
    defer rl.UnloadModel(model);

    const lit = litShader();
    if (lit.id == 0) return error.ShaderLoadFailed;
    defer rl.UnloadShader(lit);
    const dir = [3]f32{ 0.28, 0.55, 0.9 };
    const color = [4]f32{ 0.9, 0.88, 0.84, 1.0 };
    const amb = [4]f32{ 0.58, 0.59, 0.61, 1.0 };
    rl.SetShaderValue(lit, rl.GetShaderLocation(lit, "lightDir"), &dir, rl.SHADER_UNIFORM_VEC3);
    rl.SetShaderValue(lit, rl.GetShaderLocation(lit, "lightColor"), &color, rl.SHADER_UNIFORM_VEC4);
    rl.SetShaderValue(lit, rl.GetShaderLocation(lit, "ambient"), &amb, rl.SHADER_UNIFORM_VEC4);
    var mi: usize = 0;
    while (mi < @as(usize, @intCast(model.materialCount))) : (mi += 1) {
        model.materials[mi].shader = lit;
    }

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
        rlDisableBackfaceCulling();
        rl.BeginMode3D(camera);
        rl.DrawModel(model, .{ .x = 0, .y = 0, .z = 0 }, 1.0, rl.WHITE);
        rl.DrawGrid(20, size / 10.0);
        rl.EndMode3D();
        rlEnableBackfaceCulling();

        rl.DrawText("fabula gltf-view: drag to orbit, wheel to zoom", 10, 10, 18, rl.DARKGREEN);
        var fps_buf: [16]u8 = undefined;
        const fps = try std.fmt.bufPrintZ(&fps_buf, "FPS: {d}", .{rl.GetFPS()});
        rl.DrawText(fps.ptr, 10, 34, 18, rl.DARKGREEN);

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
