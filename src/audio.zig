const std = @import("std");

// Audio state behind fbl.audio/ (docs/protocol.md audio/). Handles and
// playback policy live in the engine; the host supplies the device and
// streaming hooks so the engine suite stays raylib-free.

pub const Listener = struct {
    pos: [3]f32 = .{ 0, 0, 0 },
    target: [3]f32 = .{ 0, 0, 1 },
    up: [3]f32 = .{ 0, 1, 0 },
};

pub const Spatial = struct {
    gain: f32,
    pan: f32,
};

pub const Playback = struct {
    volume: f32,
    pitch: f32,
    pan: f32,
};

pub const MusicProps = struct {
    playback: Playback,
    loop: bool,
};

pub const Hooks = struct {
    ctx: *anyopaque,
    load_sound: *const fn (ctx: *anyopaque, handle: u32, path: [:0]const u8) bool,
    load_music: *const fn (ctx: *anyopaque, handle: u32, path: [:0]const u8) bool,
    unload_sound: *const fn (ctx: *anyopaque, handle: u32) void,
    unload_music: *const fn (ctx: *anyopaque, handle: u32) void,
    play_sound: *const fn (ctx: *anyopaque, handle: u32) void,
    stop_sound: *const fn (ctx: *anyopaque, handle: u32) void,
    pause_sound: *const fn (ctx: *anyopaque, handle: u32) void,
    resume_sound: *const fn (ctx: *anyopaque, handle: u32) void,
    sound_playing: *const fn (ctx: *anyopaque, handle: u32) bool,
    set_sound: *const fn (ctx: *anyopaque, handle: u32, props: Playback) void,
    play_music: *const fn (ctx: *anyopaque, handle: u32) void,
    stop_music: *const fn (ctx: *anyopaque, handle: u32) void,
    pause_music: *const fn (ctx: *anyopaque, handle: u32) void,
    resume_music: *const fn (ctx: *anyopaque, handle: u32) void,
    music_playing: *const fn (ctx: *anyopaque, handle: u32) bool,
    set_music: *const fn (ctx: *anyopaque, handle: u32, props: MusicProps) void,
    update_music: *const fn (ctx: *anyopaque) void,
    seek_music: *const fn (ctx: *anyopaque, handle: u32, seconds: f32) void,
    music_time: *const fn (ctx: *anyopaque, handle: u32) [2]f32,
    set_master_volume: *const fn (ctx: *anyopaque, volume: f32) void,
    ready: *const fn (ctx: *anyopaque) bool,
};

pub const Kind = enum { sound, music };

pub const Entry = struct {
    id: u32,
    kind: Kind,
    volume: f32 = 1,
    pitch: f32 = 1,
    pan: f32 = 0,
    pos: ?[3]f32 = null,
    range: f32 = 20,
    loop: bool = true,
    active: bool = false,
    paused: bool = false,
};

pub const SoundChanges = struct {
    volume: ?f32 = null,
    pitch: ?f32 = null,
    pan: ?f32 = null,
    pos: ?[3]f32 = null,
    clear_pos: bool = false,
    range: ?f32 = null,
};

pub const MusicChanges = struct {
    volume: ?f32 = null,
    pitch: ?f32 = null,
    pan: ?f32 = null,
    loop: ?bool = null,
};

pub const LoadError = error{ AudioUnavailable, LoadFailed, OutOfMemory };
pub const OpError = error{ AudioUnavailable, UnknownHandle, InvalidKind, InvalidArg, OutOfMemory };

pub const State = struct {
    allocator: std.mem.Allocator,
    hooks: ?Hooks = null,
    entries: std.ArrayListUnmanaged(Entry) = .empty,
    next_handle: u32 = 1,
    listener: Listener = .{},
    master_volume: f32 = 1,

    pub fn init(allocator: std.mem.Allocator) State {
        return .{ .allocator = allocator };
    }

    pub fn setHooks(self: *State, hooks: Hooks) void {
        self.hooks = hooks;
    }

    pub fn setListener(self: *State, listener: Listener) void {
        self.listener = listener;
    }

    pub fn deinit(self: *State) void {
        if (self.hooks) |h| {
            for (self.entries.items) |e| switch (e.kind) {
                .sound => h.unload_sound(h.ctx, e.id),
                .music => h.unload_music(h.ctx, e.id),
            };
        }
        self.entries.deinit(self.allocator);
        self.* = undefined;
    }

    fn allocate(self: *State, kind: Kind, path: [:0]const u8) LoadError!u32 {
        const h = self.hooks orelse return error.AudioUnavailable;
        if (self.next_handle == std.math.maxInt(u32)) return error.OutOfMemory;
        self.entries.ensureUnusedCapacity(self.allocator, 1) catch return error.OutOfMemory;
        const handle = self.next_handle;
        const ok = switch (kind) {
            .sound => h.load_sound(h.ctx, handle, path),
            .music => h.load_music(h.ctx, handle, path),
        };
        if (!ok) return error.LoadFailed;
        self.entries.appendAssumeCapacity(.{ .id = handle, .kind = kind });
        self.next_handle += 1;
        return handle;
    }

    pub fn loadSound(self: *State, path: [:0]const u8) LoadError!u32 {
        return self.allocate(.sound, path);
    }

    pub fn loadMusic(self: *State, path: [:0]const u8) LoadError!u32 {
        return self.allocate(.music, path);
    }

    fn indexOf(self: *State, id: u32, kind: Kind) OpError!usize {
        for (self.entries.items, 0..) |e, i| {
            if (e.id != id) continue;
            if (e.kind != kind) return error.InvalidKind;
            return i;
        }
        return error.UnknownHandle;
    }

    pub fn unload(self: *State, id: u32) OpError!void {
        const h = self.hooks orelse return error.AudioUnavailable;
        const i = try self.indexOfAny(id);
        const e = self.entries.orderedRemove(i);
        switch (e.kind) {
            .sound => h.unload_sound(h.ctx, e.id),
            .music => h.unload_music(h.ctx, e.id),
        }
    }

    fn indexOfAny(self: *State, id: u32) OpError!usize {
        for (self.entries.items, 0..) |e, i| {
            if (e.id == id) return i;
        }
        return error.UnknownHandle;
    }

    fn sound(self: *State, id: u32) OpError!*Entry {
        return &self.entries.items[try self.indexOf(id, .sound)];
    }

    fn music(self: *State, id: u32) OpError!*Entry {
        return &self.entries.items[try self.indexOf(id, .music)];
    }

    fn playbackOf(e: Entry) Playback {
        return .{ .volume = e.volume, .pitch = e.pitch, .pan = e.pan };
    }

    fn soundPlayback(self: *State, e: Entry) Playback {
        if (e.pos) |pos| {
            const spatial = spatialize(self.listener, pos, e.range);
            return .{
                .volume = e.volume * spatial.gain,
                .pitch = e.pitch,
                .pan = spatial.pan,
            };
        }
        return playbackOf(e);
    }

    fn applySound(self: *State, e: Entry) void {
        const h = self.hooks orelse return;
        h.set_sound(h.ctx, e.id, self.soundPlayback(e));
    }

    fn applyMusic(self: *State, e: Entry) void {
        const h = self.hooks orelse return;
        h.set_music(h.ctx, e.id, .{ .playback = playbackOf(e), .loop = e.loop });
    }

    fn changeSound(e: *Entry, changes: SoundChanges) void {
        if (changes.volume) |v| e.volume = v;
        if (changes.pitch) |v| e.pitch = v;
        if (changes.pan) |v| e.pan = v;
        if (changes.pos) |v| e.pos = v;
        if (changes.clear_pos) e.pos = null;
        if (changes.range) |v| e.range = v;
    }

    pub fn setSound(self: *State, id: u32, changes: SoundChanges) OpError!void {
        const e = try self.sound(id);
        changeSound(e, changes);
        self.applySound(e.*);
    }

    pub fn playSound(self: *State, id: u32, changes: ?SoundChanges) OpError!void {
        const h = self.hooks orelse return error.AudioUnavailable;
        const e = try self.sound(id);
        if (changes) |c| changeSound(e, c);
        e.active = true;
        e.paused = false;
        self.applySound(e.*);
        h.play_sound(h.ctx, e.id);
    }

    pub fn stopSound(self: *State, id: u32) OpError!void {
        const h = self.hooks orelse return error.AudioUnavailable;
        const e = try self.sound(id);
        e.active = false;
        e.paused = false;
        h.stop_sound(h.ctx, e.id);
    }

    pub fn pauseSound(self: *State, id: u32) OpError!void {
        const h = self.hooks orelse return error.AudioUnavailable;
        const e = try self.sound(id);
        e.paused = true;
        h.pause_sound(h.ctx, e.id);
    }

    pub fn resumeSound(self: *State, id: u32) OpError!void {
        const h = self.hooks orelse return error.AudioUnavailable;
        const e = try self.sound(id);
        e.paused = false;
        h.resume_sound(h.ctx, e.id);
    }

    pub fn soundPlaying(self: *State, id: u32) OpError!bool {
        const h = self.hooks orelse return error.AudioUnavailable;
        const e = try self.sound(id);
        return h.sound_playing(h.ctx, e.id);
    }

    fn changeMusic(e: *Entry, changes: MusicChanges) void {
        if (changes.volume) |v| e.volume = v;
        if (changes.pitch) |v| e.pitch = v;
        if (changes.pan) |v| e.pan = v;
        if (changes.loop) |v| e.loop = v;
    }

    pub fn setMusic(self: *State, id: u32, changes: MusicChanges) OpError!void {
        const e = try self.music(id);
        changeMusic(e, changes);
        self.applyMusic(e.*);
    }

    pub fn playMusic(self: *State, id: u32) OpError!void {
        const h = self.hooks orelse return error.AudioUnavailable;
        const e = try self.music(id);
        self.applyMusic(e.*);
        h.play_music(h.ctx, e.id);
    }

    pub fn stopMusic(self: *State, id: u32) OpError!void {
        const h = self.hooks orelse return error.AudioUnavailable;
        const e = try self.music(id);
        h.stop_music(h.ctx, e.id);
    }

    pub fn pauseMusic(self: *State, id: u32) OpError!void {
        const h = self.hooks orelse return error.AudioUnavailable;
        const e = try self.music(id);
        h.pause_music(h.ctx, e.id);
    }

    pub fn resumeMusic(self: *State, id: u32) OpError!void {
        const h = self.hooks orelse return error.AudioUnavailable;
        const e = try self.music(id);
        h.resume_music(h.ctx, e.id);
    }

    pub fn musicPlaying(self: *State, id: u32) OpError!bool {
        const h = self.hooks orelse return error.AudioUnavailable;
        const e = try self.music(id);
        return h.music_playing(h.ctx, e.id);
    }

    pub fn seekMusic(self: *State, id: u32, seconds: f32) OpError!void {
        if (!(seconds >= 0) or !std.math.isFinite(seconds)) return error.InvalidArg;
        const h = self.hooks orelse return error.AudioUnavailable;
        const e = try self.music(id);
        h.seek_music(h.ctx, e.id, seconds);
    }

    pub fn musicTime(self: *State, id: u32) OpError![2]f32 {
        const h = self.hooks orelse return error.AudioUnavailable;
        const e = try self.music(id);
        return h.music_time(h.ctx, e.id);
    }

    pub fn setMasterVolume(self: *State, volume: f32) void {
        self.master_volume = volume;
        if (self.hooks) |h| h.set_master_volume(h.ctx, volume);
    }

    pub fn ready(self: *State) bool {
        const h = self.hooks orelse return false;
        return h.ready(h.ctx);
    }

    pub fn tick(self: *State) void {
        const h = self.hooks orelse return;
        for (self.entries.items) |*e| {
            if (e.kind != .sound or e.pos == null or !e.active or e.paused) continue;
            if (!h.sound_playing(h.ctx, e.id)) {
                e.active = false;
                continue;
            }
            h.set_sound(h.ctx, e.id, self.soundPlayback(e.*));
        }
        h.update_music(h.ctx);
    }
};

fn norm3(v: [3]f32) ?[3]f32 {
    const len = @sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);
    if (len < 1e-6) return null;
    return .{ v[0] / len, v[1] / len, v[2] / len };
}

fn cross(a: [3]f32, b: [3]f32) [3]f32 {
    return .{
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    };
}

fn dot(a: [3]f32, b: [3]f32) f32 {
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}

pub fn spatialize(listener: Listener, source: [3]f32, range: f32) Spatial {
    if (!(range > 0) or !std.math.isFinite(range)) return .{ .gain = 0, .pan = 0 };
    const delta = [3]f32{
        source[0] - listener.pos[0],
        source[1] - listener.pos[1],
        source[2] - listener.pos[2],
    };
    const dist = @sqrt(dot(delta, delta));
    const gain = std.math.clamp(1.0 - dist / range, 0.0, 1.0);
    if (dist < 1e-5) return .{ .gain = gain, .pan = 0 };

    const fwd = norm3(.{
        listener.target[0] - listener.pos[0],
        listener.target[1] - listener.pos[1],
        listener.target[2] - listener.pos[2],
    }) orelse [3]f32{ 0, 0, 1 };
    const right = norm3(cross(fwd, listener.up)) orelse [3]f32{ 1, 0, 0 };
    const pan = std.math.clamp(dot(delta, right) / dist, -1.0, 1.0);
    return .{ .gain = gain, .pan = pan };
}

// --- tests ---

const testing = std.testing;

test "spatialize pans on the listener right vector and fades linearly" {
    const l = Listener{ .pos = .{ 0, 0, 0 }, .target = .{ 0, 0, 1 }, .up = .{ 0, 1, 0 } };
    const right = spatialize(l, .{ -5, 0, 0 }, 20);
    try testing.expectApproxEqAbs(@as(f32, 1), right.pan, 0.0001);
    try testing.expectApproxEqAbs(@as(f32, 0.75), right.gain, 0.0001);

    const left = spatialize(l, .{ 5, 0, 0 }, 20);
    try testing.expectApproxEqAbs(@as(f32, -1), left.pan, 0.0001);

    const front = spatialize(l, .{ 0, 0, 10 }, 20);
    try testing.expectApproxEqAbs(@as(f32, 0), front.pan, 0.0001);
    try testing.expectApproxEqAbs(@as(f32, 0.5), front.gain, 0.0001);

    const far = spatialize(l, .{ 0, 0, 25 }, 20);
    try testing.expectEqual(@as(f32, 0), far.gain);

    const same = spatialize(l, .{ 0, 0, 0 }, 20);
    try testing.expectEqual(@as(f32, 1), same.gain);
    try testing.expectEqual(@as(f32, 0), same.pan);
}

pub const TestHooks = struct {
    loaded_sound: ?u32 = null,
    loaded_music: ?u32 = null,
    loaded_path: [64]u8 = undefined,
    loaded_path_len: usize = 0,
    unloaded: ?u32 = null,
    played: ?u32 = null,
    stopped: ?u32 = null,
    paused: ?u32 = null,
    resumed: ?u32 = null,
    playing: bool = false,
    last_sound: ?Playback = null,
    last_music: ?MusicProps = null,
    music_played: ?u32 = null,
    music_stopped: ?u32 = null,
    music_paused: ?u32 = null,
    music_resumed: ?u32 = null,
    music_seek: f32 = -1,
    music_playing: bool = false,
    update_music_calls: usize = 0,
    master: f32 = 1,
    device_ready: bool = true,

    pub fn hooks(self: *TestHooks) Hooks {
        return .{
            .ctx = @ptrCast(self),
            .load_sound = loadSound,
            .load_music = loadMusic,
            .unload_sound = unloadSound,
            .unload_music = unloadMusic,
            .play_sound = playSound,
            .stop_sound = stopSound,
            .pause_sound = pauseSound,
            .resume_sound = resumeSound,
            .sound_playing = soundPlaying,
            .set_sound = setSound,
            .play_music = playMusic,
            .stop_music = stopMusic,
            .pause_music = pauseMusic,
            .resume_music = resumeMusic,
            .music_playing = musicPlaying,
            .set_music = setMusic,
            .update_music = updateMusic,
            .seek_music = seekMusic,
            .music_time = musicTime,
            .set_master_volume = setMaster,
            .ready = ready,
        };
    }

    fn loadSound(ctx: *anyopaque, handle: u32, path: [:0]const u8) bool {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        if (std.mem.endsWith(u8, path, "fail.wav")) return false;
        self.loaded_sound = handle;
        const n = @min(path.len, self.loaded_path.len);
        @memcpy(self.loaded_path[0..n], path[0..n]);
        self.loaded_path_len = n;
        return true;
    }

    fn loadMusic(ctx: *anyopaque, handle: u32, path: [:0]const u8) bool {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        if (std.mem.endsWith(u8, path, "fail.wav")) return false;
        self.loaded_music = handle;
        return true;
    }

    fn unloadSound(ctx: *anyopaque, handle: u32) void {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        self.unloaded = handle;
    }

    fn unloadMusic(ctx: *anyopaque, handle: u32) void {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        self.unloaded = handle;
    }

    fn playSound(ctx: *anyopaque, handle: u32) void {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        self.played = handle;
        self.playing = true;
    }

    fn stopSound(ctx: *anyopaque, handle: u32) void {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        self.stopped = handle;
        self.playing = false;
    }

    fn pauseSound(ctx: *anyopaque, handle: u32) void {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        self.paused = handle;
        self.playing = false;
    }

    fn resumeSound(ctx: *anyopaque, handle: u32) void {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        self.resumed = handle;
        self.playing = true;
    }

    fn soundPlaying(ctx: *anyopaque, _: u32) bool {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        return self.playing;
    }

    fn setSound(ctx: *anyopaque, _: u32, props: Playback) void {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        self.last_sound = props;
    }

    fn playMusic(ctx: *anyopaque, handle: u32) void {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        self.music_played = handle;
        self.music_playing = true;
    }

    fn stopMusic(ctx: *anyopaque, handle: u32) void {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        self.music_stopped = handle;
        self.music_playing = false;
    }

    fn pauseMusic(ctx: *anyopaque, handle: u32) void {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        self.music_paused = handle;
        self.music_playing = false;
    }

    fn resumeMusic(ctx: *anyopaque, handle: u32) void {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        self.music_resumed = handle;
        self.music_playing = true;
    }

    fn musicPlaying(ctx: *anyopaque, _: u32) bool {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        return self.music_playing;
    }

    fn setMusic(ctx: *anyopaque, _: u32, props: MusicProps) void {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        self.last_music = props;
    }

    fn updateMusic(ctx: *anyopaque) void {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        self.update_music_calls += 1;
    }

    fn seekMusic(ctx: *anyopaque, _: u32, seconds: f32) void {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        self.music_seek = seconds;
    }

    fn musicTime(_: *anyopaque, _: u32) [2]f32 {
        return .{ 1.5, 8.0 };
    }

    fn setMaster(ctx: *anyopaque, volume: f32) void {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        self.master = volume;
    }

    fn ready(ctx: *anyopaque) bool {
        const self: *TestHooks = @ptrCast(@alignCast(ctx));
        return self.device_ready;
    }
};

test "audio state loads, plays positional sounds, and streams music" {
    var stub = TestHooks{};
    var st = State.init(testing.allocator);
    defer st.deinit();
    st.setHooks(stub.hooks());

    const sound = try st.loadSound("ping.wav");
    const music = try st.loadMusic("loop.wav");
    try testing.expectEqual(@as(u32, 1), sound);
    try testing.expectEqual(@as(u32, 2), music);
    try testing.expectError(error.LoadFailed, st.loadSound("fail.wav"));

    st.setListener(.{ .pos = .{ 0, 0, 0 }, .target = .{ 0, 0, 1 }, .up = .{ 0, 1, 0 } });
    try st.playSound(sound, .{ .pos = .{ 10, 0, 0 }, .range = 20, .volume = 0.5, .pitch = 2 });
    try testing.expectEqual(@as(?u32, sound), stub.played);
    const first = stub.last_sound.?;
    try testing.expectApproxEqAbs(@as(f32, -1), first.pan, 0.0001);
    try testing.expectApproxEqAbs(@as(f32, 0.25), first.volume, 0.0001);
    try testing.expectApproxEqAbs(@as(f32, 2), first.pitch, 0.0001);

    // Positional updates follow the listener while the sound plays.
    st.setListener(.{ .pos = .{ 0, 0, 0 }, .target = .{ 0, 0, 1 }, .up = .{ 0, 1, 0 } });
    try st.setSound(sound, .{ .pos = .{ -5, 0, 0 } });
    const second = stub.last_sound.?;
    try testing.expectApproxEqAbs(@as(f32, 1), second.pan, 0.0001);
    try testing.expectApproxEqAbs(@as(f32, 0.375), second.volume, 0.0001);
    st.tick();
    try testing.expectEqual(@as(usize, 1), stub.update_music_calls);

    // Stop clears active; a finished sound drops out of tick updates.
    stub.playing = true;
    try st.playSound(sound, null);
    stub.playing = false;
    st.tick();
    try testing.expect(!st.entries.items[0].active);
    _ = try st.soundPlaying(sound);

    // Music props and stream control.
    try st.setMusic(music, .{ .volume = 0.4, .loop = false });
    const mp = stub.last_music.?;
    try testing.expectApproxEqAbs(@as(f32, 0.4), mp.playback.volume, 0.0001);
    try testing.expect(!mp.loop);
    try st.playMusic(music);
    try testing.expectEqual(@as(?u32, music), stub.music_played);
    try testing.expect(try st.musicPlaying(music));
    try st.pauseMusic(music);
    try st.resumeMusic(music);
    try st.seekMusic(music, 2.5);
    try testing.expectApproxEqAbs(@as(f32, 2.5), stub.music_seek, 0.0001);
    const time = try st.musicTime(music);
    try testing.expectApproxEqAbs(@as(f32, 1.5), time[0], 0.0001);
    try testing.expectApproxEqAbs(@as(f32, 8.0), time[1], 0.0001);
    try st.stopMusic(music);
    try testing.expectEqual(@as(?u32, music), stub.music_stopped);

    try testing.expectError(error.InvalidKind, st.playSound(music, null));
    try testing.expectError(error.InvalidKind, st.playMusic(sound));
    try testing.expectError(error.UnknownHandle, st.unload(99));
    try st.unload(sound);
    try st.unload(music);
    try testing.expectEqual(@as(?u32, music), stub.unloaded);
    try testing.expectError(error.UnknownHandle, st.unload(music));

    st.setMasterVolume(0.25);
    try testing.expectApproxEqAbs(@as(f32, 0.25), stub.master, 0.0001);
    try testing.expect(st.ready());
    stub.device_ready = false;
    try testing.expect(!st.ready());
}

test "audio state rejects operations without host hooks" {
    var st = State.init(testing.allocator);
    defer st.deinit();
    try testing.expectError(error.AudioUnavailable, st.loadSound("ping.wav"));
    try testing.expectError(error.AudioUnavailable, st.loadMusic("loop.wav"));
    try testing.expectError(error.AudioUnavailable, st.playSound(1, null));
    try testing.expectError(error.AudioUnavailable, st.playMusic(1));
    try testing.expect(!st.ready());
    st.tick();
}
