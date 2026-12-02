// Phase 1 milestone: static geometry batching. Loads the Crocotile
// glTF fixture, bakes a ~500-object test level (16 instances of its 33
// meshes laid out on a 4x4 grid) into one batched mesh per material via
// src/render_batch.zig, and draws the merged model. Acceptance gate
// (docs/roadmap.md): the level imports to <20 draw calls.
// Headless verification: FABULA_SHOT=<frames>,<path.png> screenshots
// after N frames and exits.
const std = @import("std");
const rl = @import("raylib_h");
const rb = @import("render_batch");
const camera_mod = @import("camera");

extern fn getenv(name: [*:0]const u8) ?[*:0]u8;
extern fn malloc(size: usize) ?*anyopaque;
extern fn realloc(ptr: ?*anyopaque, size: usize) ?*anyopaque;
extern fn free(ptr: ?*anyopaque) void;

// Emscripten's dlmalloc owns the wasm linear-memory heap; a Zig
// page_allocator side-tracks it via memory.grow and corrupts views
// (bufferData assert mid-upload on web), so allocate through malloc.
const em_alloc_vtable: std.mem.Allocator.VTable = .{
    .alloc = emAlloc,
    .resize = emResize,
    .remap = emRemap,
    .free = emFree,
};

const em_allocator: std.mem.Allocator = .{ .ptr = undefined, .vtable = &em_alloc_vtable };

fn emAlloc(_: *anyopaque, len: usize, alignment: std.mem.Alignment, _: usize) ?[*]u8 {
    // malloc guarantees max_align_t; every alignment used here is smaller.
    if (alignment.toByteUnits() > 16) return null;
    return @ptrCast(malloc(@max(len, 1)) orelse return null);
}

fn emResize(_: *anyopaque, memory: []u8, alignment: std.mem.Alignment, new_len: usize, _: usize) bool {
    if (new_len <= memory.len) return true;
    // No malloc_usable_size on wasm; realloc via remap handles growth.
    _ = alignment;
    return false;
}

fn emRemap(_: *anyopaque, memory: []u8, alignment: std.mem.Alignment, new_len: usize, _: usize) ?[*]u8 {
    if (alignment.toByteUnits() > 16) return null;
    return @ptrCast(realloc(memory.ptr, @max(new_len, 1)) orelse return null);
}

fn emFree(_: *anyopaque, memory: []u8, _: std.mem.Alignment, _: usize) void {
    free(memory.ptr);
}

// FABULA_MAXFPS=<n> overrides the 60 fps cap; 0 uncaps (raylib target 0).
fn targetFps() c_int {
    const v = getenv("FABULA_MAXFPS") orelse return 60;
    return std.fmt.parseInt(c_int, std.mem.span(v), 10) catch 60;
}

// rlgl state fns are compiled into raylib but not declared in raylib.h.
extern fn rlDisableBackfaceCulling() void;
extern fn rlEnableBackfaceCulling() void;
extern fn rlDrawRenderBatchActive() void;

pub fn main() void {
    run() catch @panic("batch-view: run failed");
}

fn emscriptenMain(argc: c_int, argv: [*][*:0]u8) callconv(.c) c_int {
    _ = argc;
    _ = argv;
    run() catch @panic("batch-view: run failed");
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

fn v3(p: [3]f32) rl.Vector3 {
    return .{ .x = p[0], .y = p[1], .z = p[2] };
}

fn f3(v: rl.Vector3) [3]f32 {
    return .{ v.x, v.y, v.z };
}

// Same directional+ambient+alpha-discard shader as the glTF viewer; see
// docs/journal.md for the transparent-texel depth occlusion story.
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

fn litShader() rl.Shader {
    if (@import("builtin").cpu.arch.isWasm())
        return rl.LoadShaderFromMemory(lit_vs_es2.ptr, lit_fs_es2.ptr);
    return rl.LoadShaderFromMemory(lit_vs_gl33.ptr, lit_fs_gl33.ptr);
}

const grid_side = 4; // 4x4 instances of the fixture = 528 objects

fn run() !void {
    const allocator = em_allocator;
    const shot = nativeShotArgs();
    const width: c_int = 960;
    const height: c_int = 600;

    rl.SetConfigFlags(rl.FLAG_MSAA_4X_HINT);
    rl.InitWindow(width, height, "fabula batch-view");
    defer rl.CloseWindow();

    rl.SetTargetFPS(targetFps());

    const model_path: [*:0]const u8 =
        if (@import("builtin").cpu.arch.isWasm()) "waterfallGuide18.gltf" else "assets/test/croctile/waterfallGuide18.gltf";
    const model = rl.LoadModel(model_path);
    if (!rl.IsModelValid(model)) return error.ModelLoadFailed;
    defer rl.UnloadModel(model);

    // Scene bounds drive both the instance grid spacing and the camera.
    var min = rl.Vector3{ .x = std.math.floatMax(f32), .y = std.math.floatMax(f32), .z = std.math.floatMax(f32) };
    var max = rl.Vector3{ .x = -std.math.floatMax(f32), .y = -std.math.floatMax(f32), .z = -std.math.floatMax(f32) };
    const mesh_count: usize = @intCast(model.meshCount);
    var mi: usize = 0;
    while (mi < mesh_count) : (mi += 1) {
        const bb = rl.GetMeshBoundingBox(model.meshes[mi]);
        min.x = @min(min.x, bb.min.x);
        min.y = @min(min.y, bb.min.y);
        min.z = @min(min.z, bb.min.z);
        max.x = @max(max.x, bb.max.x);
        max.y = @max(max.y, bb.max.y);
        max.z = @max(max.z, bb.max.z);
    }
    const spacing = @max(@max(max.x - min.x, max.y - min.y), max.z - min.z) * 1.2;

    // Bake the level: grid_side^2 instances of every fixture mesh,
    // each translated to its grid cell.
    const instance_count = grid_side * grid_side;
    const sources = try allocator.alloc(rb.Source, instance_count * mesh_count);
    defer allocator.free(sources);
    var si: usize = 0;
    var ig: usize = 0;
    while (ig < instance_count) : (ig += 1) {
        const gx: f32 = @floatFromInt(ig % grid_side);
        const gz: f32 = @floatFromInt(ig / grid_side);
        const off = [3]f32{
            (gx - @as(f32, @floatFromInt(grid_side - 1)) / 2.0) * spacing,
            0,
            (gz - @as(f32, @floatFromInt(grid_side - 1)) / 2.0) * spacing,
        };
        mi = 0;
        while (mi < mesh_count) : (mi += 1) {
            sources[si] = .{
                .mesh = model.meshes[mi],
                .material = model.meshMaterial[mi],
                .offset = off,
            };
            si += 1;
        }
    }
    const batches = rb.batch(allocator, sources) catch |e| {
        allocator.free(sources);
        return e;
    };
    defer rb.freeBatches(allocator, batches);
    if (!@import("builtin").cpu.arch.isWasm()) std.debug.print("batch-view: {d} objects ({d} instances x {d} meshes), {d} materials -> {d} batches = {d} draw calls/frame, {d} tris\n", .{
        instance_count * mesh_count,
        instance_count,
        mesh_count,
        @as(usize, @intCast(model.materialCount)),
        batches.len,
        batches.len,
        rb.countTriangles(batches),
    });

    // Upload each batch and assemble one Model over the fixture materials.
    const meshes = try allocator.alloc(rl.Mesh, batches.len);
    defer allocator.free(meshes);
    const mesh_material = try allocator.alloc(c_int, batches.len);
    defer allocator.free(mesh_material);
    var i: usize = 0;
    while (i < batches.len) : (i += 1) {
        var mesh = batches[i].mesh;
        rl.UploadMesh(&mesh, false);
        meshes[i] = mesh;
        mesh_material[i] = batches[i].material;
    }
    // CPU-side copies are on the GPU now; the batches slice stays valid
    // CPU-side copies are on the GPU now; freeBatchMesh nulls the pointers,
    // so the errdefer-armed freeBatches stays safe on later failures.
    for (batches) |*b| rb.freeBatchMesh(allocator, b);
    var view = rl.Model{
        .transform = .{ .m0 = 1, .m5 = 1, .m10 = 1, .m15 = 1 },
        .meshCount = @intCast(batches.len),
        .materialCount = model.materialCount,
        .meshes = meshes.ptr,
        .materials = model.materials,
        .meshMaterial = mesh_material.ptr,
    };

    const lit = litShader();
    if (lit.id == 0) return error.ShaderLoadFailed;
    defer rl.UnloadShader(lit);
    const dir = [3]f32{ 0.28, 0.55, 0.9 };
    const color = [4]f32{ 0.9, 0.88, 0.84, 1.0 };
    const amb = [4]f32{ 0.58, 0.59, 0.61, 1.0 };
    rl.SetShaderValue(lit, rl.GetShaderLocation(lit, "lightDir"), &dir, rl.SHADER_UNIFORM_VEC3);
    rl.SetShaderValue(lit, rl.GetShaderLocation(lit, "lightColor"), &color, rl.SHADER_UNIFORM_VEC4);
    rl.SetShaderValue(lit, rl.GetShaderLocation(lit, "ambient"), &amb, rl.SHADER_UNIFORM_VEC4);
    var li: usize = 0;
    while (li < @as(usize, @intCast(model.materialCount))) : (li += 1) {
        view.materials[li].shader = lit;
    }

    const center = rl.Vector3{ .x = 0, .y = spacing / 4.0, .z = 0 };
    var orbit = camera_mod.Orbit{};
    orbit.frame(f3(center), spacing * @as(f32, @floatFromInt(grid_side)));

    var cam = rl.Camera{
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
        cam.position = v3(orbit.position());

        rl.BeginDrawing();
        defer rl.EndDrawing();

        rl.ClearBackground(rl.SKYBLUE);

        // glTF doubleSided materials are not tracked per-mesh in raylib;
        // mirrored leaf quads (CW winding) vanish under backface culling.
        rlDisableBackfaceCulling();
        rl.BeginMode3D(cam);
        rl.DrawModel(view, .{ .x = 0, .y = 0, .z = 0 }, 1.0, rl.WHITE);
        rl.DrawGrid(20, spacing);
        rl.EndMode3D();
        rlEnableBackfaceCulling();

        var label_buf: [128]u8 = undefined;
        const label = try std.fmt.bufPrintZ(&label_buf, "fabula batch-view: {d} objects -> {d} draw calls", .{ instance_count * mesh_count, batches.len });
        rl.DrawText(label.ptr, 10, 10, 18, rl.DARKGREEN);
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
