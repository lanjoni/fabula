// Phase 2 milestone: port of Jolt's official Hello World example
// (jrouwe/JoltPhysics HelloWorld.cpp, CC0) on the engine physics seam
// (src/physics.zig), with the pyramid layout from the Jolt performance
// test's PyramidScene.h. Basic shapes render via raylib primitives;
// bodies sync through the ECS store every frame. Left-click shoots a
// ball where the cursor points. Right-drag orbits the camera.
//
// Loop: native runs the synchronous raylib loop; web runs one frame per
// emscripten_set_main_loop callback (rAF), so the wasm bundle needs no
// ASYNCIFY — the instrument measured 6x on Jolt's hot loops, and the
// sync loop also pays a full stack unwind/rewind every frame through
// emscripten_sleep inside WindowShouldClose. The web path never returns
// from run(), so teardown defers never fire there.
const std = @import("std");
const rl = @import("raylib_h");
const camera_mod = @import("camera");
const render_stats = @import("render_stats");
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

// rlgl state fns are compiled into raylib but not declared in raylib.h.
extern fn rlDrawRenderBatchActive() void;
extern fn rlPushMatrix() void;
extern fn rlPopMatrix() void;
extern fn rlMultMatrixf(matf: *const f32) void;

fn v3(p: [3]f32) rl.Vector3 {
    return .{ .x = p[0], .y = p[1], .z = p[2] };
}

fn f3(v: rl.Vector3) [3]f32 {
    return .{ v.x, v.y, v.z };
}

// HelloWorld floor: a large static box, top face at y = 0.
const floor_half: [3]f32 = .{ 30, 1, 30 };
const floor_pos: [3]f32 = .{ 0, -1, 0 };

// PyramidScene layout, scaled to a 1 m box.
const pyramid_height = 6;
const box_size: f32 = 1.0;
const box_sep: f32 = 0.1;

// HelloWorld drop: an initial sphere given downward velocity (also the
// shape gallery: capsule and cylinder drop beside it).
const drop_pos: [3]f32 = .{ -4, 2, 0 };
const drop_vel: [3]f32 = .{ 0, -5, 0 };

// Ball launcher (the samples app's click-launch, minus the ray test).
const ball_radius: f32 = 0.4;
const ball_speed: f32 = 45.0;

// Static arena: one long low wall fences the far north. Pyramid is
// open west; ramps sit just east of the spawn, rising EASTWARD with
// their low ends facing the plaza (camera starts facing the pyramid,
// so walking 'backwards' straight east climbs). The walkable one is
// 20 deg (max_slope 50); the steep one is 60 deg and gets refused.
const char_half_height: f32 = 0.5;
const char_radius: f32 = 0.3;
const char_start: [3]f32 = .{ 5, 0.8, -1.2 }; // open plaza: pyramid west, ramps east
const walk_speed: f32 = 4.0;
const jump_speed: f32 = 6.5;

// Static arena geometry: quats about Z for the ramps (rise east).
fn zRot(deg: f32) [4]f32 {
    const h = std.math.degreesToRadians(deg) / 2.0;
    return .{ 0, 0, @sin(h), @cos(h) };
}

// PyramidScene: boxes. 4 kg each: the engine's Jolt default density is
// 1000 kg/m^3 (a 1 ton cube), which no gameplay push can move.
const crate_mass: f32 = 4.0;

const Kind = enum { floor, box, sphere, capsule, cylinder, ball, wall };

const Scene = struct {
    body: physics.BodyId,
    kind: Kind,
    // Draw parameters per kind.
    he: [3]f32 = .{ 0.5, 0.5, 0.5 }, // box half extents
    radius: f32 = 0.5,
    half_height: f32 = 0.5,
    col: rl.Color = rl.ORANGE,
    // Static props draw from this transform (no ECS link).
    tf: ?physics.Transform = null,
};

// Per-frame state: locals of the one-frame body, shared by the native
// loop and the web rAF callback. The web main loop never returns, so
// this stays alive for the page's lifetime (no teardown on web).
const Frame = struct {
    allocator: std.mem.Allocator,
    store: physics.Store,
    world: *physics.World,
    origin: physics.Origin,
    scene: std.ArrayListUnmanaged(Scene) = .empty,
    character: ?*physics.Character = null,
    cam: rl.Camera,
    orbit: camera_mod.Orbit,
    center: rl.Vector3,
    stats: render_stats.State = .{},
    accumulator: f32 = 0,
    frames: usize = 0,
    shot: ?Shot,
    exit: bool = false,
    aim: ?[3]f32 = null,
};

var frame_state: ?*Frame = null;

pub fn main() void {
    run() catch @panic("physics-shapes: run failed");
}

fn emscriptenMain(argc: c_int, argv: [*][*:0]u8) callconv(.c) c_int {
    _ = argc;
    _ = argv;
    run() catch @panic("physics-shapes: run failed");
    return 0;
}
comptime {
    @export(&emscriptenMain, .{ .name = "__main_argc_argv" });
}

fn run() !void {
    const allocator = em_alloc.allocator;

    // Single-threaded Jolt init (engine seam, num_threads = 0).
    try physics.init(allocator);

    const world = try physics.World.create(allocator, 2048);
    world.setGravity(.{ 0, -9.81, 0 });

    rl.SetConfigFlags(rl.FLAG_MSAA_4X_HINT);
    rl.InitWindow(960, 600, "fabula physics-shapes (Jolt Hello World port)");
    rl.SetTargetFPS(targetFps());

    // One heap frame for the program's lifetime; the store is
    // constructed in place so nothing ever copies live-owning state.
    const frame = try allocator.create(Frame);
    frame.* = .{
        .allocator = allocator,
        .store = physics.Store.init(allocator),
        .world = world,
        .origin = undefined,
        .scene = .empty,
        .cam = undefined,
        .orbit = undefined,
        .center = undefined,
        .shot = null,
    };
    frame_state = frame;
    frame.origin = try frame.store.intern("physics-shapes");

    // HelloWorld: static floor (unlinked; the store sync targets moving
    // bodies).
    {
        const body = try world.addBody(.{
            .shape = .{ .box = floor_half },
            .pos = floor_pos,
            .motion = .static,
            .friction = 0.5,
            .restitution = 0,
        });
        try frame.scene.append(allocator, .{ .body = body, .kind = .floor });
    }
    // PyramidScene: boxes.
    var i: usize = 0;
    while (i < pyramid_height) : (i += 1) {
        const lo = i / 2;
        const hi = pyramid_height - (i + 1) / 2;
        var j: usize = lo;
        while (j < hi) : (j += 1) {
            var k: usize = lo;
            while (k < hi) : (k += 1) {
                const half = 0.5 * box_size;
                const pos = [3]f32{
                    -@as(f32, @floatFromInt(pyramid_height)) + box_size * @as(f32, @floatFromInt(j)) + (if (i & 1 == 1) half else 0.0),
                    half + (box_size + box_sep) * @as(f32, @floatFromInt(i)),
                    -@as(f32, @floatFromInt(pyramid_height)) + box_size * @as(f32, @floatFromInt(k)) + (if (i & 1 == 1) half else 0.0),
                };
                const link = try world.spawnLinked(&frame.store, frame.origin, .{
                    .shape = .{ .box = .{ half, half, half } },
                    .pos = pos,
                    .friction = 0.6,
                    .restitution = 0.05,
                    .mass = crate_mass,
                });
                try frame.scene.append(allocator, .{ .body = link.body, .kind = .box });
            }
        }
    }
    // HelloWorld: a dynamic sphere with downward velocity.
    {
        const link = try world.spawnLinked(&frame.store, frame.origin, .{
            .shape = .{ .sphere = 0.5 },
            .pos = drop_pos,
            .restitution = 0.5,
            .mass = 8,
        });
        world.setLinearVelocity(link.body, drop_vel);
        try frame.scene.append(allocator, .{ .body = link.body, .kind = .sphere });
    }
    // Shape gallery: capsule and cylinder drops.
    {
        const link = try world.spawnLinked(&frame.store, frame.origin, .{
            .shape = .{ .capsule = .{ .half_height = 0.4, .radius = 0.3 } },
            .pos = .{ 3, 3, 2 },
            .restitution = 0.3,
            .mass = 8,
            .angular_damping = 1.0,
        });
        try frame.scene.append(allocator, .{ .body = link.body, .kind = .capsule });
    }
    {
        const link = try world.spawnLinked(&frame.store, frame.origin, .{
            .shape = .{ .cylinder = .{ .half_height = 0.5, .radius = 0.35 } },
            .pos = .{ -3, 4, 2 },
            .restitution = 0.3,
            .mass = 8,
            .angular_damping = 1.0,
        });
        try frame.scene.append(allocator, .{ .body = link.body, .kind = .cylinder });
    }

    // Static arena geometry (see comment above char_start).
    const arena = [_]struct {
        he: [3]f32,
        pos: [3]f32,
        rot: [4]f32 = .{ 0, 0, 0, 1 },
        col: rl.Color = rl.GRAY,
    }{
        .{ .he = .{ 3, 1, 0.3 }, .pos = .{ 5.6, 1.0, 10 } }, // north wall (low, far)
        .{ .he = .{ 3, 0.25, 2.5 }, .pos = .{ 10.5, 0.80, -3.4 }, .rot = zRot(20), .col = rl.BROWN },
        .{ .he = .{ 2, 0.25, 2.5 }, .pos = .{ 15.2, 1.75, 0.3 }, .rot = zRot(60), .col = rl.BROWN },
    };
    for (arena) |a| {
        const body = try world.addBody(.{
            .shape = .{ .box = a.he },
            .pos = a.pos,
            .rot = a.rot,
            .motion = .static,
        });
        try frame.scene.append(allocator, .{
            .body = body,
            .kind = .wall,
            .he = a.he,
            .col = a.col,
            .tf = .{ .pos = a.pos, .rot = a.rot },
        });
    }

    // Player character on the engine CharacterVirtual seam.
    frame.character = try world.spawnCharacter(&frame.store, frame.origin, .{
        .half_height = char_half_height,
        .radius = char_radius,
        .pos = char_start,
        .max_slope_deg = 50,
        // Strong enough to shove the pyramid's loaded base boxes; mass
        // is light (demo CharacterDesc default would be 70 kg) so that
        // standing on the 4 kg crates does not make the stack breathe —
        // measured jitter: 4 cm at 70 kg, 2 mm at 20 kg.
        .max_strength = 300,
        .mass = 20,
    });

    // Broad phase optimization once after batch insertion (HelloWorld
    // note: never per frame).
    world.physics.optimizeBroadPhase();

    if (!is_web) {
        const body_count: c_int = @intCast(world.physics.getNumBodies());
        var pyr: c_int = pyramid_height;
        _ = &pyr;
        _ = printf("physics-shapes: %d bodies (pyramid %d high) + drops\n", body_count, pyr);
    }

    const center = v3(char_start);
    var orbit = camera_mod.Orbit{};
    orbit.frame(f3(center), 14.0);
    // Face the pyramid so compass keys (W west, S east, A/D north/south)
    // line up with the axis-aligned ramp/wall geometry.
    orbit.yaw = std.math.pi / 2.0;

    const cam = rl.Camera{
        .position = v3(orbit.position()),
        .target = center,
        .up = .{ .x = 0, .y = 1, .z = 0 },
        .fovy = 45.0,
        .projection = rl.CAMERA_PERSPECTIVE,
    };

    frame.cam = cam;
    frame.orbit = orbit;
    frame.center = center;
    frame.shot = nativeShotArgs();

    if (is_web) {
        // One frame per rAF callback; simulate_infinite_loop keeps the
        // stack alive (run() does not return on web).
        emscripten_set_main_loop(&frameStep, 0, 1);
        return;
    }
    while (!rl.WindowShouldClose()) {
        frameStep();
        if (frame.exit) break;
    }

    // Native teardown (web never reaches this).
    frame.world.destroy();
    frame.store.deinit();
    frame.scene.deinit(frame.allocator);
    allocator.destroy(frame);
    frame_state = null;
    rl.CloseWindow();
    physics.deinit();
}

// One frame: input, fixed-timestep physics catch-up, sync, render.
fn frameStep() callconv(.c) void {
    const f = frame_state.?;

    f.stats.beginFrame();

    const dt: f32 = @floatCast(rl.GetFrameTime());
    if (!rl.IsWindowHidden()) f.accumulator += dt;

    // Left-click: shoot from the camera toward where the cursor
    // points. The engine raycast (phys/raycast seam) finds the target:
    // the first body along the screen ray; when nothing is hit, the
    // mouse ray intersected with the floor plane (y = 0), and above the
    // horizon aims 30 m along the ray. Orbiting is on right-drag.
    if (rl.IsMouseButtonPressed(rl.MOUSE_BUTTON_LEFT)) {
        const ray = rl.GetScreenToWorldRay(rl.GetMousePosition(), f.cam);
        const from = [3]f32{ ray.position.x, ray.position.y, ray.position.z };
        const rdir = [3]f32{ ray.direction.x, ray.direction.y, ray.direction.z };
        const to = [3]f32{ from[0] + rdir[0] * 200, from[1] + rdir[1] * 200, from[2] + rdir[2] * 200 };
        var target: [3]f32 = undefined;
        if (f.world.raycast(from, to)) |hit| {
            target = hit.pos;
            f.aim = hit.pos;
            if (!is_web) _ = printf(
                "aim hit: body %u pos (%.1f, %.1f, %.1f) normal (%.2f, %.2f, %.2f) fraction %.3f\n",
                @as(u32, @intFromEnum(hit.body)),
                hit.pos[0],
                hit.pos[1],
                hit.pos[2],
                hit.normal[0],
                hit.normal[1],
                hit.normal[2],
                hit.fraction,
            );
        } else {
            if (rdir[1] < -0.001) {
                const t = -from[1] / rdir[1];
                target = .{ from[0] + rdir[0] * t, 0, from[2] + rdir[2] * t };
            } else {
                target = .{ from[0] + rdir[0] * 30, from[1] + rdir[1] * 30, from[2] + rdir[2] * 30 };
            }
            f.aim = target;
        }
        var dir = [3]f32{ target[0] - from[0], target[1] - from[1], target[2] - from[2] };
        const len = @sqrt(dir[0] * dir[0] + dir[1] * dir[1] + dir[2] * dir[2]);
        if (len > 0.001) {
            dir[0] /= len;
            dir[1] /= len;
            dir[2] /= len;
            const link = f.world.spawnLinked(&f.store, f.origin, .{
                .shape = .{ .sphere = ball_radius },
                .pos = from,
                .restitution = 0.6,
                .mass = 4,
            }) catch @panic("ball spawn failed");
            f.world.setLinearVelocity(link.body, .{ dir[0] * ball_speed, dir[1] * ball_speed, dir[2] * ball_speed });
            f.scene.append(f.allocator, .{ .body = link.body, .kind = .ball }) catch @panic("scene append failed");
        }
    }

    // Player input: WASD/arrows walk relative to the camera yaw, Space
    // jumps. Velocity is set per frame; Character.update integrates
    // gravity and cancels it into the ground contact.
    if (f.character) |ch| {
        const yaw = f.orbit.yaw;
        const fwd = [3]f32{ -@sin(yaw), 0, -@cos(yaw) };
        const right = [3]f32{ @cos(yaw), 0, -@sin(yaw) };
        var mv = [3]f32{ 0, 0, 0 };
        if (rl.IsKeyDown(rl.KEY_W) or rl.IsKeyDown(rl.KEY_UP)) {
            mv[0] += fwd[0];
            mv[2] += fwd[2];
        }
        if (rl.IsKeyDown(rl.KEY_S) or rl.IsKeyDown(rl.KEY_DOWN)) {
            mv[0] -= fwd[0];
            mv[2] -= fwd[2];
        }
        if (rl.IsKeyDown(rl.KEY_A) or rl.IsKeyDown(rl.KEY_LEFT)) {
            mv[0] -= right[0];
            mv[2] -= right[2];
        }
        if (rl.IsKeyDown(rl.KEY_D) or rl.IsKeyDown(rl.KEY_RIGHT)) {
            mv[0] += right[0];
            mv[2] += right[2];
        }
        const ml = @sqrt(mv[0] * mv[0] + mv[2] * mv[2]);
        if (ml > 0.001) {
            mv[0] = mv[0] / ml * walk_speed;
            mv[2] = mv[2] / ml * walk_speed;
        }
        var vy = ch.velocity()[1];
        const jump_now = rl.IsKeyPressed(rl.KEY_SPACE) and ch.isOnGround();
        if (jump_now) {
            vy = jump_speed;
        } else if (ch.isOnGround()) {
            vy = 0;
        }
        ch.setVelocity(.{ mv[0], vy, mv[2] });
    }

    // Fixed timestep accumulator (architecture.md): step 1/60, catch up
    // when deltas pile up. The character movement pass runs per fixed
    // step before the world step.
    var steps: usize = 0;
    while (f.accumulator >= 1.0 / 60.0) {
        if (f.character) |ch| ch.update(1.0 / 60.0);
        f.world.step(1.0 / 60.0) catch @panic("physics step failed");
        f.accumulator -= 1.0 / 60.0;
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
    // Camera follows the player.
    if (f.character) |ch| f.orbit.target = ch.pos();
    f.cam.position = v3(f.orbit.position());
    f.cam.target = v3(f.orbit.target);

    rl.BeginDrawing();
    defer rl.EndDrawing();

    rl.ClearBackground(rl.SKYBLUE);

    rl.BeginMode3D(f.cam);
    rl.DrawGrid(40, 1.0);

    // Aim marker: where the last left-click's raycast/fallback aimed.
    if (f.aim) |p| {
        rl.DrawSphereWires(v3(p), 0.35, 4, 8, rl.MAGENTA);
    }

    // Each scene item draws from its synced ECS transform; a local
    // matrix (column-major, raylib layout) orients the primitives. The
    // floor is a static body without a linked entity, drawn at its
    // constant transform.
    var tris: usize = 0;
    var static_t = physics.Transform{};
    for (f.scene.items) |item| {
        var t: *const physics.Transform = undefined;
        var found = false;
        if (item.kind == .floor) {
            static_t.pos = floor_pos;
            t = &static_t;
            found = true;
        } else if (item.kind == .wall) {
            static_t = item.tf.?;
            t = &static_t;
            found = true;
        } else for (f.world.links.items) |link| {
            if (link.body == item.body) {
                t = f.store.transform(link.entity).?;
                found = true;
                break;
            }
        }
        if (!found) continue;
        var m = physics.toMat(t.*);
        rlDrawBody(&m, item, &tris, &f.stats);
    }

    // Player capsule draws from its synced entity transform (the
    // character has no body link, so the scene loop above skips it).
    if (f.character) |ch| {
        if (f.store.transform(ch.entity)) |t| {
            const p = t.pos;
            rl.DrawCapsule(.{ .x = p[0], .y = p[1] - char_half_height, .z = p[2] }, .{ .x = p[0], .y = p[1] + char_half_height, .z = p[2] }, char_radius, 8, 6, rl.GREEN);
            rl.DrawCapsuleWires(.{ .x = p[0], .y = p[1] - char_half_height, .z = p[2] }, .{ .x = p[0], .y = p[1] + char_half_height, .z = p[2] }, char_radius, 8, 6, rl.DARKGREEN);
            f.stats.recordMesh(96);
        }
    }

    rl.EndMode3D();

    var label_buf: [160]u8 = undefined;
    const label = std.fmt.bufPrintZ(&label_buf, "fabula physics-shapes: {d} bodies | WASD walk, Space jump; pyramid west, ramps east (walk back), wall north", .{f.world.physics.getNumBodies()}) catch unreachable;
    rl.DrawText(label.ptr, 10, 10, 18, rl.DARKGREEN);
    var fps_buf: [16]u8 = undefined;
    const fps = std.fmt.bufPrintZ(&fps_buf, "FPS: {d}", .{rl.GetFPS()}) catch unreachable;
    rl.DrawText(fps.ptr, 10, 34, 18, rl.DARKGREEN);

    f.stats.endFrame(@intCast(rl.GetFPS()));
    if (!is_web and envFlag("FABULA_STATS") and f.frames % 60 == 0) {
        const s = f.stats.read();
        _ = printf("render/stats: fps=%d draw-calls=%d triangles=%d ms-frame=%.2f\n", s.fps, s.draw_calls, s.triangles, rl.GetFrameTime() * 1000.0);
        if (f.character) |ch| {
            const p = ch.pos();
            _ = printf("char: x=%.2f y=%.2f z=%.2f ground=%d\n", p[0], p[1], p[2], @intFromEnum(ch.groundState()));
        }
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

// One body draw: transform frame + primitive per kind. Nominal triangle
// counts, since primitive triangle counts are fixed and known. The
// frame matrix is column-major (raylib layout); primitives draw around
// the local origin — DrawCylinder is base-anchored, hence -half_height.
fn rlDrawBody(m: *[16]f32, item: Scene, tris: *usize, stats: *render_stats.State) void {
    rlPushMatrix();
    rlMultMatrixf(@ptrCast(m));
    switch (item.kind) {
        .floor => {
            const top = floor_pos;
            const w = floor_half[0] * 2;
            const h = floor_half[1] * 2;
            const l = floor_half[2] * 2;
            rl.DrawCube(v3(top), w, h, l, rl.DARKGREEN);
            tris.* += 12;
        },
        .box => {
            const s = item.he;
            rl.DrawCube(.{ .x = 0, .y = 0, .z = 0 }, s[0] * 2, s[1] * 2, s[2] * 2, rl.ORANGE);
            rl.DrawCubeWires(.{ .x = 0, .y = 0, .z = 0 }, s[0] * 2, s[1] * 2, s[2] * 2, rl.MAROON);
            tris.* += 24;
        },
        .sphere, .ball => {
            const col: rl.Color = if (item.kind == .sphere) rl.BLUE else rl.MAGENTA;
            const wire: rl.Color = if (item.kind == .sphere) rl.DARKBLUE else rl.PURPLE;
            rl.DrawSphereEx(.{ .x = 0, .y = 0, .z = 0 }, item.radius, 12, 12, col);
            rl.DrawSphereWires(.{ .x = 0, .y = 0, .z = 0 }, item.radius, 8, 12, wire);
            tris.* += 288;
        },
        .capsule => {
            rl.DrawCapsule(.{ .x = 0, .y = -item.half_height, .z = 0 }, .{ .x = 0, .y = item.half_height, .z = 0 }, item.radius, 8, 6, rl.VIOLET);
            rl.DrawCapsuleWires(.{ .x = 0, .y = -item.half_height, .z = 0 }, .{ .x = 0, .y = item.half_height, .z = 0 }, item.radius, 8, 6, rl.DARKPURPLE);
            tris.* += 96;
        },
        .wall => {
            // Static props (wall, ramps) draw from item.tf's rotation.
            rl.DrawCube(.{ .x = 0, .y = 0, .z = 0 }, item.he[0] * 2, item.he[1] * 2, item.he[2] * 2, item.col);
            rl.DrawCubeWires(.{ .x = 0, .y = 0, .z = 0 }, item.he[0] * 2, item.he[1] * 2, item.he[2] * 2, rl.DARKGRAY);
            tris.* += 12;
        },
        .cylinder => {
            // DrawCylinder anchors at the BASE and grows upward; the
            // physics cylinder is centered on the body origin, so draw
            // from local y = -half_height (span -hh..+hh).
            const h = item.half_height * 2;
            rl.DrawCylinder(.{ .x = 0, .y = -item.half_height, .z = 0 }, item.radius, item.radius, h, 12, rl.GOLD);
            rl.DrawCylinderWires(.{ .x = 0, .y = -item.half_height, .z = 0 }, item.radius, item.radius, h, 12, rl.DARKBROWN);
            tris.* += 72;
        },
    }
    rlPopMatrix();
    stats.recordMesh(@intCast(tris.*));
}
