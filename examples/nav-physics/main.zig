// Phase 3 deliverable 2: navigation combined with physics. Static
// geometry (floor, doorway walls, pillars) exists THREE ways at once —
// one triangle soup for the navmesh bake, static Jolt bodies for
// collision — while dynamic crates are Jolt bodies but never enter the
// bake: paths plan through crate positions, and agents walking them
// bump into crates and shove them (world.raycast probe + impulse),
// which is the whole point: dynamic props are pushable, never
// obstacles.
//
// Agents are engine CharacterVirtuals (src/physics.zig) driven along
// navmesh corners (src/nav.zig). Left-click sends all agents to the
// picked floor point; right-drag orbits the camera (following the
// agents' centroid); N toggles the navmesh debug overlay (same
// technique as examples/nav-agents).
//
// FABULA_PROBE=1 pins agent 0 to a scripted run: spawn (-3, z0) with a
// fixed goal (-9, 0) and a crate at (-6, 0, 0) directly between, so the
// push shows up in FABULA_STATS as the crate's x moving west. Loop:
// fixed-timestep accumulator, character update + world step per fixed
// step (architecture.md); frames via emscripten main loop on web.
const std = @import("std");
const rl = @import("raylib_h");
const camera_mod = @import("camera");
const render_stats = @import("render_stats");
const nav = @import("nav");
const physics = @import("physics");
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
extern fn rlPushMatrix() void;
extern fn rlPopMatrix() void;
extern fn rlMultMatrixf(matf: *const f32) void;

fn v3(p: [3]f32) rl.Vector3 {
    return .{ .x = p[0], .y = p[1], .z = p[2] };
}

// Static level: one soup for the navmesh, static bodies for physics,
// draw pass for visibility. 40x40 floor top at y = 0.
const floor_half: f32 = 20;
const obstacle_list = [_]struct { pos: [3]f32, he: [3]f32 }{
    .{ .pos = .{ 0, 1.2, -8 }, .he = .{ 0.4, 1.2, 6.5 } },
    .{ .pos = .{ 0, 1.2, 8 }, .he = .{ 0.4, 1.2, 6.5 } },
    .{ .pos = .{ -10, 1, -10 }, .he = .{ 1, 1, 1 } },
    .{ .pos = .{ -10, 1, 5 }, .he = .{ 1, 1, 1 } },
    .{ .pos = .{ 10, 1, -5 }, .he = .{ 1, 1, 1 } },
};

// Dynamic crates: pushable, NOT in the navmesh bake.
const crate_half: f32 = 0.4;
const crate_mass: f32 = 4;
const crate_positions = [_][3]f32{
    .{ -6, 0.4, 0 }, // probe lane (FABULA_PROBE)
    .{ -3, 0.4, 0.9 },
    .{ 2, 0.4, -2.5 },
    .{ 4.5, 0.4, 1.5 },
    .{ -1.5, 0.4, 4 },
    .{ 7, 0.4, -6 },
};

const agent_count = 5;
const agent_radius: f32 = 0.3;
const agent_half_height: f32 = 0.5;
const agent_speeds = [_]f32{ 2.0, 2.6, 1.6, 2.2, 1.8 };
const agent_colors = [_]rl.Color{ rl.RED, rl.GOLD, rl.VIOLET, rl.MAGENTA, rl.SKYBLUE };
const walk_speed_probe: f32 = 2.6;

// Push probe: chest-height ray forward; a hit on a crate body gets a
// steady shove along the walk direction. Velocity-set instead of
// impulses: impulses at 60 Hz accumulate explosively, while a velocity
// target is idempotent and stops the pile-up.
const push_probe_len: f32 = 0.75; // agent radius + crate reach
const push_crate_speed: f32 = 1.6;

const Agent = struct {
    character: *physics.Character,
    speed: f32,
    color: rl.Color,
    goal: ?[3]f32 = null,
    path: [nav.straight_max][3]f32 = undefined,
    path_len: usize = 0,
    wp: usize = 0,
    arrive: f32 = 0.4,
};

// FABULA_PROBE fixed lane.
const probe_spawn: [3]f32 = .{ -3, 0.9, 0 };
const probe_goal: [3]f32 = .{ -9, 0.1, 0 };
const probe_crate: [3]f32 = .{ -6, 0.4, 0 };

const Frame = struct {
    allocator: std.mem.Allocator,
    store: physics.Store,
    world: *physics.World,
    navmesh: *nav.Nav,
    origin: physics.Origin,
    prng: nav.random_source.Source,
    agents: [agent_count]Agent,
    crates: [crate_positions.len]physics.BodyId,
    crate_spawn: [crate_positions.len][3]f32,
    cam: rl.Camera,
    orbit: camera_mod.Orbit,
    follow: [3]f32 = .{ 0, 0, 0 },
    stats: render_stats.State = .{},
    click_marker: ?rl.Vector3 = null,
    navmesh_model: ?rl.Model = null,
    show_navmesh: bool = true,
    frames: usize = 0,
    accumulator: f32 = 0,
    shot: ?Shot,
    exit: bool = false,
};

var frame_state: ?*Frame = null;

pub fn main() void {
    run() catch @panic("nav-physics: run failed");
}

fn emscriptenMain(argc: c_int, argv: [*][*:0]u8) callconv(.c) c_int {
    _ = argc;
    _ = argv;
    run() catch @panic("nav-physics: run failed");
    return 0;
}
comptime {
    @export(&emscriptenMain, .{ .name = "__main_argc_argv" });
}

fn isProbeCrate(f: *Frame, body: physics.BodyId) bool {
    for (f.crates) |c| {
        if (c == body) return true;
    }
    return false;
}

fn sendAgent(f: *Frame, agent: *Agent, goal: [3]f32) void {
    agent.goal = goal;
    if (f.navmesh.findPath(agent.character.pos(), goal, &agent.path)) |result| {
        agent.path_len = result.len;
        agent.wp = if (result.len > 1) 1 else 0;
    } else {
        agent.path_len = 0;
        agent.goal = null;
    }
}

fn wander(f: *Frame, agent: *Agent) void {
    var tries: usize = 0;
    while (tries < 8) : (tries += 1) {
        const goal = f.navmesh.randomPoint(f.prng.inner) orelse return;
        sendAgent(f, agent, goal);
        if (agent.goal != null) return;
    }
}

fn run() !void {
    const allocator = em_alloc.allocator;

    // One level soup: navmesh bake + static bodies + draw pass.
    var verts: std.ArrayListUnmanaged(f32) = .empty;
    var tris: std.ArrayListUnmanaged(i32) = .empty;
    defer verts.deinit(allocator);
    defer tris.deinit(allocator);
    try nav.geometry.appendPlane(&verts, &tris, allocator, .{ 0, 0, 0 }, .{ floor_half, floor_half });
    for (obstacle_list) |o| try nav.geometry.appendBox(&verts, &tris, allocator, o.pos, o.he);

    const navmesh = nav.Nav.bake(allocator, .{ .radius = 0.4 }, verts.items, tris.items, null) catch @panic("nav-physics: bake failed");

    // Physics: static bodies from the same soup; crates dynamic, never baked.
    try physics.init(allocator);
    const world = try physics.World.create(allocator, 2048);
    world.setGravity(.{ 0, -9.81, 0 });

    rl.SetConfigFlags(rl.FLAG_MSAA_4X_HINT);
    rl.InitWindow(960, 600, "fabula nav-physics (navmesh + Jolt pushables)");
    rl.SetTargetFPS(targetFps());

    const frame = try allocator.create(Frame);
    frame.* = .{
        .allocator = allocator,
        .store = physics.Store.init(allocator),
        .world = world,
        .navmesh = navmesh,
        .origin = undefined,
        .prng = undefined,
        .agents = undefined,
        .crates = undefined,
        .crate_spawn = undefined,
        .cam = undefined,
        .orbit = undefined,
        .shot = null,
    };
    frame_state = frame;
    frame.origin = try frame.store.intern("nav-physics");
    frame.prng.init(0x5eed12);

    // Static bodies mirror the soup (floor slab + per-obstacle boxes).
    const static_floor = try world.addBody(.{
        .shape = .{ .box = .{ floor_half, 0.5, floor_half } },
        .pos = .{ 0, -0.5, 0 },
        .motion = .static,
        .friction = 0.5,
        .restitution = 0,
    });
    _ = static_floor;
    for (obstacle_list) |o| {
        _ = try world.addBody(.{
            .shape = .{ .box = o.he },
            .pos = o.pos,
            .motion = .static,
            .restitution = 0,
        });
    }

    // Dynamic crates: pushable, never baked.
    for (crate_positions, 0..) |pos, i| {
        const link = try world.spawnLinked(&frame.store, frame.origin, .{
            .shape = .{ .box = .{ crate_half, crate_half, crate_half } },
            .pos = pos,
            .restitution = 0.05,
            .friction = 0.6,
            .mass = crate_mass,
            .angular_damping = 0.8,
        });
        frame.crates[i] = link.body;
        frame.crate_spawn[i] = pos;
    }

    // Agents: physics characters driven along navmesh corners.
    const probe = envFlag("FABULA_PROBE");
    for (0..agent_count) |i| {
        var spawn: [3]f32 = undefined;
        if (probe and i == 0) {
            spawn = probe_spawn;
        } else {
            const p = f3RandomSpawn(frame);
            spawn = .{ p[0], p[1] + agent_half_height + agent_radius, p[2] };
        }
        const character = try world.spawnCharacter(&frame.store, frame.origin, .{
            .half_height = agent_half_height,
            .radius = agent_radius,
            .pos = spawn,
            .max_slope_deg = 50,
            .mass = 20,
            .max_strength = 300,
        });
        frame.agents[i] = .{
            .character = character,
            .speed = if (probe and i == 0) walk_speed_probe else agent_speeds[i],
            .color = agent_colors[i],
        };
        if (probe and i == 0) {
            sendAgent(frame, &frame.agents[i], probe_goal);
        } else {
            wander(frame, &frame.agents[i]);
        }
    }
    // The probe crate sits on agent 0's lane (crate_positions[0]).
    world.physics.optimizeBroadPhase();

    if (!is_web) {
        const probe_note: [*:0]const u8 =
            if (probe) " | PROBE on (agent 0: (-3,0)->(-9,0), crate (-6,0))" else "";
        _ = printf(
            "nav-physics: %u nav polys, %d agents, %d crates%s\n",
            navmesh.poly_count,
            @as(c_int, agent_count),
            @as(c_int, crate_positions.len),
            probe_note,
        );
    }

    // Navmesh debug overlay (same technique as examples/nav-agents).
    const c_alloc = em_alloc.allocator;
    const surface = try navmesh.debugSurface(allocator);
    defer surface.deinit(allocator);
    if (surface.verts.len / 3 <= std.math.maxInt(u16)) {
        const vert_count = surface.verts.len / 3;
        const tri_count = surface.tris.len / 3;
        const draw_verts = try c_alloc.alloc(f32, surface.verts.len);
        @memcpy(draw_verts, surface.verts);
        var k: usize = 1;
        while (k < draw_verts.len) : (k += 3) draw_verts[k] += 0.02;
        const indices = try c_alloc.alloc(c_ushort, surface.tris.len);
        for (surface.tris, 0..) |t, kk| indices[kk] = @intCast(t);
        const normals = try c_alloc.alloc(f32, surface.verts.len);
        k = 0;
        while (k < normals.len) : (k += 3) {
            normals[k] = 0;
            normals[k + 1] = 1;
            normals[k + 2] = 0;
        }
        const colors = try c_alloc.alloc(u8, vert_count * 4);
        k = 0;
        while (k < colors.len) : (k += 4) {
            colors[k] = 190;
            colors[k + 1] = 110;
            colors[k + 2] = 255;
            colors[k + 3] = 165;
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
        frame.navmesh_model.?.materials[0].shader = navmeshShader();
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

    if (is_web) {
        emscripten_set_main_loop(&frameStep, 0, 1);
        return;
    }
    while (!rl.WindowShouldClose()) {
        frameStep();
        if (frame.exit) break;
    }

    if (frame.navmesh_model) |m| rl.UnloadModel(m);
    frame.world.destroy();
    frame.store.deinit();
    frame.navmesh.destroy();
    allocator.destroy(frame);
    frame_state = null;
    rl.CloseWindow();
    physics.deinit();
}

fn f3RandomSpawn(f: *Frame) [3]f32 {
    // Random walkable point; fall back to the plaza center.
    return f.navmesh.randomPoint(f.prng.inner) orelse .{ 3, 0.1, 0 };
}

// Unlit vertex-color shader for the navmesh overlay (GLSL 330 native,
// 300 es web). The default model shader re-lights meshes, so vertex
// alpha never reaches the framebuffer through it.
const navmesh_vs_native =
    "#version 330\n" ++
    "in vec3 vertexPosition;\nin vec4 vertexColor;\n" ++
    "uniform mat4 mvp;\nout vec4 fragColor;\n" ++
    "void main() { fragColor = vertexColor; gl_Position = mvp * vec4(vertexPosition, 1.0); }\n";
const navmesh_vs_web =
    "#version 300 es\nprecision highp float;\n" ++
    "in vec3 vertexPosition;\nin vec4 vertexColor;\n" ++
    "uniform mat4 mvp;\nout vec4 fragColor;\n" ++
    "void main() { fragColor = vertexColor; gl_Position = mvp * vec4(vertexPosition, 1.0); }\n";
const navmesh_fs_native =
    "#version 330\n" ++
    "in vec4 fragColor;\nout vec4 finalColor;\n" ++
    "void main() { finalColor = fragColor; }\n";
const navmesh_fs_web =
    "#version 300 es\nprecision highp float;\n" ++
    "in vec4 fragColor;\nout vec4 finalColor;\n" ++
    "void main() { finalColor = fragColor; }\n";

fn navmeshShader() rl.Shader {
    return rl.LoadShaderFromMemory(
        (if (is_web) navmesh_vs_web else navmesh_vs_native).ptr,
        (if (is_web) navmesh_fs_web else navmesh_fs_native).ptr,
    );
}

fn frameStep() callconv(.c) void {
    const f = frame_state.?;

    f.stats.beginFrame();

    if (rl.IsKeyPressed(rl.KEY_N)) f.show_navmesh = !f.show_navmesh;

    // Left-click: send every agent to the picked floor point (screen
    // ray vs y = 0 plane; the navmesh rejects off-mesh goals).
    if (rl.IsMouseButtonPressed(rl.MOUSE_BUTTON_LEFT) and !rl.IsMouseButtonDown(rl.MOUSE_BUTTON_RIGHT)) {
        const ray = rl.GetScreenToWorldRay(rl.GetMousePosition(), f.cam);
        if (ray.direction.y < -0.001) {
            const t = -ray.position.y / ray.direction.y;
            const click_x = ray.position.x + ray.direction.x * t;
            const click_z = ray.position.z + ray.direction.z * t;
            f.click_marker = v3(.{ click_x, 0.02, click_z });
            const probe = envFlag("FABULA_PROBE");
            for (&f.agents, 0..) |*agent, i| {
                if (probe and i == 0) continue; // agent 0 stays scripted
                sendAgent(f, agent, .{ click_x, 0.1, click_z });
            }
        }
    }

    // Fixed timestep: per character — push probe, walk along corners —
    // then one world step. Catch-up capped like examples/physics-shapes.
    const dt: f32 = @floatCast(rl.GetFrameTime());
    if (!rl.IsWindowHidden()) f.accumulator += dt;
    var steps: usize = 0;
    while (f.accumulator >= 1.0 / 60.0) {
        const h = 1.0 / 60.0;
        for (&f.agents) |*agent| {
            const ch = agent.character;
            const pos = ch.pos();
            if (agent.path_len == 0 or agent.wp >= agent.path_len) {
                if (ch.isOnGround()) {
                    if (envFlag("FABULA_PROBE") and agent == &f.agents[0]) {
                        sendAgent(f, agent, probe_goal);
                    } else {
                        wander(f, agent);
                    }
                }
                ch.setVelocity(.{ 0, ch.velocity()[1], 0 });
                continue;
            }
            const target = agent.path[agent.wp];
            var dx = target[0] - pos[0];
            var dz = target[2] - pos[2];
            const dist = @sqrt(dx * dx + dz * dz);
            if (dist < agent.arrive) {
                agent.wp += 1;
                continue;
            }
            dx /= dist;
            dz /= dist;
            const speed = agent.speed;
            // Push: probe ahead at chest height; shoving a crate sets a
            // steady velocity along the walk direction (see comment on
            // push_probe_len).
            const chest = [3]f32{ pos[0], pos[1] - agent_half_height, pos[2] };
            const ahead = [3]f32{ pos[0] + dx * push_probe_len, chest[1], pos[2] + dz * push_probe_len };
            if (f.world.raycast(chest, ahead)) |hit| {
                if (isProbeCrate(f, hit.body)) {
                    f.world.setLinearVelocity(hit.body, .{ dx * push_crate_speed, 0.4, dz * push_crate_speed });
                }
            }
            ch.setVelocity(.{ dx * speed, ch.velocity()[1], dz * speed });
        }
        for (&f.agents) |*agent| agent.character.update(h);
        f.world.step(h) catch @panic("physics step failed");
        f.accumulator -= h;
        steps += 1;
        if (steps >= 5) {
            f.accumulator = 0;
            break;
        }
    }
    f.world.sync(&f.store);
    f.world.syncCharacters(&f.store);

    if (rl.IsMouseButtonDown(rl.MOUSE_BUTTON_RIGHT)) {
        const d = rl.GetMouseDelta();
        f.orbit.rotate(d.x, d.y);
    }
    f.orbit.zoom(rl.GetMouseWheelMove());
    // Camera damped-follows the agents' centroid, height locked to the
    // floor so landing/jumping agents don't bob it. The damp keeps the
    // view stable while the agents scatter to their own goals.
    var centroid = [3]f32{ 0, 0, 0 };
    for (&f.agents) |*agent| {
        const p = agent.character.pos();
        centroid[0] += p[0] / agent_count;
        centroid[2] += p[2] / agent_count;
    }
    const fade: f32 = 1.0 - @exp(-dt * 3.0);
    f.follow[0] += (centroid[0] - f.follow[0]) * fade;
    f.follow[2] += (centroid[2] - f.follow[2]) * fade;
    f.orbit.target = .{ f.follow[0], 0, f.follow[2] };
    f.cam.position = v3(f.orbit.position());
    f.cam.target = v3(f.orbit.target);

    rl.BeginDrawing();
    defer rl.EndDrawing();

    rl.ClearBackground(rl.SKYBLUE);

    rl.BeginMode3D(f.cam);
    // Level: floor plane + the same boxes the navmesh was baked from.
    rl.DrawPlane(.{ .x = 0, .y = 0, .z = 0 }, .{ .x = floor_half * 2, .y = floor_half * 2 }, rl.DARKGREEN);
    for (obstacle_list) |o| {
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

    // Crates: dynamic bodies drawn from their synced store transforms
    // (column-major matrices — see the toMat lesson in the journal).
    var tris: usize = 0;
    for (&f.crates) |body| {
        var found: ?*const physics.Transform = null;
        for (f.world.links.items) |*link| {
            if (link.body == body) {
                found = f.store.transform(link.entity);
            }
        }
        const t = found orelse continue;
        var m = physics.toMat(t.*);
        rlPushMatrix();
        rlMultMatrixf(@ptrCast(&m));
        rl.DrawCube(.{ .x = 0, .y = 0, .z = 0 }, crate_half * 2, crate_half * 2, crate_half * 2, rl.ORANGE);
        rl.DrawCubeWires(.{ .x = 0, .y = 0, .z = 0 }, crate_half * 2, crate_half * 2, crate_half * 2, rl.MAROON);
        rlPopMatrix();
        tris += 24;
    }

    // Navmesh debug overlay (N toggles): drawn last inside the 3D pass
    // with a batch flush so it blends over the floor committed above.
    if (f.show_navmesh) {
        if (f.navmesh_model) |nm| {
            rlDrawRenderBatchActive();
            rl.BeginBlendMode(rl.BLEND_ALPHA);
            rl.DrawMesh(nm.meshes[0], nm.materials[0], rl.Matrix{ .m0 = 1, .m5 = 1, .m10 = 1, .m15 = 1 });
            rl.EndBlendMode();
            f.stats.recordMesh(@intCast(nm.meshes[0].triangleCount));
        }
    }

    // Goals + path polylines.
    for (&f.agents) |*agent| {
        const col = agent.color;
        var w: usize = agent.wp;
        while (w + 1 < agent.path_len) : (w += 1) {
            rl.DrawLine3D(v3(agent.path[w]), v3(agent.path[w + 1]), col);
            tris += 2;
        }
        if (agent.goal) |g| {
            rl.DrawSphereWires(.{ .x = g[0], .y = 0.35, .z = g[2] }, 0.25, 4, 8, col);
            tris += 96;
        }
    }
    if (f.click_marker) |mk| {
        rl.DrawSphereWires(mk, 0.4, 6, 12, rl.WHITE);
        tris += 144;
    }

    // Agents on top of their physics positions.
    for (&f.agents) |*agent| {
        const p = agent.character.pos();
        rl.DrawCylinder(
            .{ .x = p[0], .y = p[1] - agent_half_height, .z = p[2] },
            agent_radius,
            agent_radius,
            agent_half_height * 2,
            10,
            agent.color,
        );
        rl.DrawCylinderWires(
            .{ .x = p[0], .y = p[1] - agent_half_height, .z = p[2] },
            agent_radius,
            agent_radius,
            agent_half_height * 2,
            10,
            rl.BLACK,
        );
        tris += 60;
    }

    rl.EndMode3D();

    var label_buf: [256]u8 = undefined;
    const label = std.fmt.bufPrintZ(
        &label_buf,
        "fabula nav-physics: {d} nav polys, {d} crates | left-click moves agents; crates push; N navmesh",
        .{ f.navmesh.poly_count, crate_positions.len },
    ) catch unreachable;
    rl.DrawText(label.ptr, 10, 10, 18, rl.DARKGREEN);
    var fps_buf: [16]u8 = undefined;
    const fps = std.fmt.bufPrintZ(&fps_buf, "FPS: {d}", .{rl.GetFPS()}) catch unreachable;
    rl.DrawText(fps.ptr, 10, 34, 18, rl.DARKGREEN);

    f.stats.endFrame(@intCast(rl.GetFPS()));
    if (!is_web and envFlag("FABULA_STATS") and f.frames % 60 == 0) {
        const a0 = f.agents[0].character.pos();
        const a0_state: c_int = @intCast(f.agents[0].path_len);
        const a0_wp: c_int = @intCast(f.agents[0].wp);
        const a0_goal: c_int = @intFromBool(f.agents[0].goal != null);
        const a0_gnd: c_int = @intFromBool(f.agents[0].character.isOnGround());
        _ = printf(
            "agent0: x=%.2f y=%.2f z=%.2f ground=%d goal=%d path_len=%d wp=%d\n",
            a0[0],
            a0[1],
            a0[2],
            a0_gnd,
            a0_goal,
            a0_state,
            a0_wp,
        );
        for (&f.crates, 0..) |body, i| {
            const p = f.world.posOf(body);
            const crate_index: c_int = @intCast(i);
            _ = printf(
                "crate%d: x=%.2f y=%.2f z=%.2f\n",
                crate_index,
                p[0],
                p[1],
                p[2],
            );
        }
    }
    f.frames += 1;
    if (f.shot) |shot| {
        if (f.frames >= shot.frames) {
            rlDrawRenderBatchActive();
            rl.TakeScreenshot(shot.path.ptr);
            f.exit = true;
        }
    }
}
