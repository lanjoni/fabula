// Phase 3 milestone: navmesh bake + Detour path query on the engine nav
// seam (src/nav.zig). The level is a static-geometry triangle soup
// (floor + walls/pillars with a doorway) — the same soup bakes the
// navmesh and draws the level, which is the whole point: agents plan
// through exactly the geometry they see. Agents wander to random
// walkable points and follow the straight-path corners; left-click
// sends them all to a picked floor point. No physics yet — dynamic
// props outside the bake are the follow-up deliverable (Phase 3,
// session 2), per docs/protocol.md nav/.
//
// Loop matches examples/physics-shapes: native runs the synchronous
// raylib loop; web runs one frame per emscripten_set_main_loop callback.
const std = @import("std");
const rl = @import("raylib_h");
const camera_mod = @import("camera");
const render_stats = @import("render_stats");
const nav = @import("nav");
const em_alloc = @import("em_alloc");

extern fn getenv(name: [*:0]const u8) ?[*:0]u8;
extern fn printf(fmt: [*:0]const u8, ...) c_int;
extern fn emscripten_set_main_loop(cb: *const fn () callconv(.c) void, fps: c_int, simulate_infinite_loop: c_int) void;

const is_web = @import("builtin").cpu.arch.isWasm();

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

extern fn rlDrawRenderBatchActive() void;
extern fn rlTakeScreenshot(path: [*:0]const u8) void;

fn v3(p: [3]f32) rl.Vector3 {
    return .{ .x = p[0], .y = p[1], .z = p[2] };
}

fn f3(v: rl.Vector3) [3]f32 {
    return .{ v.x, v.y, v.z };
}

// Static level: 40x40 floor, two walls leaving a 3 m doorway, three
// pillars. Obstacles live in a fixed table that both the nav bake and
// the draw pass walk — one source of truth.
const floor_half: f32 = 20;
const doorway_half: f32 = 1.5;

const Obstacle = struct { pos: [3]f32, he: [3]f32 };
const obstacles = [_]Obstacle{
    // Doorway walls on x = 0 (gap z in -1.5..1.5).
    .{ .pos = .{ 0, 1.2, -8 }, .he = .{ 0.4, 1.2, 6.5 } },
    .{ .pos = .{ 0, 1.2, 8 }, .he = .{ 0.4, 1.2, 6.5 } },
    // Pillars west and east of the doorway.
    .{ .pos = .{ -10, 1, -10 }, .he = .{ 1, 1, 1 } },
    .{ .pos = .{ -10, 1, 5 }, .he = .{ 1, 1, 1 } },
    .{ .pos = .{ 10, 1, -5 }, .he = .{ 1, 1, 1 } },
};

const agent_count = 6;
const agent_speeds = [_]f32{ 2.0, 2.6, 1.6, 2.2, 1.8, 2.4 };
const agent_colors = [_]rl.Color{
    rl.RED,     rl.GOLD,  rl.VIOLET,
    rl.MAGENTA, rl.GREEN, rl.SKYBLUE,
};
const agent_radius: f32 = 0.3;

const Agent = struct {
    pos: [3]f32,
    goal: ?[3]f32 = null,
    path: [nav.straight_max][3]f32 = undefined,
    path_len: usize = 0,
    wp: usize = 0, // next corner to walk toward
    arrive: f32 = 0.25,
};

// Per-frame state; the web main loop never returns, so this stays alive
// for the page's lifetime (no teardown on web).
const Frame = struct {
    allocator: std.mem.Allocator,
    navmesh: *nav.Nav,
    // Debug overlay: the walkable surface as an uploaded raylib mesh,
    // null when the mesh is too big for 16-bit indices.
    navmesh_model: ?rl.Model = null,
    show_navmesh: bool = true,
    agents: [agent_count]Agent,
    prng: nav.random_source.Source,
    cam: rl.Camera,
    orbit: camera_mod.Orbit,
    stats: render_stats.State = .{},
    click_marker: ?rl.Vector3 = null,
    frames: usize = 0,
    shot: ?Shot,
    exit: bool = false,
};

var frame_state: ?*Frame = null;

// Sends one agent toward `goal`; a null result (unreachable) clears the
// current path. The first corner duplicates the start, so walking skips
// it.
fn sendAgent(f: *Frame, agent: *Agent, goal: [3]f32) void {
    agent.goal = goal;
    if (f.navmesh.findPath(agent.pos, goal, &agent.path)) |result| {
        agent.path_len = result.len;
        agent.wp = if (result.len > 1) 1 else 0;
    } else {
        agent.path_len = 0;
        agent.goal = null;
    }
}

// Wander goal: a random walkable point; retry, since a sample can land
// closer than the arrival threshold and yield a degenerate path.
fn wander(f: *Frame, agent: *Agent) void {
    var tries: usize = 0;
    while (tries < 8) : (tries += 1) {
        const goal = f.navmesh.randomPoint(f.prng.inner) orelse return;
        sendAgent(f, agent, goal);
        if (agent.goal != null) return;
    }
}

fn pickRandomGoal(f: *Frame) [3]f32 {
    return f.navmesh.randomPoint(f.prng.inner) orelse .{ 0, 0, 0 };
}

pub fn main() void {
    run() catch @panic("nav-agents: run failed");
}

fn emscriptenMain(argc: c_int, argv: [*][*:0]u8) callconv(.c) c_int {
    _ = argc;
    _ = argv;
    run() catch @panic("nav-agents: run failed");
    return 0;
}
comptime {
    @export(&emscriptenMain, .{ .name = "__main_argc_argv" });
}

fn run() !void {
    const allocator = em_alloc.allocator;

    // Level triangle soup: one source of truth for the bake and the
    // draw pass.
    var verts: std.ArrayListUnmanaged(f32) = .empty;
    var tris: std.ArrayListUnmanaged(i32) = .empty;
    try nav.geometry.appendPlane(&verts, &tris, allocator, .{ 0, 0, 0 }, .{ floor_half, floor_half });
    for (obstacles) |o| try nav.geometry.appendBox(&verts, &tris, allocator, o.pos, o.he);

    // Bake the walkable surface once (Recast); queries per frame (Detour).
    // Recast hides its failure reason in the log buffer; surface it on
    // stderr before the panic so a bad level is diagnosable.
    var bake_log: [nav.bake_log_size]u8 = undefined;
    const navmesh = nav.Nav.bake(allocator, .{}, verts.items, tris.items, &bake_log) catch |e| {
        if (e == error.BakeFailed) {
            _ = printf("nav-agents: bake failed: %s\n", &bake_log);
        }
        return e;
    };
    verts.deinit(allocator);
    tris.deinit(allocator);

    rl.SetConfigFlags(rl.FLAG_MSAA_4X_HINT);
    rl.InitWindow(960, 600, "fabula nav-agents (Recast bake + Detour paths)");
    rl.SetTargetFPS(targetFps());

    const frame = try allocator.create(Frame);
    frame.* = .{
        .allocator = allocator,
        .navmesh = navmesh,
        .agents = undefined,
        .prng = undefined,
        .cam = undefined,
        .orbit = undefined,
        .shot = null,
    };

    // Unlit vertex-color shader for the navmesh overlay (GLSL 330
    // native, 300 es on web). Without it the default model shader
    // re-lights the mesh and vertex alpha never reaches the
    // framebuffer, so the overlay reads as opaque.
    const navmesh_vs_code =
        if (is_web)
            "#version 300 es\nprecision highp float;\n" ++
                "in vec3 vertexPosition;\nin vec4 vertexColor;\n" ++
                "uniform mat4 mvp;\nout vec4 fragColor;\n" ++
                "void main() { fragColor = vertexColor; gl_Position = mvp * vec4(vertexPosition, 1.0); }\n"
        else
            "#version 330\n" ++
                "in vec3 vertexPosition;\nin vec4 vertexColor;\n" ++
                "uniform mat4 mvp;\nout vec4 fragColor;\n" ++
                "void main() { fragColor = vertexColor; gl_Position = mvp * vec4(vertexPosition, 1.0); }\n";
    const navmesh_fs_code =
        if (is_web)
            "#version 300 es\nprecision highp float;\n" ++
                "in vec4 fragColor;\nout vec4 finalColor;\n" ++
                "void main() { finalColor = fragColor; }\n"
        else
            "#version 330\n" ++
                "in vec4 fragColor;\nout vec4 finalColor;\n" ++
                "void main() { finalColor = fragColor; }\n";
    const navmesh_shader = rl.LoadShaderFromMemory(navmesh_vs_code.ptr, navmesh_fs_code.ptr);

    // Debug overlay: the walkable surface as one raylib mesh, uploaded
    // once and drawn last so it blends over the floor that already
    // rendered. Lifted 2 cm off the
    // floor so it z-fights nothing; +Y normals keep the default shader
    // happy (the surface is xz-planar by construction).
    {
        const surface = try navmesh.debugSurface(allocator);
        defer surface.deinit(allocator);
        const vert_count = surface.verts.len / 3;
        const tri_count = surface.tris.len / 3;
        if (vert_count <= std.math.maxInt(u16)) {
            // em_alloc is malloc-family (posix_memalign/free on native,
            // dlmalloc on web): raylib owns these arrays and frees them
            // with its internal RL_FREE (free()) on UnloadModel.
            const rlib_alloc = em_alloc.allocator;
            const draw_verts = try rlib_alloc.alloc(f32, surface.verts.len);
            @memcpy(draw_verts, surface.verts);
            var i: usize = 1;
            while (i < draw_verts.len) : (i += 3) draw_verts[i] += 0.02;
            const indices = try rlib_alloc.alloc(c_ushort, surface.tris.len);
            for (surface.tris, 0..) |t, k| indices[k] = @intCast(t);
            const normals = try rlib_alloc.alloc(f32, surface.verts.len);
            var p: usize = 0;
            while (p < normals.len) : (p += 3) {
                normals[p] = 0;
                normals[p + 1] = 1;
                normals[p + 2] = 0;
            }
            const colors = try rlib_alloc.alloc(u8, vert_count * 4);
            p = 0;
            while (p < colors.len) : (p += 4) {
                colors[p] = 190;
                colors[p + 1] = 110;
                colors[p + 2] = 255;
                colors[p + 3] = 165;
            }
            var mesh = rl.Mesh{
                .vertexCount = @intCast(vert_count),
                .triangleCount = @intCast(tri_count),
                .vertices = draw_verts.ptr,
                .normals = normals.ptr,
                .colors = colors.ptr,
                .indices = indices.ptr,
            };
            rl.UploadMesh(&mesh, false);
            frame.navmesh_model = rl.LoadModelFromMesh(mesh);
            // Own unlit shader: the default model shader re-lights the
            // mesh, so vertex alpha never reaches the framebuffer.
            frame.navmesh_model.?.materials[0].shader = navmesh_shader;
        } else {
            _ = printf("nav-agents: navmesh too large for a 16-bit-index debug mesh (%d verts)\n", @as(c_int, @intCast(vert_count)));
        }
    }
    frame_state = frame;
    frame.prng.init(0xfab1a);

    // Agents start scattered on the mesh and immediately wander.
    for (&frame.agents) |*agent| {
        const p = pickRandomGoal(frame);
        agent.* = .{ .pos = p, .arrive = 0.25 };
        wander(frame, agent);
    }

    const center = [3]f32{ 0, 0, 0 };
    var orbit = camera_mod.Orbit{};
    orbit.frame(center, 30.0);

    frame.cam = .{
        .position = v3(orbit.position()),
        .target = v3(center),
        .up = .{ .x = 0, .y = 1, .z = 0 },
        .fovy = 45.0,
        .projection = rl.CAMERA_PERSPECTIVE,
    };
    frame.orbit = orbit;
    frame.shot = nativeShotArgs();

    if (!is_web) {
        _ = printf(
            "nav-agents: %u nav polys, %d agents\n",
            frame.navmesh.poly_count,
            @as(c_int, agent_count),
        );
    }

    if (is_web) {
        emscripten_set_main_loop(&frameStep, 0, 1);
        return;
    }
    while (!rl.WindowShouldClose()) {
        frameStep();
        if (frame.exit) break;
    }

    if (frame.navmesh_model) |m| rl.UnloadModel(m);
    rl.UnloadShader(navmesh_shader);
    frame.navmesh.destroy();
    allocator.destroy(frame);
    frame_state = null;
    rl.CloseWindow();
}

fn frameStep() callconv(.c) void {
    const f = frame_state.?;

    f.stats.beginFrame();
    const dt: f32 = @floatCast(rl.GetFrameTime());

    // N toggles the navmesh debug overlay.
    if (rl.IsKeyPressed(rl.KEY_N)) {
        f.show_navmesh = !f.show_navmesh;
        if (!is_web) {
            const label_state: [*:0]const u8 = if (f.show_navmesh) "on" else "off";
            _ = printf("nav-agents: navmesh debug %s\n", label_state);
        }
    }

    // Left-click: send every agent to the picked floor point (screen
    // ray vs the y = 0 plane; the navmesh snapping is what rejects
    // points inside walls, via findPath returning null).
    if (rl.IsMouseButtonPressed(rl.MOUSE_BUTTON_LEFT) and !rl.IsMouseButtonDown(rl.MOUSE_BUTTON_RIGHT)) {
        const ray = rl.GetScreenToWorldRay(rl.GetMousePosition(), f.cam);
        if (ray.direction.y < -0.001) {
            const t = -ray.position.y / ray.direction.y;
            const goal = [3]f32{
                ray.position.x + ray.direction.x * t,
                0,
                ray.position.z + ray.direction.z * t,
            };
            f.click_marker = v3(goal);
            var sent: usize = 0;
            for (&f.agents) |*agent| {
                sendAgent(f, agent, goal);
                if (agent.goal != null) sent += 1;
            }
            f.click_marker = v3(goal);
            if (!is_web and sent < f.agents.len) {
                _ = printf("nav-agents: %d/%d agents could not reach (%.1f, %.1f)\n", @as(c_int, @intCast(sent)), @as(c_int, @intCast(f.agents.len)), goal[0], goal[2]);
            }
        }
    }

    // Agents follow their corners; on arrival (or no path), wander again.
    // Movement is kinematic on the walkable surface, dt-integrated with
    // no accumulator: nav is advisory here, not a simulation contract.
    for (&f.agents, agent_speeds) |*agent, speed| {
        if (agent.path_len == 0) {
            wander(f, agent);
            continue;
        }
        const target = agent.path[agent.wp];
        var dx = target[0] - agent.pos[0];
        var dz = target[2] - agent.pos[2];
        const dist = @sqrt(dx * dx + dz * dz);
        if (dist < agent.arrive) {
            agent.wp += 1;
            if (agent.wp >= agent.path_len) {
                agent.path_len = 0;
                wander(f, agent);
            }
            continue;
        }
        const move = @min(speed * dt, dist);
        dx /= dist;
        dz /= dist;
        agent.pos[0] += dx * move;
        agent.pos[2] += dz * move;
    }

    if (rl.IsMouseButtonDown(rl.MOUSE_BUTTON_RIGHT)) {
        const d = rl.GetMouseDelta();
        f.orbit.rotate(d.x, d.y);
    }
    f.orbit.zoom(rl.GetMouseWheelMove());
    f.cam.position = v3(f.orbit.position());
    f.cam.target = v3(f.orbit.target);

    rl.BeginDrawing();
    defer rl.EndDrawing();

    rl.ClearBackground(rl.SKYBLUE);

    rl.BeginMode3D(f.cam);
    // Level: the same boxes the navmesh was baked from.
    rl.DrawPlane(.{ .x = 0, .y = 0, .z = 0 }, .{ .x = floor_half * 2, .y = floor_half * 2 }, rl.DARKGREEN);
    for (obstacles) |o| {
        rl.DrawCube(
            .{ .x = o.pos[0], .y = o.pos[1], .z = o.pos[2] },
            o.he[0] * 2,
            o.he[1] * 2,
            o.he[2] * 2,
            rl.GRAY,
        );
        rl.DrawCubeWires(
            .{ .x = o.pos[0], .y = o.pos[1], .z = o.pos[2] },
            o.he[0] * 2,
            o.he[1] * 2,
            o.he[2] * 2,
            rl.DARKGRAY,
        );
    }

    var tris: usize = 0;
    rl.DrawGrid(40, 1.0);

    // Paths as polylines, goals as small spheres.
    for (&f.agents, 0..) |*agent, i| {
        const col = agent_colors[i];
        var w: usize = agent.wp;
        while (w + 1 < agent.path_len) : (w += 1) {
            rl.DrawLine3D(v3(agent.path[w]), v3(agent.path[w + 1]), col);
            tris += 2;
        }
        var h: usize = 0;
        while (h + 1 < agent.wp) : (h += 1) {
            // Walked part stays visible, dimmed.
            rl.DrawLine3D(v3(agent.path[h]), v3(agent.path[h + 1]), rl.Color.Fade(col, 0.25));
            tris += 2;
        }
        if (agent.goal) |g| {
            rl.DrawSphereWires(.{ .x = g[0], .y = 0.35, .z = g[2] }, 0.25, 4, 8, col);
            tris += 96;
        }
    }

    // Click marker.
    if (f.click_marker) |m| {
        rl.DrawSphereWires(m, 0.4, 6, 12, rl.WHITE);
        tris += 144;
    }

    // Agents: short cylinders on the floor, wire rim for visibility.
    for (&f.agents, 0..) |*agent, i| {
        const col = agent_colors[i];
        rl.DrawCylinder(
            .{ .x = agent.pos[0], .y = 0, .z = agent.pos[2] },
            agent_radius,
            agent_radius,
            1.0,
            10,
            col,
        );
        rl.DrawCylinderWires(
            .{ .x = agent.pos[0], .y = 0, .z = agent.pos[2] },
            agent_radius,
            agent_radius,
            1.0,
            10,
            rl.BLACK,
        );
        tris += 60;
    }

    // Debug overlay of the walkable surface (N toggles). Mesh built at
    // upload time; one draw call.
    if (f.show_navmesh) {
        if (f.navmesh_model) |m| {
            rlDrawRenderBatchActive();
            rl.BeginBlendMode(rl.BLEND_ALPHA);
            rl.DrawMesh(m.meshes[0], m.materials[0], rl.Matrix{ .m0 = 1, .m5 = 1, .m10 = 1, .m15 = 1 });
            rl.EndBlendMode();
            f.stats.recordMesh(@intCast(m.meshes[0].triangleCount));
        }
    }
    rl.EndMode3D();

    var label_buf: [256]u8 = undefined;
    const label = std.fmt.bufPrintZ(
        &label_buf,
        "fabula nav-agents: {d} nav polys | navmesh: {s} (N) | left-click sends all agents; right-drag orbits",
        .{ f.navmesh.poly_count, if (f.show_navmesh) "on" else "off" },
    ) catch unreachable;
    rl.DrawText(label.ptr, 10, 10, 18, rl.DARKGREEN);
    var fps_buf: [16]u8 = undefined;
    const fps = std.fmt.bufPrintZ(&fps_buf, "FPS: {d}", .{rl.GetFPS()}) catch unreachable;
    rl.DrawText(fps.ptr, 10, 34, 18, rl.DARKGREEN);

    f.stats.endFrame(@intCast(rl.GetFPS()));
    if (!is_web and envFlag("FABULA_STATS") and f.frames % 60 == 0) {
        const s = f.stats.read();
        _ = printf(
            "render/stats: fps=%d draw-calls=%d triangles=%d\n",
            s.fps,
            s.draw_calls,
            s.triangles,
        );
    }
    f.frames += 1;
    if (f.shot) |s| {
        if (f.frames >= s.frames) {
            rlDrawRenderBatchActive();
            rl.TakeScreenshot(s.path.ptr);
            f.exit = true;
        }
    }
}
