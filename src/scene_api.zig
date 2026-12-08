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
        "(fbl.scene/register! {:key1 def1 :key2 def2 ...})\n\n" ++
            "Register scenes (map form only). Each def is a table/struct with optional :preload, :create, :update, :destroy functions (:update takes {:frame n :delta dt}; the others take nothing) and :depends, an array of scene keys. Missing and cyclic depends across the registered set are rejected. Duplicate scene keys throw.",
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
        "(fbl.scene/set-delta-factor! key factor)\n\nTime-scale one scene's :update delta (slow-mo, pause with 0) without touching other scenes or physics. Immediate.",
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
        for (self.active.items) |k| {
            const factor = self.factors.get(k) orelse 1.0;
            try self.callTick(k, "update", frame, dt_raw * factor);
        }
        try self.applyPending();
    }

    fn fieldFn(self: *const State, k: Key, field: [*:0]const u8) ?j.Janet {
        const def = self.defs.items[k];
        const v = j.janet_get(def, j.janet_ckeywordv(field));
        if (j.janet_checktype(v, j.JANET_NIL) != 0) return null;
        return v;
    }

    fn call0(self: *State, k: Key, field: [*:0]const u8) fbl.Error!void {
        const fnv = self.fieldFn(k, field) orelse return;
        try pcallFn(fnv, 0, null, k, field);
    }

    fn callTick(self: *State, k: Key, field: [*:0]const u8, frame: i64, delta: f64) fbl.Error!void {
        const fnv = self.fieldFn(k, field) orelse return;
        // The frame argument is a fresh struct: root it until the pcall
        // has it on the fiber stack.
        const argv = [_]j.Janet{tickArg(frame, delta)};
        j.janet_gcroot(argv[0]);
        defer _ = j.janet_gcunroot(argv[0]);
        try pcallFn(fnv, 1, &argv, k, field);
    }

    fn pcallFn(fnv: j.Janet, argc: i32, argv: ?[]const j.Janet, k: Key, field: [*:0]const u8) fbl.Error!void {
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
            var head: [128]u8 = undefined;
            const label = std.fmt.bufPrintZ(&head, "scene :{d} :{s}", .{ k, std.mem.span(field) }) catch
                "scene callback";
            fbl.logError(label, out);
            return error.EvalFailed;
        }
    }

    fn applyPending(self: *State) fbl.Error!void {
        const p = self.pending orelse return;
        self.pending = null;
        switch (p) {
            .pop => {
                if (self.active.pop()) |k| try self.call0(k, "destroy");
            },
            .push => |k| {
                try self.activate(k);
                try self.active.append(self.allocator, k);
            },
            .switch_to => |k| {
                for (self.active.items) |sk| try self.call0(sk, "destroy");
                self.active.clearRetainingCapacity();
                try self.activate(k);
                try self.active.append(self.allocator, k);
            },
        }
    }

    // Hot-reload teardown (src/reload.zig): active scenes run :destroy
    // in stack order, then everything resets so the re-evaluated main
    // re-registers with the fresh definitions. A pending transition is
    // dropped (its keys refer to cleared registrations; main re-queues
    // its own switch). First destroy error propagates, matching the
    // switch path.
    pub fn reset(self: *State) fbl.Error!void {
        for (self.active.items) |k| try self.call0(k, "destroy");
        self.active.clearRetainingCapacity();
        self.factors.clearRetainingCapacity();
        self.pending = null;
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
    deps: std.ArrayListUnmanaged([]const u8) = .empty,
    def: j.Janet,
};

fn cfunRegister(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = registered orelse j.janet_panic("scene state not initialized");
    const map = fbl.asStruct(argv[0]) orelse
        j.janet_panic("fbl.scene/register! expects a map of scenes (:key def)");

    var batch = std.ArrayListUnmanaged(BatchEntry).empty;
    defer {
        for (batch.items) |*e| {
            for (e.deps.items) |d| fbl.allocator.free(d);
            e.deps.deinit(fbl.allocator);
        }
        batch.deinit(fbl.allocator);
    }

    var key = j.janet_wrap_nil();
    while (true) {
        key = j.janet_next(j.janet_wrap_struct(map), key);
        if (j.janet_checktype(key, j.JANET_NIL) != 0) break;
        const name = fbl.valueName(key) orelse
            j.janet_panic("fbl.scene/register!: scene keys must be keywords or symbols");
        const def = j.janet_get(j.janet_wrap_struct(map), key);
        checkDef(name, def);

        var entry = BatchEntry{ .name = name, .def = def };
        readDeps(&entry, def);
        batch.append(fbl.allocator, entry) catch
            j.janet_panic("fbl.scene/register!: out of memory");
    }

    // Validate the batch together with the already-registered scenes.
    var combined = std.ArrayListUnmanaged(scene_graph.Entry).empty;
    defer combined.deinit(fbl.allocator);
    for (st.key_names.items, st.dep_names.items) |n, ds| {
        combined.append(fbl.allocator, .{ .name = n, .deps = ds }) catch
            j.janet_panic("fbl.scene/register!: out of memory");
    }
    for (batch.items) |e| {
        combined.append(fbl.allocator, .{ .name = e.name, .deps = e.deps.items }) catch
            j.janet_panic("fbl.scene/register!: out of memory");
    }
    scene_graph.validate(fbl.allocator, combined.items) catch |err| switch (err) {
        error.MissingDependency => j.janet_panic("fbl.scene/register!: :depends references an unknown scene"),
        error.CyclicDependency => j.janet_panic("fbl.scene/register!: cyclic :depends"),
        error.OutOfMemory => j.janet_panic("fbl.scene/register!: out of memory"),
    };

    for (batch.items) |e| {
        if (st.lookup(e.name) != null) {
            var buf: [256]u8 = undefined;
            const msg = std.fmt.bufPrintZ(&buf, "fbl.scene/register!: scene :{s} is already registered", .{e.name}) catch
                "fbl.scene/register!: duplicate scene key";
            j.janet_panic(msg.ptr);
        }
    }
    commit(st, batch.items) catch |err| switch (err) {
        error.OutOfMemory => j.janet_panic("fbl.scene/register!: out of memory"),
    };
    return j.janet_wrap_nil();
}

// Memory note: janet_panic is noreturn via longjmp, so the batch lists
// above skip their defers on the error path only — bounded by the
// invalid config's size.
fn commit(st: *State, batch: []const BatchEntry) std.mem.Allocator.Error!void {
    // Reserve everything up front, then dupe the owned strings per
    // section with rollback errdefers; the final append loop cannot
    // fail (capacity ensured, defs rooted before append).
    const key_count = st.indices.count() + @as(u32, @intCast(batch.len));
    try st.indices.ensureTotalCapacity(fbl.allocator, key_count);
    try st.key_names.ensureUnusedCapacity(fbl.allocator, batch.len);
    try st.dep_names.ensureUnusedCapacity(fbl.allocator, batch.len);
    try st.defs.ensureUnusedCapacity(fbl.allocator, batch.len);

    const name_base = st.key_names.items.len;
    errdefer {
        for (st.key_names.items[name_base..]) |n| fbl.allocator.free(n);
        st.key_names.shrinkRetainingCapacity(name_base);
    }
    for (batch) |e| {
        const dup = try fbl.allocator.dupe(u8, e.name);
        st.key_names.appendAssumeCapacity(dup);
    }

    const dep_base = st.dep_names.items.len;
    errdefer {
        for (st.dep_names.items[dep_base..]) |ds| {
            for (ds) |d| fbl.allocator.free(d);
            fbl.allocator.free(ds);
        }
        st.dep_names.shrinkRetainingCapacity(dep_base);
    }
    for (batch) |e| {
        st.dep_names.appendAssumeCapacity(try dupeDeps(&e));
    }

    const def_base = st.defs.items.len;
    errdefer {
        for (st.defs.items[def_base..]) |d| _ = j.janet_gcunroot(d);
        st.defs.shrinkRetainingCapacity(def_base);
    }
    for (batch) |e| {
        j.janet_gcroot(e.def);
        st.defs.appendAssumeCapacity(e.def);
    }

    for (batch, 0..) |_, i| {
        // Capacity ensured above; the key points into the owned name
        // list, so this cannot fail.
        st.indices.putAssumeCapacityNoClobber(st.key_names.items[name_base + i], @intCast(def_base + i));
    }
}

fn dupeDeps(e: *const BatchEntry) std.mem.Allocator.Error![]const []const u8 {
    const ds = try fbl.allocator.alloc([]const u8, e.deps.items.len);
    var done: usize = 0;
    errdefer {
        for (ds[0..done]) |d| fbl.allocator.free(d);
        fbl.allocator.free(ds);
    }
    for (e.deps.items, 0..) |d, i| {
        ds[i] = try fbl.allocator.dupe(u8, d);
        done += 1;
    }
    return ds;
}

var msg_buf: [256]u8 = undefined;

fn checkDef(name: []const u8, def: j.Janet) void {
    var buf: [256]u8 = undefined;
    const d = fbl.asStruct(def) orelse
        fbl.panicFmt(&buf, "fbl.scene/register!: scene :{s} def must be a table or struct", .{name});
    for ([_][*:0]const u8{ "preload", "create", "update", "destroy" }) |field| {
        const v = j.janet_get(j.janet_wrap_struct(d), j.janet_ckeywordv(field));
        const ok = j.janet_checktype(v, j.JANET_NIL) != 0 or
            j.janet_checktype(v, j.JANET_FUNCTION) != 0;
        if (!ok) {
            const fname = std.mem.span(field);
            fbl.panicFmt(&buf, "fbl.scene/register!: scene :{s} :{s} must be a function", .{ name, fname });
        }
    }
    const deps = j.janet_get(j.janet_wrap_struct(d), j.janet_ckeywordv("depends"));
    if (j.janet_checktype(deps, j.JANET_NIL) != 0) return;
    const is_seq = j.janet_checktype(deps, j.JANET_TUPLE) != 0 or
        j.janet_checktype(deps, j.JANET_ARRAY) != 0;
    if (!is_seq)
        fbl.panicFmt(&buf, "fbl.scene/register!: scene :{s} :depends must be an array of scene keys", .{name});
}

fn readDeps(entry: *BatchEntry, def: j.Janet) void {
    const deps = j.janet_get(def, j.janet_ckeywordv("depends"));
    if (j.janet_checktype(deps, j.JANET_NIL) != 0) return;
    const n = j.janet_length(deps);
    var i: i32 = 0;
    while (i < n) : (i += 1) {
        const item = j.janet_get(deps, j.janet_wrap_integer(i));
        const name = fbl.valueName(item) orelse
            j.janet_panic("fbl.scene/register!: :depends entries must be scene keys (keywords or symbols)");
        // Own the bytes: the batch defer frees them with the host
        // allocator, and janet keyword bytes are GC-managed.
        const dup = fbl.allocator.dupe(u8, name) catch
            j.janet_panic("fbl.scene/register!: out of memory");
        entry.deps.append(fbl.allocator, dup) catch
            j.janet_panic("fbl.scene/register!: out of memory");
    }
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
    st.pending = .{ .switch_to = k };
    return j.janet_wrap_nil();
}

fn cfunPush(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = registered orelse j.janet_panic("scene state not initialized");
    const k = resolveKeyOrPanic(st, argv[0], "push!");
    st.pending = .{ .push = k };
    return j.janet_wrap_nil();
}

fn cfunPop(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    _ = argc;
    _ = argv;
    const st = registered orelse j.janet_panic("scene state not initialized");
    if (st.active.items.len == 0)
        j.janet_panic("fbl.scene/pop!: no active scene");
    st.pending = .pop;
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
    _ = try engine.eval("(fbl.scene/register! {:bad {:update (fn [a] (error \"boom\"))}})");
    _ = try engine.eval("(fbl.scene/switch! :bad)");
    // The deferred switch boots the scene at the end of the first step;
    // the update error surfaces on the second.
    try engine.scene.step(1, 0.125);
    try std.testing.expectError(error.EvalFailed, engine.scene.step(2, 0.125));
    const alive = try engine.eval("(+ 40 2)");
    try std.testing.expectEqual(@as(i32, 42), j.janet_unwrap_integer(alive));
}

test "scene pop! on empty stack errors" {
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    try std.testing.expectError(error.EvalFailed, engine.eval("(fbl.scene/pop!)"));
}
