const std = @import("std");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");
const physics = @import("physics.zig");
const ent_api = @import("ent_api.zig");
const assets = @import("render_assets.zig");
const assets_api = @import("render_assets_api.zig");
const zphy = @import("zjolt");

// The fbl.phys/ cfuns (docs/protocol.md phys/): builder-style props
// tables over the Jolt seam. Body/character ids are ECS entity ids —
// spawnLinked/spawnCharacter attach a body (or character) to an entity,
// so ent teardown, origin bulk cleanup and body-remove! all free the
// simulation side through the entity destroy hook.
//
// Stepping: the engine calls stepFrame from runFrame once per frame —
// fixed 1/60 with a 5-step catch-up cap (excess delta dropped);
// characters run their movement pass per step before the world step,
// and body transforms sync into the entity store each frame. Scripts
// never step physics.

var registered: ?*State = null;

pub fn register(env: [*c]j.JanetTable, s: *State) fbl.Error!void {
    registered = s;
    s.ent.on_destroy = .{ .ctx = @ptrCast(s), .call = &onEntityDestroyed };
    const mod = try fbl.module(env, "phys");
    j.janet_def(mod, "body-add!", j.janet_wrap_cfunction(&cfunBodyAdd), "(fbl.phys/body-add! props)\n\nSpawn a rigid body and return its entity id. Requires :origin and :shape. Primitive shapes use :kind and :size. Static triangle meshes use {:kind :mesh :mesh source}, with a mesh handle or geometry reference as source. Other props are :pos, :rot, :motion (:dynamic default | :static | :kinematic), :mass, :friction, :restitution and :angular-damping. Destroying the entity removes its body.");
    j.janet_def(mod, "body-remove!", j.janet_wrap_cfunction(&cfunBodyRemove), "(fbl.phys/body-remove! id)\n\nRemove a body (and its entity). The id came from fbl.phys/body-add!.");
    j.janet_def(mod, "body-pos", j.janet_wrap_cfunction(&cfunBodyPos), "(fbl.phys/body-pos id) -> [x y z]");
    j.janet_def(mod, "body-rot", j.janet_wrap_cfunction(&cfunBodyRot), "(fbl.phys/body-rot id) -> [x y z w]");
    j.janet_def(mod, "set-pos!", j.janet_wrap_cfunction(&cfunSetPos), "(fbl.phys/set-pos! id [x y z])\n\nTeleport a body (activates it).");
    j.janet_def(mod, "set-velocity!", j.janet_wrap_cfunction(&cfunSetVelocity), "(fbl.phys/set-velocity! id [x y z])");
    j.janet_def(mod, "apply-impulse!", j.janet_wrap_cfunction(&cfunApplyImpulse), "(fbl.phys/apply-impulse! id [x y z])\n\nAdd an impulse (N*s) to a body; activates it first.");
    j.janet_def(mod, "set-gravity!", j.janet_wrap_cfunction(&cfunSetGravity), "(fbl.phys/set-gravity! [x y z])\n\nWorld gravity defaults to [0 -9.81 0].");
    j.janet_def(mod, "raycast", j.janet_wrap_cfunction(&cfunRaycast), "(fbl.phys/raycast from to)\n\nFirst hit along from -> to -> {:body :pos :normal :dist} or nil. Runs against the current world state, safe between steps.");
    j.janet_def(mod, "character-new!", j.janet_wrap_cfunction(&cfunCharacterNew), "(fbl.phys/character-new! props)\n\nSpawn a character controller (CharacterVirtual) -> entity id. Props: :origin (required), :pos [x y z] (capsule center), :half-height, :radius, :max-slope-deg, :mass, :max-strength. The engine steps characters; scripts only set velocities.");
    j.janet_def(mod, "character-set-velocity!", j.janet_wrap_cfunction(&cfunCharacterSetVelocity), "(fbl.phys/character-set-velocity! id [x y z])");
    j.janet_def(mod, "character-velocity", j.janet_wrap_cfunction(&cfunCharacterVelocity), "(fbl.phys/character-velocity id) -> [x y z]");
    j.janet_def(mod, "character-on-ground?", j.janet_wrap_cfunction(&cfunCharacterOnGround), "(fbl.phys/character-on-ground? id) -> bool");
    j.janet_def(mod, "character-remove!", j.janet_wrap_cfunction(&cfunCharacterRemove), "(fbl.phys/character-remove! id)\n\nRemove a character (and its entity).");
    try fbl.merge(env, "phys");
}

pub fn clearRegistered(s: *State) void {
    if (registered == s) registered = null;
    // Detach only our own hook (the engine may have moved on).
    if (s.ent.on_destroy) |hook| {
        if (hook.ctx == @as(*anyopaque, @ptrCast(s))) s.ent.on_destroy = null;
    }
}

pub const State = struct {
    allocator: std.mem.Allocator,
    ent: *ent_api.State,
    world: *physics.World,
    fixed_dt: f64 = 1.0 / 60.0,
    max_catchup: usize = 5,
    accumulator: f64 = 0,

    pub const InitError = error{ OutOfMemory, PhysicsInitFailed };

    pub fn init(allocator: std.mem.Allocator, ent: *ent_api.State) InitError!State {
        physics.init(allocator) catch return error.PhysicsInitFailed;
        errdefer physics.deinit();
        const world = physics.World.create(allocator, 4096) catch |e| {
            return switch (e) {
                error.OutOfMemory => error.OutOfMemory,
            };
        };
        world.setGravity(.{ 0, -9.81, 0 });
        return .{ .allocator = allocator, .ent = ent, .world = world };
    }

    pub fn deinit(self: *State) void {
        self.world.destroy();
        physics.deinit();
    }

    // The engine's per-frame physics step: fixed timestep, catch-up
    // capped, transform sync every frame so scripts read fresh poses.
    pub fn stepFrame(self: *State, dt_raw: f64) void {
        self.accumulator += dt_raw;
        var steps: usize = 0;
        var dropped_time = false;
        const dt: f32 = @floatCast(self.fixed_dt);
        while (self.accumulator >= self.fixed_dt) : (steps += 1) {
            if (steps >= self.max_catchup) {
                self.accumulator = 0; // excess delta is dropped, never one large step
                dropped_time = true;
                break;
            }
            for (self.world.characters.items) |character| character.update(dt);
            self.world.step(dt) catch |err| {
                var buf: [128]u8 = undefined;
                const msg = std.mem.printSentinel(&buf, "fabula: physics step: {s}\n", .{@errorName(err)}, 0) catch
                    "fabula: physics step failed\n";
                fbl.logLine(msg);
                self.accumulator = 0;
                dropped_time = true;
                break;
            };
            self.accumulator -= self.fixed_dt;
        }
        const alpha: f32 = @floatCast(self.accumulator / self.fixed_dt);
        self.world.syncInterpolated(&self.ent.store, alpha, dropped_time);
        if (dropped_time) {
            for (self.world.characters.items) |character| character.previous_pos = character.pos();
        }
        self.world.syncCharacters(&self.ent.store, alpha);
    }
};

fn state() *State {
    return registered orelse j.janet_panic("physics state not initialized");
}

var msg_buf: [256]u8 = undefined;

fn numberAt(v: j.Janet, i: i32, comptime fname: []const u8, what: []const u8) f32 {
    const item = j.janet_get(v, j.janet_wrap_integer(i));
    return fbl.finiteFloat(item) orelse
        fbl.panicFmt(&msg_buf, "fbl.phys/{s}: {s} entries must be finite numbers", .{ fname, what });
}

fn readVecN(v: j.Janet, comptime n: usize, comptime fname: []const u8, comptime what: []const u8) [n]f32 {
    if (j.janet_checktype(v, j.JANET_TUPLE) == 0 and j.janet_checktype(v, j.JANET_ARRAY) == 0)
        fbl.panicFmt(&msg_buf, "fbl.phys/{s}: {s} must be a number tuple", .{ fname, what });
    const len = j.janet_length(v);
    if (len != @as(i32, n))
        fbl.panicFmt(&msg_buf, "fbl.phys/{s}: {s} must have {d} numbers", .{ fname, what, n });
    var out: [n]f32 = undefined;
    inline for (0..n) |i| out[i] = numberAt(v, @intCast(i), fname, what);
    return out;
}

// Optional props vector (:pos / :rot may be omitted).
fn readVecOpt(props: j.Janet, comptime name: [:0]const u8, comptime n: usize, comptime fname: []const u8, default: [n]f32) [n]f32 {
    if (!hasKey(props, name)) return default;
    return readVecN(j.janet_get(props, j.janet_ckeywordv(name)), n, fname, ":" ++ name);
}

fn tuple3(v: [3]f32) j.Janet {
    const tuple = j.janet_tuple_begin(3);
    inline for (0..3) |i| tuple[@intCast(i)] = j.janet_wrap_number(v[i]);
    return j.janet_wrap_tuple(j.janet_tuple_end(tuple));
}

fn tuple4(v: [4]f32) j.Janet {
    const tuple = j.janet_tuple_begin(4);
    inline for (0..4) |i| tuple[@intCast(i)] = j.janet_wrap_number(v[i]);
    return j.janet_wrap_tuple(j.janet_tuple_end(tuple));
}

// Number id -> ECS entity (bodies and characters share the id space).
fn idOf(v: j.Janet, comptime fname: []const u8) physics.Entity {
    if (j.janet_checktype(v, j.JANET_NUMBER) == 0)
        j.janet_panicf("fbl.phys/%s expects an entity id", fname.ptr);
    const n = j.janet_unwrap_number(v);
    if (!(n >= 1 and @floor(n) == n and n <= std.math.maxInt(u32)))
        j.janet_panicf("fbl.phys/%s: unknown id", fname.ptr);
    return @fromBackingInt(@intCast(@as(u32, @intFromFloat(n))));
}

fn hasKey(v: j.Janet, name: [*:0]const u8) bool {
    const got = j.janet_get(v, j.janet_ckeywordv(name));
    return j.janet_checktype(got, j.JANET_NIL) == 0;
}

fn numOpt(v: j.Janet, name: [*:0]const u8, default: f32) f32 {
    if (!hasKey(v, name)) return default;
    const n = j.janet_get(v, j.janet_ckeywordv(name));
    return fbl.finiteFloat(n) orelse
        fbl.panicFmt(&msg_buf, "fbl.phys: :{s} must be a finite number", .{name});
}

fn shapeOf(v: j.Janet, comptime fname: []const u8) physics.Shape {
    const is_dict = j.janet_checktype(v, j.JANET_TABLE) != 0 or
        j.janet_checktype(v, j.JANET_STRUCT) != 0;
    if (!is_dict)
        fbl.panicFmt(&msg_buf, "fbl.phys/{s}: :shape must be a map {{:kind ... :size [...]}}", .{fname});
    const name = fbl.valueName(j.janet_get(v, j.janet_ckeywordv("kind"))) orelse
        j.janet_panic("fbl.phys: :shape :kind must be a keyword");
    const size = j.janet_get(v, j.janet_ckeywordv("size"));
    if (std.mem.eql(u8, name, "box")) {
        return .{ .box = readVecN(size, 3, fname, ":size") };
    }
    if (std.mem.eql(u8, name, "sphere")) {
        return .{ .sphere = readVecN(size, 1, fname, ":size")[0] };
    }
    if (std.mem.eql(u8, name, "capsule")) {
        const hr = readVecN(size, 2, fname, ":size");
        return .{ .capsule = .{ .half_height = hr[0], .radius = hr[1] } };
    }
    if (std.mem.eql(u8, name, "cylinder")) {
        const hr = readVecN(size, 2, fname, ":size");
        return .{ .cylinder = .{ .half_height = hr[0], .radius = hr[1] } };
    }
    fbl.panicFmt(&msg_buf, "fbl.phys/{s}: unknown :shape :kind :{s}", .{ fname, name });
}

fn originOfRequired(props: j.Janet, comptime fname: []const u8) []const u8 {
    if (!hasKey(props, "origin"))
        fbl.panicFmt(&msg_buf, "fbl.phys/{s}: :origin is required", .{fname});
    const o = j.janet_get(props, j.janet_ckeywordv("origin"));
    return fbl.valueName(o) orelse
        j.janet_panic("fbl.phys: :origin must be a keyword, symbol or string");
}

fn motionOf(v: j.Janet) physics.Motion {
    const name = fbl.valueName(v) orelse
        j.janet_panic("fbl.phys: :motion must be a keyword");
    if (std.mem.eql(u8, name, "dynamic")) return .dynamic;
    if (std.mem.eql(u8, name, "static")) return .static;
    if (std.mem.eql(u8, name, "kinematic")) return .kinematic;
    fbl.panicFmt(&msg_buf, "fbl.phys: unknown :motion :{s}", .{name});
}

// Entity destroy hook: entity teardown frees the linked body and/or
// character. fbl.ent/remove-by-origin! and destroy! both reach this.
fn onEntityDestroyed(ctx: *anyopaque, e: physics.Entity) void {
    const st: *State = @ptrCast(@alignCast(ctx));
    if (st.world.bodyOfEntity(e)) |body| st.world.removeBody(body);
    if (st.world.characterOfEntity(e)) |character| st.world.removeCharacter(character);
}

fn spawnMesh(st: *State, origin: physics.Origin, desc: physics.BodyDesc, ref: j.Janet) !physics.Link {
    const mesh = assets_api.meshRef(ref) orelse return error.InvalidMesh;
    var geometry: assets.Geometry = .{};
    defer geometry.deinit(st.allocator);
    try st.ent.assets.appendGeometry(mesh.handle, mesh.node, st.allocator, &geometry);
    var body = desc;
    body.shape = .{ .mesh = .{ .verts = geometry.verts.items, .tris = geometry.tris.items } };
    return st.world.spawnLinked(&st.ent.store, origin, body);
}

fn cfunBodyAdd(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = state();
    const props = argv[0];
    if (j.janet_checktype(props, j.JANET_TABLE) == 0 and j.janet_checktype(props, j.JANET_STRUCT) == 0)
        j.janet_panic("fbl.phys/body-add!: props must be a table or struct");

    const shape = j.janet_get(props, j.janet_ckeywordv("shape"));
    const kind = if (fbl.isMap(shape)) fbl.valueName(j.janet_get(shape, j.janet_ckeywordv("kind"))) else null;
    const is_mesh = std.mem.eql(u8, kind orelse "", "mesh");
    const desc = physics.BodyDesc{
        .shape = if (is_mesh) .{ .mesh = .{ .verts = &.{}, .tris = &.{} } } else shapeOf(shape, "body-add!"),
        .pos = readVecOpt(props, "pos", 3, "body-add!", @splat(0)),
        .rot = readVecOpt(props, "rot", 4, "body-add!", .{ 0, 0, 0, 1 }),
        .mass = numOpt(props, "mass", 0),
        .friction = numOpt(props, "friction", 0.5),
        .restitution = numOpt(props, "restitution", 0.2),
        .angular_damping = numOpt(props, "angular-damping", 0.05),
        .motion = if (hasKey(props, "motion")) motionOf(j.janet_get(props, j.janet_ckeywordv("motion"))) else .dynamic,
    };
    const origin = st.ent.store.intern(originOfRequired(props, "body-add!")) catch
        j.janet_panic("fbl.phys/body-add!: out of memory");
    if (is_mesh and desc.motion != .static) j.janet_panic("fbl.phys/body-add!: mesh shapes require :motion :static");
    const link = (if (is_mesh)
        spawnMesh(st, origin, desc, j.janet_get(shape, j.janet_ckeywordv("mesh")))
    else
        st.world.spawnLinked(&st.ent.store, origin, desc)) catch
        j.janet_panic("fbl.phys/body-add!: body creation failed");
    return j.janet_wrap_integer(@intCast(link.entity.id()));
}

fn bodyFor(e: physics.Entity, comptime fname: []const u8) zphy.BodyId {
    return state().world.bodyOfEntity(e) orelse
        fbl.panicFmt(&msg_buf, "fbl.phys/{s}: id has no body (unknown or already removed)", .{fname});
}

fn cfunBodyRemove(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = state();
    const e = idOf(argv[0], "body-remove!");
    if (!st.ent.store.alive(e) or st.world.bodyOfEntity(e) == null)
        j.janet_panic("fbl.phys/body-remove!: unknown body id");
    st.ent.destroyEntity(e);
    return j.janet_wrap_nil();
}

fn cfunBodyPos(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const e = idOf(argv[0], "body-pos");
    return tuple3(state().world.posOf(bodyFor(e, "body-pos")));
}

fn cfunBodyRot(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const e = idOf(argv[0], "body-rot");
    return tuple4(state().world.rotOf(bodyFor(e, "body-rot")));
}

fn cfunSetPos(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const e = idOf(argv[0], "set-pos!");
    state().world.setBodyPos(bodyFor(e, "set-pos!"), readVecN(argv[1], 3, "set-pos!", "pos"));
    return j.janet_wrap_nil();
}

fn cfunSetVelocity(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const e = idOf(argv[0], "set-velocity!");
    state().world.setLinearVelocity(bodyFor(e, "set-velocity!"), readVecN(argv[1], 3, "set-velocity!", "velocity"));
    return j.janet_wrap_nil();
}

fn cfunApplyImpulse(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const e = idOf(argv[0], "apply-impulse!");
    state().world.applyImpulse(bodyFor(e, "apply-impulse!"), readVecN(argv[1], 3, "apply-impulse!", "impulse"));
    return j.janet_wrap_nil();
}

fn cfunSetGravity(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    state().world.setGravity(readVecN(argv[0], 3, "set-gravity!", "gravity"));
    return j.janet_wrap_nil();
}

fn cfunRaycast(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const st = state();
    const from = readVecN(argv[0], 3, "raycast", "from");
    const to = readVecN(argv[1], 3, "raycast", "to");
    const hit = st.world.raycast(from, to) orelse return j.janet_wrap_nil();
    const table = j.janet_wrap_table(j.janet_table(4));
    j.janet_gcroot(table);
    defer _ = j.janet_gcunroot(table);
    if (st.world.entityOfBody(hit.body)) |e| {
        j.janet_put(table, j.janet_ckeywordv("body"), j.janet_wrap_integer(@intCast(e.id())));
    } else {
        j.janet_put(table, j.janet_ckeywordv("body"), j.janet_wrap_nil());
    }
    j.janet_put(table, j.janet_ckeywordv("pos"), tuple3(hit.pos));
    j.janet_put(table, j.janet_ckeywordv("normal"), tuple3(hit.normal));
    const dx = to[0] - from[0];
    const dy = to[1] - from[1];
    const dz = to[2] - from[2];
    const dist = hit.fraction * @sqrt(dx * dx + dy * dy + dz * dz);
    j.janet_put(table, j.janet_ckeywordv("dist"), j.janet_wrap_number(dist));
    return table;
}

fn cfunCharacterNew(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = state();
    const props = argv[0];
    if (j.janet_checktype(props, j.JANET_TABLE) == 0 and j.janet_checktype(props, j.JANET_STRUCT) == 0)
        j.janet_panic("fbl.phys/character-new!: props must be a table or struct");
    if (!hasKey(props, "half-height")) j.janet_panic("fbl.phys/character-new!: :half-height is required");
    if (!hasKey(props, "radius")) j.janet_panic("fbl.phys/character-new!: :radius is required");
    const desc = physics.CharacterDesc{
        .half_height = numOpt(props, "half-height", 0),
        .radius = numOpt(props, "radius", 0),
        .pos = readVecOpt(props, "pos", 3, "character-new!", @splat(0)),
        .max_slope_deg = numOpt(props, "max-slope-deg", 50),
        .mass = numOpt(props, "mass", 70),
        .max_strength = numOpt(props, "max-strength", 100),
    };
    const origin = st.ent.store.intern(originOfRequired(props, "character-new!")) catch
        j.janet_panic("fbl.phys/character-new!: out of memory");
    const character = st.world.spawnCharacter(&st.ent.store, origin, desc) catch
        j.janet_panic("fbl.phys/character-new!: character creation failed");
    return j.janet_wrap_integer(@intCast(character.entity.id()));
}

fn characterFor(e: physics.Entity, comptime fname: []const u8) *physics.Character {
    return state().world.characterOfEntity(e) orelse
        fbl.panicFmt(&msg_buf, "fbl.phys/{s}: id is not a character (unknown or already removed)", .{fname});
}

fn cfunCharacterSetVelocity(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const e = idOf(argv[0], "character-set-velocity!");
    characterFor(e, "character-set-velocity!").setVelocity(readVecN(argv[1], 3, "character-set-velocity!", "velocity"));
    return j.janet_wrap_nil();
}

fn cfunCharacterVelocity(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const e = idOf(argv[0], "character-velocity");
    return tuple3(characterFor(e, "character-velocity").velocity());
}

fn cfunCharacterOnGround(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const e = idOf(argv[0], "character-on-ground?");
    return j.janet_wrap_boolean(@as(c_int, if (characterFor(e, "character-on-ground?").isOnGround()) 1 else 0));
}

fn cfunCharacterRemove(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = state();
    const e = idOf(argv[0], "character-remove!");
    if (!st.ent.store.alive(e) or st.world.characterOfEntity(e) == null)
        j.janet_panic("fbl.phys/character-remove!: unknown character id");
    st.ent.destroyEntity(e);
    return j.janet_wrap_nil();
}

// --- tests ---

const testing = std.testing;
const c = j;
const test_engine = @import("engine.zig");

test "phys cfuns: bodies spawn, step, sync and teardown" {
    const engine = try test_engine.Engine.boot(.{});
    defer engine.shutdown();
    const world = engine.phys.?.world;

    const floor = try engine.eval(
        "(fbl.phys/body-add! {:origin :level :shape {:kind :box :size [15 0.5 15]} :pos [0 -0.5 0] :motion :static :restitution 0})",
    );
    const box = try engine.eval(
        "(fbl.phys/body-add! {:origin :props :shape {:kind :box :size [0.5 0.5 0.5]} :pos [2 3 0] :restitution 0 :mass 4})",
    );
    try testing.expectEqual(@as(f64, 1), c.janet_unwrap_number(floor));
    try testing.expectEqual(@as(f64, 2), c.janet_unwrap_number(box));
    _ = try engine.eval("(put (fbl.ent/data 2) :health 3)");
    try testing.expect(try engine.evalBoolean("(= ((fbl.ent/data 2) :health) 3)"));

    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.phys/set-velocity! 42 [0 0 0])"));
    // Shape props are maps; the old tuple variants throw.
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.phys/body-add! {:origin :level :shape [:box 1 1 1]})"));
    _ = try engine.eval("(fbl.phys/set-velocity! 2 [0 -5 0])");
    var i: usize = 0;
    while (i < 60) : (i += 1) try engine.runFrame(1.0 / 60.0);

    const pos = try engine.eval("(fbl.phys/body-pos 2)");
    const t = c.janet_unwrap_tuple(pos);
    try testing.expectApproxEqAbs(@as(f64, 2), c.janet_unwrap_number(t[0]), 0.2);
    try testing.expect(c.janet_unwrap_number(t[1]) < 0.6);
    // The entity store carries the synced pose too.
    const ent_pos = try engine.eval("(fbl.ent/get-pos 2)");
    const et = c.janet_unwrap_tuple(ent_pos);
    try testing.expectApproxEqAbs(@as(f64, 2), c.janet_unwrap_number(et[0]), 0.2);

    // Raycast down through the resting box.
    const hit = try engine.eval("(fbl.phys/raycast [2 10 0] [2 -10 0])");
    const body = c.janet_get(hit, c.janet_ckeywordv("body"));
    try testing.expectEqual(@as(f64, 2), c.janet_unwrap_number(body));
    const miss = try engine.eval("(fbl.phys/raycast [2 5 0] [2 20 0])");
    try testing.expect(c.janet_checktype(miss, c.JANET_NIL) != 0);

    // Gravity override reaches Jolt.
    _ = try engine.eval("(fbl.phys/set-gravity! [0 -3 0])");

    // Impulse shoves the mass-4 crate: 4 N*s -> 1 m/s along +x.
    _ = try engine.eval("(fbl.phys/apply-impulse! 2 [4 0 0])");
    {
        const e2: @import("physics.zig").Entity = @fromBackingInt(@intCast(2));
        const v = world.linearVelocityOf(world.bodyOfEntity(e2).?);
        try testing.expectApproxEqAbs(@as(f32, 1), v[0], 0.2);
    }
    _ = try engine.eval("(fbl.phys/body-remove! 2)");
    try testing.expectEqual(@as(usize, 1), world.linkCount());
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.ent/get-pos 2)"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.ent/data 2)"));

    // fbl.ent teardown also removes the body (the destroy hook).
    _ = try engine.eval("(fbl.phys/body-add! {:origin :props :shape {:kind :sphere :size [0.3]}})");
    _ = try engine.eval("(fbl.ent/destroy! 3)");
    try testing.expectEqual(@as(usize, 1), world.linkCount());
}

test "phys stepping: fixed timestep is display-rate independent" {
    const engine = try test_engine.Engine.boot(.{});
    defer engine.shutdown();
    const ph = engine.phys.?;

    // 120 fps display: dt 1/120 accumulates; exactly every OTHER frame
    // steps the 1/60 simulation.
    try engine.runFrame(1.0 / 120.0);
    try testing.expect(ph.accumulator > 0 and ph.accumulator < ph.fixed_dt);
    try engine.runFrame(1.0 / 120.0);
    try testing.expect(ph.accumulator < 0.0001);

    // A slow frame (dt 1/20) steps 3 times (catch-up capped at 5).
    try engine.runFrame(1.0 / 20.0);
    try testing.expect(ph.accumulator < 0.0001);
}

test "character views and follow camera interpolate across uneven frames" {
    const engine = try test_engine.Engine.boot(.{});
    defer engine.shutdown();
    _ = try engine.eval(
        \\(fbl.phys/set-gravity! [0 0 0])
        \\(def player (fbl.phys/character-new! {:origin :player :half-height 0.5 :radius 0.3}))
        \\(fbl.ent/new! :view {:position-source player :pos [0 -0.8 0]})
        \\(fbl.phys/character-set-velocity! player [3 0 0])
        \\(fbl.camera/set-mode! :follow {:target player :offset [0 5 5] :lerp 1000})
    );
    try engine.runFrame(1.0 / 60.0);
    engine.cam.tick(1.0 / 60.0);
    const store = &engine.ent.store;
    const player = store.transform(@fromBackingInt(@intCast(1))).?;
    const view = store.transform(@fromBackingInt(@intCast(2))).?;

    try engine.runFrame(0.0166);
    engine.cam.tick(0.0166);
    try testing.expectApproxEqAbs(@as(f32, 0.05), player.pos[0], 0.0001);
    try testing.expectApproxEqAbs(@as(f32, 3 * 0.0166), store.renderTransform(view.*).pos[0], 0.0001);
    try testing.expectApproxEqAbs(store.renderTransform(view.*).pos[0], engine.cam.target[0], 0.0001);
    try testing.expectApproxEqAbs(@as(f32, -0.8), store.renderTransform(view.*).pos[1], 0.0001);

    try engine.runFrame(0.0168);
    engine.cam.tick(0.0168);
    try testing.expectApproxEqAbs(@as(f32, 0.15), player.pos[0], 0.0001);
    try testing.expectApproxEqAbs(@as(f32, 3 * 0.0334), store.renderTransform(view.*).pos[0], 0.0001);
    try testing.expectApproxEqAbs(store.renderTransform(view.*).pos[0], engine.cam.target[0], 0.0001);

    try engine.runFrame(0.25);
    try testing.expectEqual(player.pos[0], store.renderTransform(view.*).pos[0]);
    try engine.runFrame(0.005);
    try testing.expectEqual(player.pos[0], store.renderTransform(view.*).pos[0]);

    _ = try engine.eval("(fbl.ent/remove-by-origin! :player)");
    const remaining_view = store.transform(@fromBackingInt(@intCast(2))).?;
    try testing.expectEqual(remaining_view.pos, store.renderTransform(remaining_view.*).pos);
}

test "rigid body attachments interpolate and snap on teleport" {
    const engine = try test_engine.Engine.boot(.{});
    defer engine.shutdown();
    _ = try engine.eval(
        \\(fbl.phys/set-gravity! [0 0 0])
        \\(def body (fbl.phys/body-add! {:origin :body :shape {:kind :sphere :size [0.5]}}))
        \\(fbl.ent/new! :view {:position-source body :pos [0 1 0]})
        \\(fbl.phys/set-velocity! body [3 0 0])
    );
    const store = &engine.ent.store;
    const body = store.transform(@fromBackingInt(@intCast(1))).?;
    const view = store.transform(@fromBackingInt(@intCast(2))).?;

    try engine.runFrame(1.0 / 60.0);
    try engine.runFrame(0.0166);
    const first = store.renderTransform(view.*).pos;
    try testing.expect(first[0] < body.pos[0]);
    try testing.expectApproxEqAbs(body.pos[0] * (0.0166 * 60), first[0], 0.0001);
    try testing.expectEqual(@as(f32, 1), first[1]);
    try engine.runFrame(0.0168);
    try testing.expectApproxEqAbs(@as(f32, 0.10), store.renderTransform(view.*).pos[0], 0.001);
    try engine.runFrame(0.25);
    try testing.expectEqual(body.pos[0], store.renderTransform(view.*).pos[0]);
    _ = try engine.eval("(fbl.phys/set-pos! body [20 0 0])");
    try engine.runFrame(0.005);
    try testing.expectEqual(@as(f32, 20), store.renderTransform(view.*).pos[0]);
}

test "phys cfuns: character controller through the engine loop" {
    const engine = try test_engine.Engine.boot(.{});
    defer engine.shutdown();

    _ = try engine.eval(
        "(fbl.phys/body-add! {:origin :level :shape {:kind :box :size [15 0.5 15]} :pos [0 -0.5 0] :motion :static :restitution 0})",
    );
    const player = try engine.eval(
        "(fbl.phys/character-new! {:origin :player :pos [0 0.8 0] :half-height 0.5 :radius 0.3 :max-slope-deg 50 :mass 20})",
    );
    try testing.expectEqual(@as(f64, 2), c.janet_unwrap_number(player));
    _ = try engine.eval("(put (fbl.ent/data 2) :health 5)");
    try testing.expect(try engine.evalBoolean("(= ((fbl.ent/data 2) :health) 5)"));

    try testing.expectError(error.EvalFailed, engine.eval("(fbl.phys/character-velocity 99)"));
    _ = try engine.eval("(fbl.phys/character-set-velocity! 2 [3 0 0])");
    var i: usize = 0;
    while (i < 90) : (i += 1) try engine.runFrame(1.0 / 60.0);
    // Walked along +x and stayed grounded (engine steps the character).
    try testing.expect(try engine.evalBoolean("(fbl.phys/character-on-ground? 2)"));
    const ent_pos = try engine.eval("(fbl.ent/get-pos 2)");
    const et = c.janet_unwrap_tuple(ent_pos);
    try testing.expectApproxEqAbs(@as(f64, 0.8), c.janet_unwrap_number(et[1]), 0.15);

    // character remove frees the entity too.
    _ = try engine.eval("(fbl.phys/character-remove! 2)");
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.ent/get-pos 2)"));
}
