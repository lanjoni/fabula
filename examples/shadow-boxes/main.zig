// Dark room of boxes under a sweeping light — the shadow-caster demo
// of the light budget, migrated to the engine primitives
// (render_shadow.Pass + lit_shader's fixed-slot shadow term).
// The original hand-rolled FBO/spot shader had displaced, inconsistent
// shadows (user-verified); the engine pass captures the light VP from
// the same matrices the depth raster uses, so the map and the compare
// agree by construction. The old spot cone becomes a sweeping
// directional caster (the engine shader has no spot slot yet).
// Headless verification: FABULA_SHOT=<frames>,<path.png>.
const std = @import("std");
const rl = @import("raylib_h");
const rm = @import("raymath");
const camera_mod = @import("camera");
const render_stats = @import("render_stats");
const lit_shader = @import("lit_shader");
const render_shadow = @import("render_shadow");
const em_alloc = @import("em_alloc");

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

extern fn printf(fmt: [*:0]const u8, ...) c_int;

const is_web = @import("builtin").cpu.arch.isWasm();

const Box = struct {
    pos: [3]f32,
    size: [3]f32,
    yaw: f32,
    color: rl.Color,
};

// The room: a ground plane and 12 boxes (same layout as before).
const boxes = [_]Box{
    .{ .pos = .{ -3, 1.5, -2 }, .size = .{ 3, 3, 3 }, .yaw = 0.2, .color = .{ .r = 140, .g = 110, .b = 84, .a = 255 } },
    .{ .pos = .{ 2.5, 1.0, -3.5 }, .size = .{ 2, 2, 2 }, .yaw = 0.5, .color = .{ .r = 120, .g = 100, .b = 90, .a = 255 } },
    .{ .pos = .{ 4.5, 2.25, 1.5 }, .size = .{ 4.5, 4.5, 4.5 }, .yaw = 0.1, .color = .{ .r = 150, .g = 120, .b = 100, .a = 255 } },
    .{ .pos = .{ -2, 0.75, 3.0 }, .size = .{ 1.5, 1.5, 1.5 }, .yaw = 0.9, .color = .{ .r = 140, .g = 110, .b = 84, .a = 255 } },
    .{ .pos = .{ 0.5, 0.5, -5.0 }, .size = .{ 1, 1, 1 }, .yaw = 0.3, .color = .{ .r = 130, .g = 105, .b = 80, .a = 255 } },
    .{ .pos = .{ -5.5, 1.0, 0.5 }, .size = .{ 2, 2, 2 }, .yaw = 0.7, .color = .{ .r = 145, .g = 115, .b = 90, .a = 255 } },
    .{ .pos = .{ 1.0, 0.6, 4.5 }, .size = .{ 1.2, 1.2, 1.2 }, .yaw = 1.2, .color = .{ .r = 125, .g = 100, .b = 85, .a = 255 } },
    .{ .pos = .{ 3.5, 0.9, -0.5 }, .size = .{ 1.8, 1.8, 1.8 }, .yaw = 0.15, .color = .{ .r = 150, .g = 118, .b = 95, .a = 255 } },
    .{ .pos = .{ -4.5, 2.0, -4.0 }, .size = .{ 4, 4, 4 }, .yaw = 0.45, .color = .{ .r = 135, .g = 108, .b = 82, .a = 255 } },
    .{ .pos = .{ 5.5, 0.5, 4.5 }, .size = .{ 1, 1, 1 }, .yaw = 0.6, .color = .{ .r = 140, .g = 110, .b = 84, .a = 255 } },
    .{ .pos = .{ -1.0, 0.4, 6.0 }, .size = .{ 0.8, 0.8, 0.8 }, .yaw = 0.25, .color = .{ .r = 130, .g = 102, .b = 80, .a = 255 } },
    .{ .pos = .{ 6.0, 0.75, -3.0 }, .size = .{ 1.5, 1.5, 1.5 }, .yaw = 0.85, .color = .{ .r = 148, .g = 116, .b = 92, .a = 255 } },
};

// Whole-room bounds for the caster frame (generous).
const bounds_min: [3]f32 = .{ -7, 0, -7 };
const bounds_max: [3]f32 = .{ 7, 6, 7 };

fn mat(color: rl.Color, shader: rl.Shader) rl.Material {
    var m = rl.LoadMaterialDefault();
    m.shader = shader;
    m.maps[rl.MATERIAL_MAP_DIFFUSE].color = color;
    return m;
}

fn toRl(m: rm.Matrix) rl.Matrix {
    return @bitCast(m);
}

fn run() void {
    const shot = nativeShotArgs();
    const width: c_int = 960;
    const height: c_int = 600;

    rl.SetConfigFlags(rl.FLAG_MSAA_4X_HINT);
    rl.InitWindow(width, height, "fabula shadow-boxes");
    defer rl.CloseWindow();
    rl.SetTargetFPS(targetFps());

    const lit = lit_shader.load();
    if (lit.id == 0) @panic("shadow-boxes: shader load failed");
    defer rl.UnloadShader(lit);
    const cfg: lit_shader.Config = .{
        .dir = .{ -0.6, 1.0, -0.6 }, // overwritten per frame by the sweep
        .light_color = .{ 1.9, 1.6, 1.2, 1.0 }, // bright warm sweep
        .ambient = .{ 0.018, 0.02, 0.025, 1.0 }, // near-black room
    };
    lit_shader.setConfig(lit, cfg);
    const locs = lit_shader.shadowLocs(lit);
    const light_dir_loc = rl.GetShaderLocation(lit, "lightDir");

    const shadow_settings = render_shadow.Settings{};
    var pass: ?render_shadow.Pass = null;
    var shadows_enabled = render_shadow.knobEnabled();
    if (shadows_enabled) {
        if (render_shadow.Pass.init(shadow_settings)) |p| {
            pass = p;
            _ = printf("shadow-boxes: shadows on (depth map %dx%d)\n", shadow_settings.size, shadow_settings.size);
        } else |_| {
            shadows_enabled = false;
            _ = printf("shadow-boxes: shadow FBO failed, rendering shadowless\n");
        }
    } else {
        _ = printf("shadow-boxes: shadows off (FABULA_SHADOWS=0)\n");
    }
    defer if (pass) |*p| p.deinit();

    // Ground + boxes as CPU meshes uploaded once.
    const box_sources = em_alloc.allocator.alloc(rl.Mesh, boxes.len) catch @panic("oom");
    defer {
        for (box_sources) |*m| rl.UnloadMesh(m.*);
        em_alloc.allocator.free(box_sources);
    }
    for (boxes, 0..) |b, i| {
        box_sources[i] = rl.GenMeshCube(b.size[0], b.size[1], b.size[2]);
        rl.UploadMesh(&box_sources[i], false);
    }
    var ground_mesh = rl.GenMeshPlane(30, 30, 1, 1);
    rl.UploadMesh(&ground_mesh, false);

    var ground_mat = mat(.{ .r = 90, .g = 92, .b = 98, .a = 255 }, lit);
    var box_mats: [boxes.len]rl.Material = undefined;
    for (boxes, 0..) |b, i| box_mats[i] = mat(b.color, lit);
    if (!shadows_enabled) {
        const identity = rl.Matrix{ .m0 = 1, .m5 = 1, .m10 = 1, .m15 = 1 };
        lit_shader.setShadow(lit, locs, identity, 0.0, false);
    }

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

    var frames: usize = 0;
    while (!rl.WindowShouldClose()) {
        stats.beginFrame();
        if (rl.IsMouseButtonDown(rl.MOUSE_BUTTON_LEFT)) {
            const d = rl.GetMouseDelta();
            orbit.rotate(d.x, d.y);
        }
        orbit.zoom(rl.GetMouseWheelMove());
        cam.position = v3of(orbit.position());

        // The light sweeps the room like the old spotlight demo: the
        // light sits at `sp` (above the room), and the engine wants the
        // vector TOWARD it (the caster frames from that direction).
        const t: f32 = @floatCast(rl.GetTime() * 0.55); // old demo sweep speed
        const sp: [3]f32 = .{ 6.5 * @cos(t), 8.0, 6.5 * @sin(t) };
        const to_light: [3]f32 = sp;
        rl.SetShaderValue(lit, light_dir_loc, &to_light, rl.SHADER_UNIFORM_VEC3);

        // PASS 1: depth from the light; the VP comes back captured from
        // the same matrices the depth raster uses.
        if (pass) |*p| {
            const caster = render_shadow.Caster.fromBounds(to_light, bounds_min, bounds_max, shadow_settings);
            const light_vp = p.begin(caster);
            ground_mat.shader = p.depth_shader;
            rl.DrawMesh(ground_mesh, ground_mat, toRl(rm.MatrixIdentity()));
            for (boxes, 0..) |b, i| {
                const model = rm.MatrixMultiply(rm.MatrixTranslate(b.pos[0], b.pos[1], b.pos[2]), rm.MatrixRotateY(b.yaw));
                box_mats[i].shader = p.depth_shader;
                rl.DrawMesh(box_sources[i], box_mats[i], toRl(model));
            }
            p.end();
            ground_mat.shader = lit;
            for (&box_mats) |*m| m.shader = lit;
            lit_shader.setShadow(lit, locs, light_vp, shadow_settings.bias, true);
        }

        // PASS 2: scene from the camera.
        rl.BeginDrawing();
        defer rl.EndDrawing();
        rl.ClearBackground(.{ .r = 12, .g = 14, .b = 18, .a = 255 });
        rl.BeginMode3D(cam);
        if (pass) |*p| p.bindSampler(lit, locs.sampler);
        rl.DrawMesh(ground_mesh, ground_mat, toRl(rm.MatrixIdentity()));
        for (boxes, 0..) |b, i| {
            const model = rm.MatrixMultiply(rm.MatrixTranslate(b.pos[0], b.pos[1], b.pos[2]), rm.MatrixRotateY(b.yaw));
            rl.DrawMesh(box_sources[i], box_mats[i], toRl(model));
            stats.recordMesh(@intCast(box_sources[i].triangleCount));
        }
        rl.EndMode3D();

        rl.DrawText("fabula shadow-boxes: dark room + sweeping light + shadows", 10, 10, 18, rl.SKYBLUE);
        if (envFlag("FABULA_SHADOWDBG") and pass != null) {
            const d = pass.?;
            const map = rl.Texture{ .id = d.depth_tex, .width = d.size, .height = d.size, .mipmaps = 1, .format = 0 };
            const dst = rl.Rectangle{ .x = @floatFromInt(width - 148), .y = 52, .width = 96, .height = 96 };
            const src = rl.Rectangle{ .x = 0, .y = 0, .width = @floatFromInt(d.size), .height = @floatFromInt(d.size) };
            rl.DrawTexturePro(map, src, dst, .{ .x = 0, .y = 0 }, 0, .{ .r = 255, .g = 255, .b = 255, .a = 255 });
        }
        var buf: [64]u8 = undefined;
        const label = std.fmt.bufPrintZ(&buf, "FPS: {d}", .{rl.GetFPS()}) catch "FPS: ?";
        rl.DrawText(label.ptr, 10, 34, 18, rl.SKYBLUE);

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
