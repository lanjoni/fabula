const std = @import("std");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");
const scene_graph = @import("scene_graph.zig");

// The fbl.scene/ cfuns and the per-frame scene step (docs/protocol.md
// scene/). One State per booted engine. Scripts register scenes as a
// map; switch!/push!/pop! are deferred to end of frame; delta factors
// time-scale a single scene's :update.
//
// Callbacks (:preload/:create/:update/:destroy) run outside any Janet
// frame, so invocation goes through janet_pcall; errors surface as
// engine eval errors, never a crash.

pub const Key = u32;

const Pending = union(enum) {
    switch_to: Key,
    start_only: []Key,
    push: Key,
    pop,
};

var registered: ?*State = null;

pub fn register(env: [*c]j.JanetTable, s: *State) fbl.Error!void {
    registered = s;
    const mod = try fbl.module(env, "scene");
    j.janet_def(
        mod,
        "register!",
        j.janet_wrap_cfunction(&cfunRegister),
        "(fbl.scene/register! {:key1 def1 :key2 def2 ...} &opt {:start-only [:key1]})\n\n" ++
            "Register scenes. Each def is a table/struct with optional :preload, :create, :update, :destroy functions (:update takes {:frame n :delta dt}; the others take nothing) and :depends, an array of scene keys. Missing and cyclic depends across the registered set are rejected. Duplicate scene keys throw. If supplied, :start-only replaces the active stack at the end of the frame with the listed scenes in order. Other scenes stay registered.",
    );
    j.janet_def(
        mod,
        "switch!",
        j.janet_wrap_cfunction(&cfunSwitch),
        "(fbl.scene/switch! key)\n\nReplace the whole scene stack with the given scene. Deferred to end of frame: deactivating scenes run :destroy, the new scene runs :preload then :create. Later transition calls in the same frame replace the pending one.",
    );
    j.janet_def(
        mod,
        "push!",
        j.janet_wrap_cfunction(&cfunPush),
        "(fbl.scene/push! key)\n\nStack the given scene on top without disturbing those below. Deferred to end of frame (:preload then :create).",
    );
    j.janet_def(
        mod,
        "pop!",
        j.janet_wrap_cfunction(&cfunPop),
        "(fbl.scene/pop!)\n\nRemove the top scene of the stack, running its :destroy. Deferred to end of frame. Errors when the stack is empty.",
    );
    j.janet_def(
        mod,
        "set-delta-factor!",
        j.janet_wrap_cfunction(&cfunSetDeltaFactor),
        "(fbl.scene/set-delta-factor! key factor)\n\nTime-scale one scene's :update delta (slow-mo, pause with 0) on top of the global time scale without touching other scenes or physics. Immediate.",
    );
    // Re-merge so the merged prefix bindings see the cfuns just bound.
    try fbl.merge(env, "scene");
}

pub fn clearRegistered(s: *State) void {
    if (registered == s) registered = null;
}

pub const State = struct {
    allocator: std.mem.Allocator,

    // interned: name -> key (keys are indices into the lists below)
    indices: std.StringHashMapUnmanaged(Key) = .empty,
    key_names: std.ArrayListUnmanaged([]const u8) = .empty,
    // key -> GC-rooted def value, validated at register!
    defs: std.ArrayListUnmanaged(j.Janet) = .empty,
    dep_names: std.ArrayListUnmanaged([]const []const u8) = .empty,

    // bottom of stack first; :update runs in stack order
    active: std.ArrayListUnmanaged(Key) = .empty,
    factors: std.AutoHashMapUnmanaged(Key, f64) = .empty,
    pending: ?Pending = null,

    pub fn init(allocator: std.mem.Allocator) State {
        return .{ .allocator = allocator };
    }

    pub fn deinit(self: *State) void {
        self.setPending(null);
        for (self.defs.items) |d| _ = j.janet_gcunroot(d);
        self.defs.deinit(self.allocator);
        for (self.key_names.items) |n| self.allocator.free(n);
        self.key_names.deinit(self.allocator);
        for (self.dep_names.items) |ds| {
            for (ds) |dep| self.allocator.free(dep);
            self.allocator.free(ds);
        }
        self.dep_names.deinit(self.allocator);
        self.indices.deinit(self.allocator);
        self.active.deinit(self.allocator);
        self.factors.deinit(self.allocator);
        self.* = undefined;
    }

    pub fn lookup(self: *const State, name: []const u8) ?Key {
        return self.indices.get(name);
    }

    // Per-frame: updates in stack order with each scene's delta factor,
    // then the deferred transition (docs/protocol.md scene/).
    pub fn step(self: *State, frame: i64, dt_raw: f64) fbl.Error!void {
        var update_result: fbl.Error!void = {};
        for (self.active.items) |k| {
            const factor = self.factors.get(k) orelse 1.0;
            self.callTick(k, "update", frame, dt_raw * factor) catch |err| {
                update_result = err;
                break;
            };
        }
        try self.applyPending();
        return update_result;
    }

    fn fieldFn(self: *const State, k: Key, field: [*:0]const u8) fbl.Error!?j.Janet {
        const def = self.defs.items[k];
        const v = j.janet_get(def, j.janet_ckeywordv(field));
        if (j.janet_checktype(v, j.JANET_NIL) != 0) return null;
        if (j.janet_checktype(v, j.JANET_FUNCTION) == 0) {
            self.logCallbackError(k, field, j.janet_cstringv("expected a function"));
            return error.EvalFailed;
        }
        return v;
    }

    fn call0(self: *State, k: Key, field: [*:0]const u8) fbl.Error!void {
        const fnv = try self.fieldFn(k, field) orelse return;
        try self.pcallFn(fnv, 0, null, k, field);
    }

    fn callTick(self: *State, k: Key, field: [*:0]const u8, frame: i64, delta: f64) fbl.Error!void {
        const fnv = try self.fieldFn(k, field) orelse return;
        // The frame argument is a fresh struct: root it until the pcall
        // has it on the fiber stack.
        const argv = [_]j.Janet{tickArg(frame, delta)};
        j.janet_gcroot(argv[0]);
        defer _ = j.janet_gcunroot(argv[0]);
        try self.pcallFn(fnv, 1, &argv, k, field);
    }

    fn pcallFn(self: *const State, fnv: j.Janet, argc: i32, argv: ?[]const j.Janet, k: Key, field: [*:0]const u8) fbl.Error!void {
        var out: j.Janet = undefined;
        const fun = j.janet_unwrap_function(fnv);
        const sig = j.janet_pcall(
            fun,
            argc,
            if (argv) |a| a.ptr else null,
            &out,
            null,
        );
        if (sig != @as(j.JanetSignal, @intCast(j.JANET_SIGNAL_OK))) {
            self.logCallbackError(k, field, out);
            return error.EvalFailed;
        }
    }

    fn logCallbackError(self: *const State, k: Key, field: [*:0]const u8, value: j.Janet) void {
        var buf: [256]u8 = undefined;
        const label = std.fmt.bufPrint(&buf, "scene :{s} :{s}", .{ self.key_names.items[k], std.mem.span(field) }) catch
            "scene callback";
        fbl.logError(label, value);
    }

    fn setPending(self: *State, next: ?Pending) void {
        if (self.pending) |previous| switch (previous) {
            .start_only => |keys| self.allocator.free(keys),
            else => {},
        };
        self.pending = next;
    }

    fn applyPending(self: *State) fbl.Error!void {
        const p = self.pending orelse return;
        self.pending = null;
        switch (p) {
            .pop => {
                if (self.active.pop()) |k| try self.call0(k, "destroy");
            },
            .push => |k| {
                try self.active.ensureUnusedCapacity(self.allocator, 1);
                try self.activate(k);
                self.active.appendAssumeCapacity(k);
            },
            .switch_to => |k| try self.replaceActive(&.{k}),
            .start_only => |keys| {
                defer self.allocator.free(keys);
                try self.replaceActive(keys);
            },
        }
    }

    fn replaceActive(self: *State, keys: []const Key) fbl.Error!void {
        try self.active.ensureTotalCapacity(self.allocator, keys.len);
        try self.destroyActive();
        errdefer {
            self.destroyActive() catch {};
            self.setPending(null);
        }
        for (keys) |k| {
            self.activate(k) catch |err| {
                self.call0(k, "destroy") catch {};
                return err;
            };
            self.active.appendAssumeCapacity(k);
        }
    }

    fn destroyActive(self: *State) fbl.Error!void {
        var result: fbl.Error!void = {};
        for (self.active.items) |k| self.call0(k, "destroy") catch |err| {
            result = err;
        };
        self.active.clearRetainingCapacity();
        return result;
    }

    pub fn reset(self: *State) fbl.Error!void {
        const result = self.destroyActive();
        self.factors.clearRetainingCapacity();
        self.setPending(null);
        self.indices.clearRetainingCapacity();
        for (self.key_names.items) |n| self.allocator.free(n);
        self.key_names.clearRetainingCapacity();
        for (self.dep_names.items) |ds| {
            for (ds) |dep| self.allocator.free(dep);
            self.allocator.free(ds);
        }
        self.dep_names.clearRetainingCapacity();
        for (self.defs.items) |d| _ = j.janet_gcunroot(d);
        self.defs.clearRetainingCapacity();
        return result;
    }

    fn activate(self: *State, k: Key) fbl.Error!void {
        try self.call0(k, "preload");
        try self.call0(k, "create");
    }
};

fn tickArg(frame: i64, delta: f64) j.Janet {
    // Intern the keys before the struct build (render_stats lesson:
    // interning may allocate and sweep an unrooted half-built struct).
    const kf = j.janet_ckeywordv("frame");
    const kd = j.janet_ckeywordv("delta");
    const s = j.janet_struct_begin(2);
    j.janet_struct_put(s, kf, wrapTick(frame));
    j.janet_struct_put(s, kd, j.janet_wrap_number(delta));
    return j.janet_wrap_struct(j.janet_struct_end(s));
}

fn wrapTick(frame: i64) j.Janet {
    if (frame >= std.math.minInt(i32) and frame <= std.math.maxInt(i32))
        return j.janet_wrap_integer(@intCast(frame));
    return j.janet_wrap_number(@floatFromInt(frame));
}

const BatchEntry = struct {
    name: []const u8,
    deps: []const []const u8,
    def: j.Janet,
};

fn cfunRegister(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_arity(argc, 1, 2);
    const st = registered orelse j.janet_panic("scene state not initialized");
    if (!fbl.isMap(argv[0]))
        j.janet_panic("fbl.scene/register! expects a map of scenes (:key def)");
    if (argc == 2 and !fbl.isMap(argv[1]))
        j.janet_panic("fbl.scene/register! expects an options map");
    const start_only = if (argc == 2) j.janet_get(argv[1], j.janet_ckeywordv("start-only")) else j.janet_wrap_nil();

    var buf: [256]u8 = undefined;
    const message = registerBatch(st, argv[0], start_only, &buf) catch |err| switch (err) {
        error.DuplicateScene => "fbl.scene/register!: duplicate scene key",
        error.MissingDependency => "fbl.scene/register!: :depends references an unknown scene",
        error.CyclicDependency => "fbl.scene/register!: cyclic :depends",
        error.OutOfMemory => "fbl.scene/register!: out of memory",
    };
    if (message) |msg| j.janet_panic(msg.ptr);
    return j.janet_wrap_nil();
}

fn registerBatch(st: *State, map: j.Janet, start_only: j.Janet, buf: []u8) scene_graph.Error!?[:0]const u8 {
    var arena = std.heap.ArenaAllocator.init(st.allocator);
    defer arena.deinit();
    const scratch = arena.allocator();
    var batch: std.ArrayListUnmanaged(BatchEntry) = .empty;
    var combined: std.ArrayListUnmanaged(scene_graph.Entry) = .empty;
    for (st.key_names.items, st.dep_names.items) |name, deps| {
        try combined.append(scratch, .{ .name = name, .deps = deps });
    }
    var key = j.janet_wrap_nil();
    while (true) {
        key = j.janet_next(map, key);
        if (j.janet_checktype(key, j.JANET_NIL) != 0) break;
        const name = fbl.valueName(key) orelse
            return "fbl.scene/register!: scene keys must be keywords or symbols";
        const def = j.janet_get(map, key);
        if (!fbl.isMap(def))
            return std.mem.printSentinel(buf, "fbl.scene/register!: scene :{s} def must be a table or struct", .{name}, 0) catch
                "fbl.scene/register!: scene def must be a table or struct";
        for ([_][*:0]const u8{ "preload", "create", "update", "destroy" }) |field| {
            const value = j.janet_get(def, j.janet_ckeywordv(field));
            if (j.janet_checktype(value, j.JANET_NIL) == 0 and j.janet_checktype(value, j.JANET_FUNCTION) == 0)
                return std.mem.printSentinel(buf, "fbl.scene/register!: scene :{s} :{s} must be a function", .{ name, std.mem.span(field) }, 0) catch
                    "fbl.scene/register!: scene callback must be a function";
        }
        const value = j.janet_get(def, j.janet_ckeywordv("depends"));
        var deps: []const []const u8 = &.{};
        if (j.janet_checktype(value, j.JANET_NIL) == 0) {
            var items: [*c]const j.Janet = null;
            var len: i32 = 0;
            if (j.janet_indexed_view(value, &items, &len) == 0)
                return "fbl.scene/register!: :depends must be an array of scene keys";
            const names = try scratch.alloc([]const u8, @intCast(len));
            for (items[0..@intCast(len)], names) |item, *dependency| {
                dependency.* = fbl.valueName(item) orelse
                    return "fbl.scene/register!: :depends entries must be scene keys";
            }
            deps = names;
        }

        try batch.append(scratch, .{ .name = name, .deps = deps, .def = def });
        try combined.append(scratch, .{ .name = name, .deps = deps });
    }
    try scene_graph.validate(scratch, combined.items);

    var startup_keys: ?[]Key = null;
    errdefer if (startup_keys) |keys| st.allocator.free(keys);
    if (j.janet_checktype(start_only, j.JANET_NIL) == 0) {
        var items: [*c]const j.Janet = null;
        var len: i32 = 0;
        if (j.janet_indexed_view(start_only, &items, &len) == 0)
            return "fbl.scene/register!: :start-only must be an array or tuple of scene keys";
        const keys = try scratch.alloc(Key, @intCast(len));
        for (items[0..keys.len], keys, 0..) |item, *key_out, i| {
            const name = fbl.valueName(item) orelse
                return "fbl.scene/register!: :start-only entries must be scene keys";
            const scene_key: Key = for (combined.items, 0..) |entry, index| {
                if (std.mem.eql(u8, entry.name, name)) break @intCast(index);
            } else return "fbl.scene/register!: :start-only references an unknown scene";
            if (std.mem.indexOfScalar(Key, keys[0..i], scene_key) != null)
                return "fbl.scene/register!: duplicate :start-only scene";
            key_out.* = scene_key;
        }
        startup_keys = try st.allocator.dupe(Key, keys);
    }
    try commit(st, batch.items);
    if (startup_keys) |keys| st.setPending(.{ .start_only = keys });
    return null;
}

fn commit(st: *State, batch: []const BatchEntry) std.mem.Allocator.Error!void {
    const allocator = st.allocator;
    const key_count = st.indices.count() + @as(u32, @intCast(batch.len));
    try st.indices.ensureTotalCapacity(allocator, key_count);
    try st.key_names.ensureUnusedCapacity(allocator, batch.len);
    try st.dep_names.ensureUnusedCapacity(allocator, batch.len);
    try st.defs.ensureUnusedCapacity(allocator, batch.len);

    const base = st.key_names.items.len;
    errdefer {
        for (st.key_names.items[base..]) |name| allocator.free(name);
        st.key_names.shrinkRetainingCapacity(base);
    }
    for (batch) |e| st.key_names.appendAssumeCapacity(try allocator.dupe(u8, e.name));

    errdefer {
        for (st.dep_names.items[base..]) |deps| {
            for (deps) |dep| allocator.free(dep);
            allocator.free(deps);
        }
        st.dep_names.shrinkRetainingCapacity(base);
    }
    for (batch) |e| st.dep_names.appendAssumeCapacity(try dupeDeps(allocator, e.deps));

    for (batch, 0..) |e, i| {
        j.janet_gcroot(e.def);
        st.defs.appendAssumeCapacity(e.def);
        st.indices.putAssumeCapacityNoClobber(st.key_names.items[base + i], @intCast(base + i));
    }
}

fn dupeDeps(allocator: std.mem.Allocator, deps: []const []const u8) std.mem.Allocator.Error![]const []const u8 {
    const owned = try allocator.alloc([]const u8, deps.len);
    errdefer allocator.free(owned);
    var done: usize = 0;
    errdefer for (owned[0..done]) |dep| allocator.free(dep);
    for (deps, owned) |dep, *dest| {
        dest.* = try allocator.dupe(u8, dep);
        done += 1;
    }
    return owned;
}

pub fn resolveKeyOrPanic(st: *State, v: j.Janet, fname: []const u8) Key {
    var buf: [256]u8 = undefined;
    const name = fbl.valueName(v) orelse
        fbl.panicFmt(&buf, "fbl.scene/{s} expects a scene key", .{fname});
    if (st.lookup(name)) |k| return k;
    fbl.panicFmt(&buf, "fbl.scene/{s}: unknown scene :{s}", .{ fname, name });
}

fn cfunSwitch(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = registered orelse j.janet_panic("scene state not initialized");
    const k = resolveKeyOrPanic(st, argv[0], "switch!");
    st.setPending(.{ .switch_to = k });
    return j.janet_wrap_nil();
}

fn cfunPush(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = registered orelse j.janet_panic("scene state not initialized");
    const k = resolveKeyOrPanic(st, argv[0], "push!");
    st.setPending(.{ .push = k });
    return j.janet_wrap_nil();
}

fn cfunPop(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    _ = argc;
    _ = argv;
    const st = registered orelse j.janet_panic("scene state not initialized");
    if (st.active.items.len == 0)
        j.janet_panic("fbl.scene/pop!: no active scene");
    st.setPending(.pop);
    return j.janet_wrap_nil();
}

fn cfunSetDeltaFactor(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const st = registered orelse j.janet_panic("scene state not initialized");
    const k = resolveKeyOrPanic(st, argv[0], "set-delta-factor!");
    if (j.janet_checktype(argv[1], j.JANET_NUMBER) == 0)
        j.janet_panic("fbl.scene/set-delta-factor! expects a number factor");
    const n = j.janet_unwrap_number(argv[1]);
    if (!(n >= 0)) j.janet_panic("fbl.scene/set-delta-factor!: factor must be >= 0");
    st.factors.put(fbl.allocator, k, n) catch
        j.janet_panic("fbl.scene/set-delta-factor!: out of memory");
    return j.janet_wrap_nil();
}

// ---------------------------------------------------------------------------
// Engine tests: the lifecycle runs through real Janet callbacks; a game
// cfun spies into Zig so the whole path (register -> defer -> step ->
// pcall) is covered.
// ---------------------------------------------------------------------------

var hit_log: std.ArrayListUnmanaged([]const u8) = .empty;

fn recordHit(name: []const u8) void {
    if (fbl.allocator.dupe(u8, name)) |copy| {
        hit_log.append(fbl.allocator, copy) catch {};
    } else |_| {}
}

fn resetHits() void {
    for (hit_log.items) |s| fbl.allocator.free(s);
    hit_log.clearRetainingCapacity();
}

fn expectHits(expected: []const []const u8) !void {
    try std.testing.expectEqual(expected.len, hit_log.items.len);
    for (expected, hit_log.items) |want, got| {
        try std.testing.expectEqualStrings(want, got);
    }
}

test "scene lifecycle: register, switch, update, push, pop, factors" {
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer {
        resetHits();
        engine.shutdown();
    }
    engine.define("t/hit", recordHit, "(t/hit v)\n\nTest spy.");

    // Bad configs throw as eval errors.
    try std.testing.expectError(error.EvalFailed, engine.eval(
        "(fbl.scene/register! {:bad {:depends [:nope]}})",
    ));
    try std.testing.expectError(error.EvalFailed, engine.eval(
        "(fbl.scene/register! {:x {:depends [:y]} :y {:depends [:x]}})",
    ));
    try std.testing.expectError(error.EvalFailed, engine.eval(
        "(fbl.scene/register! {:m {:update 5}})",
    ));
    try std.testing.expectError(error.EvalFailed, engine.eval(
        "(fbl.scene/register! {:menu {} 'menu {}})",
    ));
    try std.testing.expect(engine.scene.lookup("menu") == null);

    _ = try engine.eval(
        \\(fbl.scene/register!
        \\  {:menu {:create (fn [] (t/hit "menu-create"))
        \\          :update (fn [a] (t/hit (string "menu-update " (a :delta))))}
        \\   :hud {:depends [:menu]
        \\         :create (fn [] (t/hit "hud-create"))
        \\         :update (fn [a] (t/hit "hud-update"))
        \\         :destroy (fn [] (t/hit "hud-destroy"))}})
    );
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.scene/register! {:menu {}})"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.scene/switch! :nope)"));

    // switch! is deferred: nothing moved until the frame steps.
    _ = try engine.eval("(fbl.scene/switch! :menu)");
    try engine.scene.step(1, 0.125);
    try expectHits(&.{"menu-create"});
    resetHits();

    // Update receives the delta factor-scaled delta.
    _ = try engine.eval("(fbl.scene/set-delta-factor! :menu 0.5)");
    try engine.scene.step(2, 0.125);
    try expectHits(&.{"menu-update 0.0625"});
    resetHits();

    _ = try engine.eval("(fbl.scene/push! :hud)");
    try engine.scene.step(3, 0.125);
    // Bottom of stack first; hud boots at end of frame.
    try expectHits(&.{ "menu-update 0.0625", "hud-create" });
    resetHits();

    try engine.scene.step(4, 0.125);
    try expectHits(&.{ "menu-update 0.0625", "hud-update" });
    resetHits();

    _ = try engine.eval("(fbl.scene/pop!)");
    try engine.scene.step(5, 0.125);
    // hud still updates on the pop frame; its :destroy runs end of frame.
    try expectHits(&.{ "menu-update 0.0625", "hud-update", "hud-destroy" });
}

test "scene start-only activates an ordered subset and leaves other scenes registered" {
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer {
        resetHits();
        engine.shutdown();
    }
    engine.define("t/hit", recordHit, "(t/hit v)\n\nTest spy.");

    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.scene/register! {:arena {}} {:start-only :arena})"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.scene/register! {:arena {}} {:start-only [:missing]})"));
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.scene/register! {:arena {}} {:start-only [:arena 'arena]})"));
    try std.testing.expect(engine.scene.lookup("arena") == null);

    _ = try engine.eval(
        \\(fbl.scene/register!
        \\  {:hud {:depends [:arena] :create (fn [] (t/hit "hud-create"))}
        \\   :debug {:create (fn [] (t/hit "debug-create"))
        \\           :destroy (fn [] (t/hit "debug-destroy"))}
        \\   :arena {:create (fn [] (t/hit "arena-create"))}}
        \\  {:start-only [:arena :hud]})
    );
    try std.testing.expectEqual(@as(usize, 0), engine.scene.active.items.len);
    try engine.scene.step(1, 0);
    try expectHits(&.{ "arena-create", "hud-create" });
    resetHits();

    _ = try engine.eval("(fbl.scene/push! :debug)");
    try engine.scene.step(2, 0);
    try expectHits(&.{"debug-create"});
    resetHits();

    _ = try engine.eval("(fbl.scene/register! {} {:start-only []})");
    try engine.scene.step(3, 0);
    try expectHits(&.{"debug-destroy"});
    try std.testing.expectEqual(@as(usize, 0), engine.scene.active.items.len);
}

test "scene start-only cleans up earlier scenes if startup fails" {
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer {
        resetHits();
        engine.shutdown();
    }
    engine.define("t/hit", recordHit, "(t/hit v)\n\nTest spy.");
    _ = try engine.eval(
        \\(fbl.scene/register!
        \\  {:first {:create (fn [] (t/hit "first-create"))
        \\           :destroy (fn [] (t/hit "first-destroy"))}
        \\   :broken {:create (fn [] (error "broken scene"))}
        \\   :later {:create (fn [] (t/hit "later-create"))}}
        \\  {:start-only [:first :broken :later]})
    );
    try std.testing.expectError(error.EvalFailed, engine.scene.step(1, 0));
    try expectHits(&.{ "first-create", "first-destroy" });
    try std.testing.expectEqual(@as(usize, 0), engine.scene.active.items.len);
}

test "scene switch! destroys the stack and boots the new scene" {
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer {
        resetHits();
        engine.shutdown();
    }
    engine.define("t/hit", recordHit, "(t/hit v)\n\nTest spy.");
    _ = try engine.eval(
        \\(fbl.scene/register!
        \\  {:a {:create (fn [] (t/hit "a-create")) :destroy (fn [] (t/hit "a-destroy"))}
        \\   :b {:create (fn [] (t/hit "b-create"))}})
    );
    _ = try engine.eval("(fbl.scene/switch! :a)");
    try engine.scene.step(1, 0.125);
    try expectHits(&.{"a-create"});
    resetHits();
    _ = try engine.eval("(fbl.scene/switch! :b)");
    try engine.scene.step(2, 0.125);
    try expectHits(&.{ "a-destroy", "b-create" });
}

test "scene update errors eval-fail without crashing" {
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    _ = try engine.eval(
        \\(def broken @{:update (fn [a] (error "boom"))})
        \\(fbl.scene/register! @{:bad broken :good {}})
    );
    _ = try engine.eval("(fbl.scene/switch! :bad)");
    // The deferred switch boots the scene at the end of the first step;
    // the update error surfaces on the second.
    try engine.scene.step(1, 0.125);
    try std.testing.expectError(error.EvalFailed, engine.scene.step(2, 0.125));

    _ = try engine.eval("(put broken :update 5) (fbl.scene/switch! :good)");
    try std.testing.expectError(error.EvalFailed, engine.scene.step(3, 0.125));
    try std.testing.expectEqualSlices(Key, &.{engine.scene.lookup("good").?}, engine.scene.active.items);
    try engine.scene.step(4, 0.125);

    const alive = try engine.eval("(+ 40 2)");
    try std.testing.expectEqual(@as(i32, 42), j.janet_unwrap_integer(alive));
}

test "scene reset clears the stack and registrations after destroy errors" {
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    _ = try engine.eval(
        \\(var destroyed false)
        \\(fbl.scene/register! {:first {:destroy (fn [] (error "destroy failed"))}
        \\                      :second {:destroy (fn [] (set destroyed true))}})
        \\(fbl.scene/push! :first)
    );
    try engine.scene.step(1, 0);
    _ = try engine.eval("(fbl.scene/push! :second)");
    try engine.scene.step(2, 0);

    try std.testing.expectError(error.EvalFailed, engine.scene.reset());
    try std.testing.expect(try engine.evalBoolean("destroyed"));
    try std.testing.expectEqual(@as(usize, 0), engine.scene.active.items.len);
    _ = try engine.eval("(fbl.scene/register! {:first {}}) (fbl.scene/switch! :first)");
    try engine.scene.step(3, 0);
}

test "scene pop! on empty stack errors" {
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.scene/pop!)"));
}
