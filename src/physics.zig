const std = @import("std");
const zphy = @import("zjolt");
const ecs = @import("ecs.zig");

// Phase 2 engine module: Jolt wiring behind one seam. Single-threaded
// (num_threads = 0, jobs run on the calling thread) for determinism and
// to keep the wasm target free of pthreads; Jolt's no-thread path
// executes jobs via barrier Wait().
//
// Layer model: two object layers (non-moving / moving) mapped to two
// broad-phase layers. Non-moving collides with moving only; moving
// collides with everything. Mirrors Jolt's own Hello World layers.
//
// Entity<->body sync: bodies created through spawnLinked carry an ECS
// entity; sync() writes body transforms back into the store every step
// or frame. The renderer reads the store, never the physics system.

pub const object_layers = struct {
    pub const non_moving: zphy.ObjectLayer = 0;
    pub const moving: zphy.ObjectLayer = 1;
    pub const len: u32 = 2;
};

pub const broad_phase_layers = struct {
    pub const non_moving: zphy.BroadPhaseLayer = 0;
    pub const moving: zphy.BroadPhaseLayer = 1;
    const len = broad_phase_layers_len;
};

const broad_phase_layers_len = 2;

/// Must outlive the PhysicsSystem it was registered with.
pub const BroadphaseLayerInterface = extern struct {
    interface: zphy.BroadPhaseLayerInterface = .init(@This()),
    object_to_broad_phase: [broad_phase_layers_len]zphy.BroadPhaseLayer = .{
        broad_phase_layers.non_moving,
        broad_phase_layers.moving,
    },

    pub fn getNumBroadPhaseLayers(interface: *const zphy.BroadPhaseLayerInterface) callconv(.c) u32 {
        _ = interface;
        return broad_phase_layers_len;
    }

    pub fn getBroadPhaseLayer(
        interface: *const zphy.BroadPhaseLayerInterface,
        layer: zphy.ObjectLayer,
    ) callconv(.c) zphy.BroadPhaseLayer {
        const self: *const BroadphaseLayerInterface = @alignCast(@fieldParentPtr("interface", interface));
        return self.object_to_broad_phase[@intCast(layer)];
    }
};

pub const ObjectVsBroadphaseFilter = extern struct {
    filter: zphy.ObjectVsBroadPhaseLayerFilter = .init(@This()),

    pub fn shouldCollide(
        _: *const zphy.ObjectVsBroadPhaseLayerFilter,
        layer1: zphy.ObjectLayer,
        layer2: zphy.BroadPhaseLayer,
    ) callconv(.c) bool {
        return switch (layer1) {
            object_layers.non_moving => layer2 == broad_phase_layers.moving,
            object_layers.moving => true,
            else => false,
        };
    }
};

pub const ObjectLayerPairFilter = extern struct {
    filter: zphy.ObjectLayerPairFilter = .init(@This()),

    pub fn shouldCollide(
        _: *const zphy.ObjectLayerPairFilter,
        object1: zphy.ObjectLayer,
        object2: zphy.ObjectLayer,
    ) callconv(.c) bool {
        return switch (object1) {
            object_layers.non_moving => object2 == object_layers.moving,
            object_layers.moving => true,
            else => false,
        };
    }
};

pub const Motion = zphy.MotionType;
pub const BodyId = zphy.BodyId;

// Re-exports so consumers (examples, later cfuns) never import ecs.zig
// through a second module root.
pub const Store = ecs.Store;
pub const Origin = ecs.Origin;
pub const Transform = ecs.Transform;
pub const toMat = ecs.toMat;

pub const Shape = union(enum) {
    box: [3]f32, // half extents
    sphere: f32,
    cylinder: struct { half_height: f32, radius: f32 },
    capsule: struct { half_height: f32, radius: f32 },
};

pub const BodyDesc = struct {
    shape: Shape,
    pos: [3]f32 = .{ 0, 0, 0 },
    motion: Motion = .dynamic,
    friction: f32 = 0.5,
    restitution: f32 = 0.2,
};

fn objectLayerFor(motion: Motion) zphy.ObjectLayer {
    return switch (motion) {
        .static => object_layers.non_moving,
        .kinematic, .dynamic => object_layers.moving,
    };
}

fn makeShape(desc: Shape) !*zphy.Shape {
    const settings = switch (desc) {
        .box => |he| (try zphy.BoxShapeSettings.create(he)).asShapeSettings(),
        .sphere => |r| (try zphy.SphereShapeSettings.create(r)).asShapeSettings(),
        .cylinder => |d| (try zphy.CylinderShapeSettings.create(d.half_height, d.radius)).asShapeSettings(),
        .capsule => |d| (try zphy.CapsuleShapeSettings.create(d.half_height, d.radius)).asShapeSettings(),
    };
    defer settings.release();
    return settings.createShape();
}

pub fn init(allocator: std.mem.Allocator) !void {
    // num_threads = 0: no worker threads; jobs execute on the calling
    // thread during barrier waits (sequential, deterministic). On wasm
    // Jolt ignores the thread count entirely when built without pthreads.
    try zphy.init(allocator, .{ .num_threads = 0 });
}

pub fn deinit() void {
    zphy.deinit();
}

pub const Link = struct {
    body: zphy.BodyId,
    entity: ecs.Entity,
};

fn quatRotate(q: [4]f32, v: [3]f32) [3]f32 {
    // Jolt quat convention x,y,z,w.
    const u = [3]f32{ q[0], q[1], q[2] };
    const t = [3]f32{
        2 * (u[1] * v[2] - u[2] * v[1]),
        2 * (u[2] * v[0] - u[0] * v[2]),
        2 * (u[0] * v[1] - u[1] * v[0]),
    };
    return .{
        v[0] + q[3] * t[0] + (u[1] * t[2] - u[2] * t[1]),
        v[1] + q[3] * t[1] + (u[2] * t[0] - u[0] * t[2]),
        v[2] + q[3] * t[2] + (u[0] * t[1] - u[1] * t[0]),
    };
}

fn quatRotateInv(q: [4]f32, v: [3]f32) [3]f32 {
    return quatRotate(.{ -q[0], -q[1], -q[2], q[3] }, v);
}

pub const World = struct {
    allocator: std.mem.Allocator,
    physics: *zphy.PhysicsSystem,
    body_iface: *zphy.BodyInterface,
    layer_interface: BroadphaseLayerInterface,
    vs_broadphase: ObjectVsBroadphaseFilter,
    layer_pair: ObjectLayerPairFilter,
    links: std.ArrayListUnmanaged(Link) = .empty,

    pub fn create(allocator: std.mem.Allocator, max_bodies: u32) !*World {
        const self = try allocator.create(World);
        errdefer allocator.destroy(self);
        self.* = .{
            .allocator = allocator,
            .physics = undefined,
            .body_iface = undefined,
            .layer_interface = .{},
            .vs_broadphase = .{},
            .layer_pair = .{},
        };
        self.physics = try zphy.PhysicsSystem.create(
            @ptrCast(&self.layer_interface),
            @ptrCast(&self.vs_broadphase),
            @ptrCast(&self.layer_pair),
            .{ .max_bodies = max_bodies },
        );
        self.body_iface = @constCast(self.physics.getBodyInterface());
        return self;
    }

    pub fn destroy(self: *World) void {
        const allocator = self.allocator;
        self.physics.destroy();
        self.links.deinit(allocator);
        allocator.destroy(self);
    }

    pub fn setGravity(self: *World, gravity: [3]f32) void {
        self.physics.setGravity(gravity);
    }

    pub fn addBody(self: *World, desc: BodyDesc) !zphy.BodyId {
        const shape = try makeShape(desc.shape);
        defer shape.release();
        var settings = zphy.BodyCreationSettings{};
        settings.shape = shape;
        settings.position = .{ desc.pos[0], desc.pos[1], desc.pos[2], 0 };
        settings.motion_type = desc.motion;
        settings.object_layer = objectLayerFor(desc.motion);
        settings.friction = desc.friction;
        settings.restitution = desc.restitution;
        return self.body_iface.createAndAddBody(
            settings,
            if (desc.motion == .static) .dont_activate else .activate,
        ) catch |e| switch (e) {
            error.FailedToCreateBody => error.BodyCreationFailed,
        };
    }

    pub fn removeBody(self: *World, body: zphy.BodyId) void {
        self.body_iface.removeAndDestroyBody(body);
        for (self.links.items, 0..) |link, i| {
            if (link.body == body) {
                _ = self.links.swapRemove(i);
                break;
            }
        }
    }

    // Spawns an entity and a rigid body linked to it. The entity holds
    // an identity transform; sync() keeps it true while the body moves.
    pub fn spawnLinked(
        self: *World,
        store: *ecs.Store,
        origin: ecs.Origin,
        desc: BodyDesc,
    ) !Link {
        const body = try self.addBody(desc);
        errdefer self.removeBody(body);
        const entity = try store.spawn(origin);
        store.transform(entity).?.pos = desc.pos;
        const link = Link{ .body = body, .entity = entity };
        try self.links.append(self.allocator, link);
        return link;
    }

    pub fn step(self: *World, dt: f32) !void {
        try self.physics.update(dt, .{ .collision_steps = 1 });
    }

    pub fn posOf(self: *const World, body: zphy.BodyId) [3]f32 {
        return self.body_iface.getPosition(body);
    }

    pub fn rotOf(self: *const World, body: zphy.BodyId) [4]f32 {
        return self.body_iface.getRotation(body);
    }

    pub fn setLinearVelocity(self: *World, body: zphy.BodyId, vel: [3]f32) void {
        self.body_iface.activate(body);
        self.body_iface.setLinearVelocity(body, vel);
    }

    pub const RaycastHit = struct {
        body: zphy.BodyId,
        pos: [3]f32,
        normal: [3]f32,
        fraction: f32,
    };

    // First hit along from -> to against the current world state
    // (query runs outside the update loop; safe between steps).
    // World-space normal follows Body::GetWorldSpaceSurfaceNormal:
    // local position is center-of-mass-relative, rotated back by the
    // body rotation.
    pub fn raycast(self: *World, from: [3]f32, to: [3]f32) ?RaycastHit {
        const dir = [3]f32{
            to[0] - from[0],
            to[1] - from[1],
            to[2] - from[2],
        };
        const query = self.physics.getNarrowPhaseQuery();
        const result = query.castRay(
            .{
                .origin = .{ from[0], from[1], from[2], 1 },
                .direction = .{ dir[0], dir[1], dir[2], 0 },
            },
            .{},
        );
        if (!result.has_hit) return null;
        const hit = result.hit;
        const pos = [3]f32{
            from[0] + dir[0] * hit.fraction,
            from[1] + dir[1] * hit.fraction,
            from[2] + dir[2] * hit.fraction,
        };
        var lock: zphy.BodyLockRead = .{};
        zphy.BodyLockRead.lock(&lock, self.physics.getBodyLockInterface(), hit.body_id);
        defer zphy.BodyLockRead.unlock(&lock);
        var normal = [3]f32{ 0, 1, 0 };
        if (lock.body) |body| {
            const com: [3]f32 = .{ body.position[0], body.position[1], body.position[2] };
            const local = quatRotateInv(
                body.rotation,
                .{ pos[0] - com[0], pos[1] - com[1], pos[2] - com[2] },
            );
            normal = quatRotate(body.rotation, body.shape.getSurfaceNormal(hit.sub_shape_id, local));
        }
        return .{ .body = hit.body_id, .pos = pos, .normal = normal, .fraction = hit.fraction };
    }

    // Writes body transforms into the linked entities' transforms.
    pub fn sync(self: *World, store: *ecs.Store) void {
        for (self.links.items) |link| {
            const transform = store.transform(link.entity) orelse continue;
            transform.pos = self.posOf(link.body);
            transform.rot = self.rotOf(link.body);
        }
    }

    pub fn linkCount(self: *const World) usize {
        return self.links.items.len;
    }
};

// --- tests ---

const testing = std.testing;

test "layer filters" {
    const bpi = BroadphaseLayerInterface{};
    try testing.expectEqual(broad_phase_layers_len, BroadphaseLayerInterface.getNumBroadPhaseLayers(&bpi.interface));
    try testing.expectEqual(broad_phase_layers.non_moving, BroadphaseLayerInterface.getBroadPhaseLayer(&bpi.interface, object_layers.non_moving));
    try testing.expectEqual(broad_phase_layers.moving, BroadphaseLayerInterface.getBroadPhaseLayer(&bpi.interface, object_layers.moving));

    const vbp = ObjectVsBroadphaseFilter{};
    try testing.expect(ObjectVsBroadphaseFilter.shouldCollide(&vbp.filter, object_layers.moving, broad_phase_layers.non_moving));
    try testing.expect(ObjectVsBroadphaseFilter.shouldCollide(&vbp.filter, object_layers.moving, broad_phase_layers.moving));
    try testing.expect(!ObjectVsBroadphaseFilter.shouldCollide(&vbp.filter, object_layers.non_moving, broad_phase_layers.non_moving));
    try testing.expect(ObjectVsBroadphaseFilter.shouldCollide(&vbp.filter, object_layers.non_moving, broad_phase_layers.moving));

    const pair = ObjectLayerPairFilter{};
    try testing.expect(ObjectLayerPairFilter.shouldCollide(&pair.filter, object_layers.moving, object_layers.moving));
    try testing.expect(ObjectLayerPairFilter.shouldCollide(&pair.filter, object_layers.moving, object_layers.non_moving));
    try testing.expect(!ObjectLayerPairFilter.shouldCollide(&pair.filter, object_layers.non_moving, object_layers.non_moving));
    try testing.expect(ObjectLayerPairFilter.shouldCollide(&pair.filter, object_layers.non_moving, object_layers.moving));

    try testing.expectEqual(object_layers.non_moving, objectLayerFor(.static));
    try testing.expectEqual(object_layers.moving, objectLayerFor(.dynamic));
    try testing.expectEqual(object_layers.moving, objectLayerFor(.kinematic));
}

test "drop a box onto a floor" {
    try init(testing.allocator);
    defer deinit();

    var store = ecs.Store.init(testing.allocator);
    defer store.deinit();

    const world = try World.create(testing.allocator, 1024);
    defer world.destroy();
    world.setGravity(.{ 0, -9.81, 0 });

    const origin = try store.intern("physics-shapes");
    _ = try world.spawnLinked(&store, origin, .{
        .shape = .{ .box = .{ 15, 0.5, 15 } },
        .pos = .{ 0, -0.5, 0 },
        .motion = .static,
        .restitution = 0,
    });
    const box = try world.spawnLinked(&store, origin, .{
        .shape = .{ .box = .{ 0.5, 0.5, 0.5 } },
        .pos = .{ 2, 3, 0 },
        .restitution = 0,
    });

    var i: usize = 0;
    while (i < 120) : (i += 1) try world.step(1.0 / 60.0);
    world.sync(&store);

    const pos = world.posOf(box.body);
    try testing.expectApproxEqAbs(@as(f32, 2.0), pos[0], 0.2);
    try testing.expect(pos[1] < 0.6); // resting on the floor
    try testing.expectApproxEqAbs(@as(f32, 0.0), pos[2], 0.2);

    const t = store.transform(box.entity).?;
    try testing.expectApproxEqAbs(@as(f32, 0.5), t.pos[1], 0.1);
    try testing.expectApproxEqAbs(@as(f32, 2.0), t.pos[0], 0.01);
    try testing.expectEqual(@as(usize, 2), world.linkCount());

    // Remove the box body; the link goes with it, the floor stays.
    world.removeBody(box.body);
    try testing.expectEqual(@as(usize, 1), world.linkCount());
    try testing.expectEqual(@as(u32, 1), world.physics.getNumBodies());
}

test "raycast hits floor, sphere normal, misses upward" {
    try init(testing.allocator);
    defer deinit();

    var store = ecs.Store.init(testing.allocator);
    defer store.deinit();

    const world = try World.create(testing.allocator, 1024);
    defer world.destroy();

    const floor = try world.addBody(.{
        .shape = .{ .box = .{ 15, 0.5, 15 } },
        .pos = .{ 0, -0.5, 0 },
        .motion = .static,
        .restitution = 0,
    });
    const sphere = try world.addBody(.{
        .shape = .{ .sphere = 1 },
        .pos = .{ 2, 3, 0 },
    });

    // Straight down: first hit is the sphere top, normal +Y.
    const hit = world.raycast(.{ 2, 10, 0 }, .{ 2, -10, 0 }).?;
    try testing.expectEqual(sphere, hit.body);
    try testing.expectApproxEqAbs(@as(f32, 4.0), hit.pos[1], 0.001);
    try testing.expectApproxEqAbs(@as(f32, 2.0), hit.pos[0], 0.001);
    try testing.expectApproxEqAbs(@as(f32, 1.0), hit.normal[1], 0.001);
    try testing.expectApproxEqAbs(@as(f32, 0.0), hit.normal[0], 0.001);
    try testing.expectApproxEqAbs(@as(f32, 0.3), hit.fraction, 0.001);

    // Past the sphere down the same line: the floor, hit at y = 0,
    // body-origin == COM for a box at identity rotation.
    const floor_hit = world.raycast(.{ -2, 10, 0 }, .{ -2, -10, 0 }).?;
    try testing.expectEqual(floor, floor_hit.body);
    try testing.expectApproxEqAbs(@as(f32, 0.0), floor_hit.pos[1], 0.001);
    try testing.expectApproxEqAbs(@as(f32, 1.0), floor_hit.normal[1], 0.001);

    try testing.expect(world.raycast(.{ 2, 5, 0 }, .{ 2, 20, 0 }) == null);
}
