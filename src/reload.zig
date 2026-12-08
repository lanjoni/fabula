// Hot-reload (roadmap Phase 4 step 8): fbl.game/reload! plus an mtime
// watch over the engine-loaded scripts (docs/protocol.md game/,
// docs/scripting.md). A reload drops the game script modules from
// Janet's module cache (keys are the canonical script paths under the
// scripts root; only those entries move, the fbl/<ns> stubs and any
// system module stay cached), tears the scene graph down (active
// scenes run :destroy, then registration clears so the re-evaluated
// main re-registers with the new definitions), and re-evaluates the
// engine-loaded main in the same environment. Entities come back
// through the re-created scenes (:create); top-level defs from other
// sources and engine states survive.
//
// Applied at the START of the next frame (same netrepl poll shape), so
// a reload! call from a script update never re-enters mid-frame.
//
// The watcher is dev-bundle tooling and never ships: native rides
// features.netrepl (the -Dnetrepl=false game-release switch strips it
// with the server); web dev bundles keep it on because the JS-side
// poller in the web shell feeds its stat watch (see scripts/wasm).
// The reload! cfun itself is a tiny Janet eval and stays everywhere.
const std = @import("std");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");
const eng = @import("engine.zig");

// Test override: the engine suite sets poll_every=1 on the state.
pub const default_poll_every: u32 = 30;

var registered: ?*State = null;

// Binds even without a scripts root (reload! then panics at call
// time), so the editor stubs advertise the surface uniformly.
pub fn register(env: [*c]j.JanetTable, s: ?*State) fbl.Error!void {
    registered = s;
    const mod = try fbl.module(env, "game");
    j.janet_def(
        mod,
        "reload!",
        j.janet_wrap_cfunction(&cfunReload),
        "(fbl.game/reload!)\n\nSchedule a hot reload, applied at the start of the next frame: game script modules are dropped from Janet's module cache, active scenes run :destroy and registration clears, then the engine-loaded main re-evaluates in the same environment (re-definitions replace). Dev builds also reload automatically when an engine-loaded script file changes (native: mtime watch; web: the shell poller feeds the virtual FS).",
    );
    try fbl.merge(env, "game");
}

pub fn clearRegistered(s: *State) void {
    if (registered == s) registered = null;
}

const Watch = struct {
    // NUL-terminated for the stat seam below.
    path: [:0]u8,
    mtime: i64,
};

pub const State = struct {
    allocator: std.mem.Allocator,
    // Module-cache drop prefix (script paths start with this).
    scripts_root: []const u8,
    // What a reload re-evaluates.
    main_path: []const u8,
    pending: bool = false,
    poll_every: u32 = default_poll_every,
    frame_count: u32 = 0,
    // Watcher state (native only): main + module-cache entries under
    // the scripts root, rebuilt after every reload.
    watch_built: bool = false,
    watched: std.ArrayListUnmanaged(Watch) = .empty,
    // Last reload failure, for the harness's sticky on-screen hint.
    // Sticky until the next applied reload succeeds: while broken there
    // are NO failing frames afterwards (no active scene), so a
    // one-frame hint would vanish leaving a blank window.
    fail_msg: [512]u8 = undefined,
    fail_len: usize = 0,

    pub fn init(
        self: *State,
        allocator: std.mem.Allocator,
        scripts_root: []const u8,
        main_path: []const u8,
    ) fbl.Error!void {
        self.* = .{
            .allocator = allocator,
            .scripts_root = try allocator.dupe(u8, scripts_root),
            .main_path = try allocator.dupe(u8, main_path),
        };
    }

    pub fn deinit(self: *State) void {
        self.clearWatch();
        self.watched.deinit(self.allocator);
        self.allocator.free(self.scripts_root);
        self.allocator.free(self.main_path);
        self.* = undefined;
    }

    // Per-frame, before the game hook: the mtime watch (every
    // poll_every frames) sets pending, and any pending reload applies.
    pub fn tick(self: *State, e: eng.Engine) eng.Error!void {
        if (comptime watcherOn()) {
            self.frame_count += 1;
            if (self.frame_count % self.poll_every == 0) {
                if (!self.watch_built) self.buildWatchList(e) catch |err| {
                    self.watch_built = false;
                    return err;
                };
                if (self.watch_built) self.pollWatch();
            }
        }
        if (self.pending) {
            self.pending = false;
            self.fail_len = 0;
            self.run(e) catch |err| {
                self.rememberFail();
                return err;
            };
        }
    }

    // Copies the engine's last-captured eval error for the on-screen
    // hint; engine.lastError is empty when the failure happened
    // outside an eval (scene callback), so fall back to a plain line.
    fn rememberFail(self: *State) void {
        if (eng.lastError()) |msg| {
            const n = @min(msg.len, self.fail_msg.len);
            @memcpy(self.fail_msg[0..n], msg[0..n]);
            self.fail_len = n;
        } else {
            const fallback = "reload failed (details on console)";
            @memcpy(self.fail_msg[0..fallback.len], fallback);
            self.fail_len = fallback.len;
        }
    }

    // Non-null while the last applied reload failed (the harness draws
    // it on screen); null again after a successful reload.
    pub fn failMsg(self: *const State) ?[]const u8 {
        return if (self.fail_len == 0) null else self.fail_msg[0..self.fail_len];
    }

    fn run(self: *State, e: eng.Engine) eng.Error!void {
        // Drop the game modules from the module cache so re-import
        // re-evaluates the file: the cache keys are the canonical
        // (root-relative) script paths, matched by root prefix.
        var buf: [1100]u8 = undefined;
        const clear = std.fmt.bufPrintZ(
            &buf,
            "(each k (keys module/cache) (when (string/has-prefix? \"{s}/\" k) (put module/cache k nil)))",
            .{self.scripts_root},
        ) catch return error.OutOfMemory;
        _ = try e.eval(clear);

        // Scenes rebind through a fresh register!: active scenes run
        // :destroy and the whole registration graph clears, so main's
        // re-evaluated registration map commits the new definitions.
        try e.scene.reset();

        _ = try e.evalFile(self.main_path);
        fbl.logLine("fabula: hot reload applied\n");
        if (comptime watcherOn()) {
            // New imports are part of the watched set from now on.
            self.watch_built = false;
            self.buildWatchList(e) catch {
                self.watch_built = false;
            };
        }
    }

    fn clearWatch(self: *State) void {
        for (self.watched.items) |w| self.allocator.free(w.path);
        self.watched.clearRetainingCapacity();
    }

    // main + every script-root module in the cache, with fresh mtimes.
    fn buildWatchList(self: *State, e: eng.Engine) eng.Error!void {
        var buf: [1100]u8 = undefined;
        const list = std.fmt.bufPrintZ(
            &buf,
            "(do (def out @[]) (each k (keys module/cache) (when (string/has-prefix? \"{s}/\" k) (array/push out k))) out)",
            .{self.scripts_root},
        ) catch return error.OutOfMemory;
        const arr = try e.eval(list);
        if (j.janet_checktype(arr, j.JANET_ARRAY) == 0) return error.EvalFailed;

        self.clearWatch();

        // main.janet is not a require (the host dostrings it), so it
        // never sits in the cache; add it by hand.
        const main_path0 = self.allocator.dupeZ(u8, self.main_path) catch return error.OutOfMemory;
        self.watched.append(self.allocator, .{ .path = main_path0, .mtime = 0 }) catch {
            self.allocator.free(main_path0);
            return error.OutOfMemory;
        };

        const n = @as(usize, @intCast(j.janet_length(arr)));
        var i: usize = 0;
        var oom = false;
        while (i < n and !oom) : (i += 1) {
            const v = j.janet_getindex(arr, @intCast(i));
            const path_v = j.janet_unwrap_string(v);
            const head = j.janet_string_head(path_v);
            const owned = self.allocator.dupeZ(u8, path_v[0..@intCast(head.*.length)]) catch {
                oom = true;
                continue;
            };
            self.watched.append(self.allocator, .{ .path = owned, .mtime = 0 }) catch {
                self.allocator.free(owned);
                oom = true;
            };
        }
        if (oom) {
            self.clearWatch();
            return error.OutOfMemory;
        }
        // Stat once before the first comparison run: the list is
        // baseline now, not a trigger set.
        for (self.watched.items) |*w| w.mtime = statMtime(w.path) orelse 0;
        self.watch_built = true;
    }

    fn pollWatch(self: *State) void {
        for (self.watched.items) |*w| {
            const now = statMtime(w.path) orelse 0;
            if (now == w.mtime) continue;
            // Missing/deleted files park at 0 so a later reappearance
            // still triggers; a same-frame multi-file edit reloads once.
            w.mtime = now;
            self.pending = true;
        }
    }
};

fn cfunReload(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    _ = argc;
    _ = argv;
    const st = registered orelse
        j.janet_panic("fbl.game/reload!: no script root configured (host passed none)");
    st.pending = true;
    return j.janet_wrap_nil();
}

// The watcher is dev-bundle tooling: native rides features.netrepl
// (the -Dnetrepl=false game-release switch strips it with the server);
// web dev bundles keep it on — a JS-side poller in the web shell
// re-fetches changed scripts into the virtual FS and the stat watch
// reloads (Phase 4 step 9's web shape: save a script, the running
// wasm re-evaluates it).
fn watcherOn() bool {
    const features = @import("features");
    return if (@import("builtin").cpu.arch.isWasm()) true else features.netrepl;
}

// File mtime through the libc seam, like fbl.readFile's (std.Io
// needs an io instance the engine does not carry). Only st_mtim is
// read; two layouts comptime-switched by platform (both probed with
// offsetof, not derived by hand):
// - native: glibc x86_64/aarch64 struct stat (bits/stat.h, 64-bit
//   fields)
// - wasm: Emscripten/musl struct stat, sizeof 96 (dev 0, mode 4,
//   nlink 8, uid 12, gid 16, rdev 20, size 24, blksize 32, blocks 36,
//   atim 40, mtim 56, ctim 72, ino 88)
// Referenced solely under watcherOn; -Dnetrepl=false native builds
// never analyze it.
const GlibcStat = extern struct {
    dev: u64,
    ino: u64,
    nlink: u64,
    mode: u32,
    uid: u32,
    gid: u32,
    pad0: u32,
    rdev: u64,
    size: i64,
    blksize: i64,
    blocks: i64,
    atim: i64,
    atim_ns: i64,
    mtim: i64,
    mtim_ns: i64,
    reserved: [4]i64,
};

const WasmStat = extern struct {
    dev: u32,
    mode: u32,
    nlink: u32,
    uid: u32,
    gid: u32,
    rdev: u32,
    size: i64,
    blksize: i32,
    blocks: i32,
    atim_sec: i64,
    atim_nsec: i32,
    mtim_sec: i64,
    mtim_nsec: i32,
    ctim_sec: i64,
    ctim_nsec: i32,
    ino: u64,
};

// One `stat` symbol for both libc variants (emcc's musl provides it
// over the virtual FS, same as fopen in fbl.readFile).
extern fn stat(path: [*:0]const u8, buf: *if (@import("builtin").cpu.arch.isWasm()) WasmStat else GlibcStat) c_int;

const StatBuf = if (@import("builtin").cpu.arch.isWasm()) WasmStat else GlibcStat;

fn statMtime(path: [*:0]const u8) ?i64 {
    var st: StatBuf = std.mem.zeroes(StatBuf);
    if (stat(path, &st) != 0) return null;
    if (@import("builtin").cpu.arch.isWasm()) {
        const w: *const WasmStat = @ptrCast(&st);
        return w.mtim_sec *% 1_000_000_000 +% w.mtim_nsec;
    }
    const g: *const GlibcStat = @ptrCast(&st);
    return g.mtim *% 1_000_000_000 +% g.mtim_ns;
}

test "statMtime reads the fixture" {
    if (!watcherOn()) return; // wasm/game-release builds strip the seam
    const fixture = "assets/test/reload/scripts/dep.janet";
    var path: [64]u8 = undefined;
    const z = std.fmt.bufPrintZ(&path, "{s}", .{fixture}) catch unreachable;
    const t0 = statMtime(z.ptr) orelse return error.TestUnexpectedResult;
    try std.testing.expect(t0 > 0);
}
