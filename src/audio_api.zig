const std = @import("std");
const fbl = @import("fbl.zig");
const j = @import("janet_h.zig");
const audio = @import("audio.zig");

// The fbl.audio/ cfuns (docs/protocol.md audio/): sound and music
// handles, playback controls, positional mixing against the active
// camera, and stream management. The host owns the device and streams.

var registered: ?*audio.State = null;

pub fn register(env: [*c]j.JanetTable, s: *audio.State) fbl.Error!void {
    registered = s;
    const mod = try fbl.module(env, "audio");
    j.janet_def(mod, "load-sound!", j.janet_wrap_cfunction(&cfunLoadSound), "(fbl.audio/load-sound! path) -> handle\n\nLoad a sound file into memory and return a sound handle. Supports WAV, OGG, MP3 and QOA files. Release it with fbl.audio/unload!.");
    j.janet_def(mod, "load-music!", j.janet_wrap_cfunction(&cfunLoadMusic), "(fbl.audio/load-music! path) -> handle\n\nOpen a streaming music file and return a music handle. The engine refills the stream every frame while it plays. Release it with fbl.audio/unload!.");
    j.janet_def(mod, "unload!", j.janet_wrap_cfunction(&cfunUnload), "(fbl.audio/unload! handle)\n\nStop and release a sound or music handle.");
    j.janet_def(mod, "play-sound!", j.janet_wrap_cfunction(&cfunPlaySound), "(fbl.audio/play-sound! handle props?)\n\nStart a sound. Optional props update its playback settings first: :volume (default 1), :pitch (default 1), :pan -1..1, :pos [x y z] for positional playback against the active camera (false clears it), :range audible distance (default 20). Positional playback attenuates linearly to zero at :range and pans on the camera right vector.");
    j.janet_def(mod, "stop-sound!", j.janet_wrap_cfunction(&cfunStopSound), "(fbl.audio/stop-sound! handle)\n\nStop a sound and rewind it.");
    j.janet_def(mod, "pause-sound!", j.janet_wrap_cfunction(&cfunPauseSound), "(fbl.audio/pause-sound! handle)\n\nPause a sound without rewinding.");
    j.janet_def(mod, "resume-sound!", j.janet_wrap_cfunction(&cfunResumeSound), "(fbl.audio/resume-sound! handle)\n\nResume a paused sound.");
    j.janet_def(mod, "sound-playing?", j.janet_wrap_cfunction(&cfunSoundPlaying), "(fbl.audio/sound-playing? handle)\n\nTrue while a sound is playing (paused sounds count as not playing).");
    j.janet_def(mod, "set-sound!", j.janet_wrap_cfunction(&cfunSetSound), "(fbl.audio/set-sound! handle props)\n\nUpdate a sound's playback settings without starting it: :volume, :pitch, :pan, :pos (a [x y z] enables positional playback; false clears it), and :range.");
    j.janet_def(mod, "play-music!", j.janet_wrap_cfunction(&cfunPlayMusic), "(fbl.audio/play-music! handle)\n\nStart or restart a streaming music handle. Playback loops unless :loop is false.");
    j.janet_def(mod, "stop-music!", j.janet_wrap_cfunction(&cfunStopMusic), "(fbl.audio/stop-music! handle)\n\nStop a music stream and rewind it.");
    j.janet_def(mod, "pause-music!", j.janet_wrap_cfunction(&cfunPauseMusic), "(fbl.audio/pause-music! handle)\n\nPause a music stream.");
    j.janet_def(mod, "resume-music!", j.janet_wrap_cfunction(&cfunResumeMusic), "(fbl.audio/resume-music! handle)\n\nResume a paused music stream.");
    j.janet_def(mod, "music-playing?", j.janet_wrap_cfunction(&cfunMusicPlaying), "(fbl.audio/music-playing? handle)\n\nTrue while a music stream is playing.");
    j.janet_def(mod, "set-music!", j.janet_wrap_cfunction(&cfunSetMusic), "(fbl.audio/set-music! handle props)\n\nUpdate a music stream: :volume, :pitch, :pan, and :loop (boolean, default true).");
    j.janet_def(mod, "seek-music!", j.janet_wrap_cfunction(&cfunSeekMusic), "(fbl.audio/seek-music! handle seconds)\n\nSeek a music stream to a non-negative time in seconds.");
    j.janet_def(mod, "music-time", j.janet_wrap_cfunction(&cfunMusicTime), "(fbl.audio/music-time handle) -> {:played seconds :length seconds}\n\nCurrent playback time and total length of a music stream.");
    j.janet_def(mod, "set-master-volume!", j.janet_wrap_cfunction(&cfunSetMasterVolume), "(fbl.audio/set-master-volume! volume)\n\nSet the master volume from 0 to 1.");
    j.janet_def(mod, "master-volume", j.janet_wrap_cfunction(&cfunMasterVolume), "(fbl.audio/master-volume) -> n\n\nCurrent master volume.");
    j.janet_def(mod, "ready?", j.janet_wrap_cfunction(&cfunReady), "(fbl.audio/ready?)\n\nTrue when the audio device is initialized.");
    try fbl.merge(env, "audio");
}

pub fn clearRegistered(s: *audio.State) void {
    if (registered == s) registered = null;
}

var msg_buf: [256]u8 = undefined;

fn state() *audio.State {
    return registered orelse j.janet_panic("audio state not initialized");
}

fn cfunLoadSound(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = state();
    const path = pathOf(argv[0], "load-sound!");
    const handle = st.loadSound(path) catch |err| switch (err) {
        error.AudioUnavailable => j.janet_panic("fbl.audio/load-sound!: audio system unavailable"),
        error.LoadFailed => {
            const msg = std.mem.printSentinel(&msg_buf, "fbl.audio/load-sound!: cannot load {s}", .{path}, 0) catch
                "fbl.audio/load-sound!: cannot load file";
            j.janet_panic(msg.ptr);
        },
        error.OutOfMemory => j.janet_panic("fbl.audio/load-sound!: out of memory"),
    };
    return j.janet_wrap_integer(@intCast(handle));
}

fn cfunLoadMusic(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = state();
    const path = pathOf(argv[0], "load-music!");
    const handle = st.loadMusic(path) catch |err| switch (err) {
        error.AudioUnavailable => j.janet_panic("fbl.audio/load-music!: audio system unavailable"),
        error.LoadFailed => {
            const msg = std.mem.printSentinel(&msg_buf, "fbl.audio/load-music!: cannot load {s}", .{path}, 0) catch
                "fbl.audio/load-music!: cannot load file";
            j.janet_panic(msg.ptr);
        },
        error.OutOfMemory => j.janet_panic("fbl.audio/load-music!: out of memory"),
    };
    return j.janet_wrap_integer(@intCast(handle));
}

fn cfunUnload(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = state();
    const id = idOf(argv[0], "unload!");
    st.unload(id) catch |err| opFail(err, "unload!");
    return j.janet_wrap_nil();
}

fn cfunPlaySound(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    if (argc < 1 or argc > 2) j.janet_panic("fbl.audio/play-sound! expects a handle and optional props");
    const st = state();
    const id = idOf(argv[0], "play-sound!");
    var changes: ?audio.SoundChanges = null;
    if (argc == 2 and j.janet_checktype(argv[1], j.JANET_NIL) == 0) {
        if (!fbl.isMap(argv[1])) j.janet_panic("fbl.audio/play-sound!: props must be a table or struct");
        changes = soundChangesFrom(argv[1], "play-sound!");
    }
    st.playSound(id, changes) catch |err| opFail(err, "play-sound!");
    return j.janet_wrap_nil();
}

fn cfunSetSound(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const st = state();
    const id = idOf(argv[0], "set-sound!");
    if (!fbl.isMap(argv[1])) j.janet_panic("fbl.audio/set-sound!: props must be a table or struct");
    const changes = soundChangesFrom(argv[1], "set-sound!");
    st.setSound(id, changes) catch |err| opFail(err, "set-sound!");
    return j.janet_wrap_nil();
}

fn cfunSetMusic(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const st = state();
    const id = idOf(argv[0], "set-music!");
    if (!fbl.isMap(argv[1])) j.janet_panic("fbl.audio/set-music!: props must be a table or struct");
    const changes = musicChangesFrom(argv[1], "set-music!");
    st.setMusic(id, changes) catch |err| opFail(err, "set-music!");
    return j.janet_wrap_nil();
}

fn cfunSeekMusic(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 2);
    const st = state();
    const id = idOf(argv[0], "seek-music!");
    const seconds = numberValue(argv[1], "seek-music!", "seconds");
    if (!(seconds >= 0)) j.janet_panic("fbl.audio/seek-music!: seconds must be >= 0");
    st.seekMusic(id, seconds) catch |err| opFail(err, "seek-music!");
    return j.janet_wrap_nil();
}

fn cfunMusicTime(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = state();
    const id = idOf(argv[0], "music-time");
    const time = st.musicTime(id) catch |err| opFail(err, "music-time");
    const kv = j.janet_ckeywordv;
    const s = j.janet_struct_begin(2);
    j.janet_struct_put(s, kv("played"), j.janet_wrap_number(time[0]));
    j.janet_struct_put(s, kv("length"), j.janet_wrap_number(time[1]));
    return j.janet_wrap_struct(j.janet_struct_end(s));
}

fn cfunSetMasterVolume(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const st = state();
    const volume = numberValue(argv[0], "set-master-volume!", "volume");
    if (!(volume >= 0 and volume <= 1))
        j.janet_panic("fbl.audio/set-master-volume!: volume must be in 0..1");
    st.setMasterVolume(volume);
    return j.janet_wrap_nil();
}

fn cfunMasterVolume(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    _ = argc;
    _ = argv;
    return j.janet_wrap_number(state().master_volume);
}

fn cfunStopSound(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const id = idOf(argv[0], "stop-sound!");
    state().stopSound(id) catch |err| opFail(err, "stop-sound!");
    return j.janet_wrap_nil();
}

fn cfunPauseSound(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const id = idOf(argv[0], "pause-sound!");
    state().pauseSound(id) catch |err| opFail(err, "pause-sound!");
    return j.janet_wrap_nil();
}

fn cfunResumeSound(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const id = idOf(argv[0], "resume-sound!");
    state().resumeSound(id) catch |err| opFail(err, "resume-sound!");
    return j.janet_wrap_nil();
}

fn cfunSoundPlaying(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const id = idOf(argv[0], "sound-playing?");
    const playing = state().soundPlaying(id) catch |err| blk: {
        opFail(err, "sound-playing?");
        break :blk false;
    };
    return j.janet_wrap_boolean(@intFromBool(playing));
}

fn cfunPlayMusic(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const id = idOf(argv[0], "play-music!");
    state().playMusic(id) catch |err| opFail(err, "play-music!");
    return j.janet_wrap_nil();
}

fn cfunStopMusic(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const id = idOf(argv[0], "stop-music!");
    state().stopMusic(id) catch |err| opFail(err, "stop-music!");
    return j.janet_wrap_nil();
}

fn cfunPauseMusic(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const id = idOf(argv[0], "pause-music!");
    state().pauseMusic(id) catch |err| opFail(err, "pause-music!");
    return j.janet_wrap_nil();
}

fn cfunResumeMusic(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const id = idOf(argv[0], "resume-music!");
    state().resumeMusic(id) catch |err| opFail(err, "resume-music!");
    return j.janet_wrap_nil();
}

fn cfunMusicPlaying(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const id = idOf(argv[0], "music-playing?");
    const playing = state().musicPlaying(id) catch |err| blk: {
        opFail(err, "music-playing?");
        break :blk false;
    };
    return j.janet_wrap_boolean(@intFromBool(playing));
}

fn cfunReady(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    _ = argv;
    j.janet_fixarity(argc, 0);
    return j.janet_wrap_boolean(@intFromBool(state().ready()));
}

fn idOf(v: j.Janet, fname: []const u8) u32 {
    if (j.janet_checktype(v, j.JANET_NUMBER) == 0)
        fbl.panicFmt(&msg_buf, "fbl.audio/{s} expects a handle", .{fname});
    const n = j.janet_unwrap_number(v);
    if (!(n >= 1 and @floor(n) == n and n <= std.math.maxInt(u32)))
        fbl.panicFmt(&msg_buf, "fbl.audio/{s}: unknown handle", .{fname});
    return @intFromFloat(n);
}

fn opFail(err: audio.OpError, fname: []const u8) noreturn {
    switch (err) {
        error.AudioUnavailable => fbl.panicFmt(&msg_buf, "fbl.audio/{s}: audio system unavailable", .{fname}),
        error.UnknownHandle, error.InvalidKind => fbl.panicFmt(&msg_buf, "fbl.audio/{s}: unknown handle", .{fname}),
        error.InvalidArg => fbl.panicFmt(&msg_buf, "fbl.audio/{s}: invalid argument", .{fname}),
        error.OutOfMemory => fbl.panicFmt(&msg_buf, "fbl.audio/{s}: out of memory", .{fname}),
    }
}

fn pathOf(v: j.Janet, fname: []const u8) [:0]const u8 {
    if (j.janet_checktype(v, j.JANET_STRING) == 0 and j.janet_checktype(v, j.JANET_SYMBOL) == 0)
        fbl.panicFmt(&msg_buf, "fbl.audio/{s}: expected an asset path", .{fname});
    const path = j.janet_getstring(&v, 0);
    const bytes = path[0..@intCast(j.janet_string_head(path).*.length)];
    if (bytes.len == 0 or std.mem.indexOfScalar(u8, bytes, 0) != null)
        fbl.panicFmt(&msg_buf, "fbl.audio/{s}: expected a nonempty asset path", .{fname});
    return path[0..bytes.len :0];
}

fn numberValue(v: j.Janet, fname: []const u8, what: []const u8) f32 {
    if (j.janet_checktype(v, j.JANET_NUMBER) == 0)
        fbl.panicFmt(&msg_buf, "fbl.audio/{s}: :{s} must be a number", .{ fname, what });
    const n: f32 = @floatCast(j.janet_unwrap_number(v));
    if (!std.math.isFinite(n))
        fbl.panicFmt(&msg_buf, "fbl.audio/{s}: :{s} must be finite", .{ fname, what });
    return n;
}

fn readVec3(v: j.Janet, fname: []const u8, what: []const u8) [3]f32 {
    const is_seq = j.janet_checktype(v, j.JANET_TUPLE) != 0 or j.janet_checktype(v, j.JANET_ARRAY) != 0;
    if (!is_seq or j.janet_length(v) != 3)
        fbl.panicFmt(&msg_buf, "fbl.audio/{s}: :{s} must be [x y z]", .{ fname, what });
    var out: [3]f32 = undefined;
    for (0..3) |i| {
        const item = j.janet_get(v, j.janet_wrap_integer(@intCast(i)));
        if (j.janet_checktype(item, j.JANET_NUMBER) == 0)
            fbl.panicFmt(&msg_buf, "fbl.audio/{s}: :{s} entries must be numbers", .{ fname, what });
        const n: f32 = @floatCast(j.janet_unwrap_number(item));
        if (!std.math.isFinite(n))
            fbl.panicFmt(&msg_buf, "fbl.audio/{s}: :{s} entries must be finite", .{ fname, what });
        out[i] = n;
    }
    return out;
}

fn hasKey(map: j.Janet, key: j.Janet) bool {
    var k = j.janet_wrap_nil();
    while (true) {
        k = j.janet_next(map, k);
        if (j.janet_checktype(k, j.JANET_NIL) != 0) return false;
        if (j.janet_equals(k, key) != 0) return true;
    }
}

fn soundChangesFrom(props: j.Janet, fname: []const u8) audio.SoundChanges {
    var changes = audio.SoundChanges{};
    const kvol = j.janet_ckeywordv("volume");
    const vv = j.janet_get(props, kvol);
    if (j.janet_checktype(vv, j.JANET_NIL) == 0) {
        const n = numberValue(vv, fname, "volume");
        if (!(n >= 0)) fbl.panicFmt(&msg_buf, "fbl.audio/{s}: :volume must be >= 0", .{fname});
        changes.volume = n;
    }
    const kpitch = j.janet_ckeywordv("pitch");
    const pv = j.janet_get(props, kpitch);
    if (j.janet_checktype(pv, j.JANET_NIL) == 0) {
        const n = numberValue(pv, fname, "pitch");
        if (!(n > 0)) fbl.panicFmt(&msg_buf, "fbl.audio/{s}: :pitch must be > 0", .{fname});
        changes.pitch = n;
    }
    const kpan = j.janet_ckeywordv("pan");
    const pv2 = j.janet_get(props, kpan);
    if (j.janet_checktype(pv2, j.JANET_NIL) == 0) {
        const n = numberValue(pv2, fname, "pan");
        if (!(n >= -1 and n <= 1)) fbl.panicFmt(&msg_buf, "fbl.audio/{s}: :pan must be in -1..1", .{fname});
        changes.pan = n;
    }
    const krange = j.janet_ckeywordv("range");
    const rv = j.janet_get(props, krange);
    if (j.janet_checktype(rv, j.JANET_NIL) == 0) {
        const n = numberValue(rv, fname, "range");
        if (!(n > 0)) fbl.panicFmt(&msg_buf, "fbl.audio/{s}: :range must be > 0", .{fname});
        changes.range = n;
    }
    const kpos = j.janet_ckeywordv("pos");
    if (hasKey(props, kpos)) {
        const pos = j.janet_get(props, kpos);
        if (j.janet_checktype(pos, j.JANET_NIL) != 0 or
            (j.janet_checktype(pos, j.JANET_BOOLEAN) != 0 and j.janet_truthy(pos) == 0))
        {
            changes.clear_pos = true;
        } else {
            changes.pos = readVec3(pos, fname, "pos");
        }
    }
    return changes;
}

fn musicChangesFrom(props: j.Janet, fname: []const u8) audio.MusicChanges {
    var changes = audio.MusicChanges{};
    const kvol = j.janet_ckeywordv("volume");
    const vv = j.janet_get(props, kvol);
    if (j.janet_checktype(vv, j.JANET_NIL) == 0) {
        const n = numberValue(vv, fname, "volume");
        if (!(n >= 0)) fbl.panicFmt(&msg_buf, "fbl.audio/{s}: :volume must be >= 0", .{fname});
        changes.volume = n;
    }
    const kpitch = j.janet_ckeywordv("pitch");
    const pv = j.janet_get(props, kpitch);
    if (j.janet_checktype(pv, j.JANET_NIL) == 0) {
        const n = numberValue(pv, fname, "pitch");
        if (!(n > 0)) fbl.panicFmt(&msg_buf, "fbl.audio/{s}: :pitch must be > 0", .{fname});
        changes.pitch = n;
    }
    const kpan = j.janet_ckeywordv("pan");
    const pv2 = j.janet_get(props, kpan);
    if (j.janet_checktype(pv2, j.JANET_NIL) == 0) {
        const n = numberValue(pv2, fname, "pan");
        if (!(n >= -1 and n <= 1)) fbl.panicFmt(&msg_buf, "fbl.audio/{s}: :pan must be in -1..1", .{fname});
        changes.pan = n;
    }
    const kloop = j.janet_ckeywordv("loop");
    const lv = j.janet_get(props, kloop);
    if (j.janet_checktype(lv, j.JANET_NIL) == 0) {
        if (j.janet_checktype(lv, j.JANET_BOOLEAN) == 0)
            fbl.panicFmt(&msg_buf, "fbl.audio/{s}: :loop must be a boolean", .{fname});
        changes.loop = j.janet_truthy(lv) != 0;
    }
    return changes;
}

// --- tests ---

const testing = std.testing;

test "audio cfuns expose handles, props, positional playback, and music streaming" {
    var stub = audio.TestHooks{};
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    engine.audio.setHooks(stub.hooks());

    try testing.expect(try engine.evalBoolean("(fbl.audio/ready?)"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.audio/load-sound! :bad)"));

    const s = try engine.eval("(fbl.audio/load-sound! \"examples/audio-demo/assets/ping.wav\")");
    try testing.expectEqual(@as(c_int, 1), j.janet_unwrap_integer(s));
    const m = try engine.eval("(fbl.audio/load-music! \"examples/audio-demo/assets/loop.wav\")");
    try testing.expectEqual(@as(c_int, 2), j.janet_unwrap_integer(m));
    try testing.expectEqualStrings("examples/audio-demo/assets/ping.wav", stub.loaded_path[0..stub.loaded_path_len]);
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.audio/load-sound! \"fail.wav\")"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.audio/load-music! \"fail.wav\")"));

    // The listener comes from the active camera at frame start: facing +Z
    // with up +Y, screen-right is -X.
    engine.cam.pos = .{ 0, 0, 0 };
    engine.cam.target = .{ 0, 0, 1 };
    engine.cam.up = .{ 0, 1, 0 };
    try engine.runFrame(1.0 / 60.0);
    _ = try engine.eval("(fbl.audio/play-sound! 1 {:pos [10 0 0] :range 20 :volume 0.5 :pitch 2})");
    try testing.expectEqual(@as(?u32, 1), stub.played);
    var pb = stub.last_sound.?;
    try testing.expectApproxEqAbs(@as(f32, -1), pb.pan, 0.0001);
    try testing.expectApproxEqAbs(@as(f32, 0.25), pb.volume, 0.0001);
    try testing.expectApproxEqAbs(@as(f32, 2), pb.pitch, 0.0001);

    // Moving the listener updates the positional mix on the next frame.
    engine.cam.pos = .{ 0, 0, 0 };
    engine.cam.target = .{ 0, 0, -1 };
    try engine.runFrame(1.0 / 60.0);
    pb = stub.last_sound.?;
    try testing.expectApproxEqAbs(@as(f32, 1), pb.pan, 0.0001);
    try testing.expectApproxEqAbs(@as(f32, 0.25), pb.volume, 0.0001);

    _ = try engine.eval("(fbl.audio/set-sound! 1 {:pos false :pan 0.25})");
    try testing.expectApproxEqAbs(@as(f32, 0.25), stub.last_sound.?.pan, 0.0001);
    try testing.expectApproxEqAbs(@as(f32, 0.5), stub.last_sound.?.volume, 0.0001);
    _ = try engine.eval("(fbl.audio/stop-sound! 1)");
    try testing.expectEqual(@as(?u32, 1), stub.stopped);
    try testing.expect(try engine.evalBoolean("(not (fbl.audio/sound-playing? 1))"));

    // Music stream control, times, and per-frame refill.
    _ = try engine.eval("(fbl.audio/set-music! 2 {:volume 0.4 :pitch 1.5 :pan -0.5 :loop false})");
    const mp = stub.last_music.?;
    try testing.expectApproxEqAbs(@as(f32, 0.4), mp.playback.volume, 0.0001);
    try testing.expect(!mp.loop);
    _ = try engine.eval("(fbl.audio/play-music! 2)");
    try testing.expectEqual(@as(?u32, 2), stub.music_played);
    try testing.expect(try engine.evalBoolean("(fbl.audio/music-playing? 2)"));
    _ = try engine.eval("(fbl.audio/seek-music! 2 2.5)");
    try testing.expectApproxEqAbs(@as(f32, 2.5), stub.music_seek, 0.0001);
    const time = try engine.eval("(fbl.audio/music-time 2)");
    try testing.expectApproxEqAbs(@as(f64, 1.5), j.janet_unwrap_number(j.janet_get(time, j.janet_ckeywordv("played"))), 0.0001);
    try testing.expectApproxEqAbs(@as(f64, 8.0), j.janet_unwrap_number(j.janet_get(time, j.janet_ckeywordv("length"))), 0.0001);
    const before = stub.update_music_calls;
    try engine.runFrame(1.0 / 60.0);
    try testing.expect(stub.update_music_calls > before);
    _ = try engine.eval("(fbl.audio/set-master-volume! 0.25)");
    try testing.expectApproxEqAbs(@as(f32, 0.25), stub.master, 0.0001);
    try testing.expect(try engine.evalBoolean("(= 0.25 (fbl.audio/master-volume))"));

    // Wrong handle kind and invalid props fail cleanly.
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.audio/play-sound! 2)"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.audio/play-music! 1)"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.audio/play-sound! 1 {:pan 2})"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.audio/play-sound! 1 {:pitch 0})"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.audio/play-sound! 1 {:pos [1 2]})"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.audio/set-master-volume! 2)"));
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.audio/unload! 99)"));

    _ = try engine.eval("(fbl.audio/unload! 1)");
    _ = try engine.eval("(fbl.audio/unload! 2)");
    try testing.expectError(error.EvalFailed, engine.eval("(fbl.audio/unload! 1)"));
}

test "audio-demo script drives the audio cfuns through injected input" {
    var stub = audio.TestHooks{};
    const engine = try @import("engine.zig").Engine.boot(.{});
    defer engine.shutdown();
    engine.audio.setHooks(stub.hooks());

    _ = try engine.evalFile("examples/audio-demo/scripts/main.janet");
    try engine.runFrame(1.0 / 60.0);
    try testing.expect(engine.audio.entries.items.len == 2);
    try testing.expect(stub.music_played != null);

    engine.input.poll(.{ .keys = &.{69} });
    try engine.runFrame(1.0 / 60.0);
    try testing.expect(stub.played != null);
    engine.input.poll(.{ .keys = &.{} });
    try engine.runFrame(1.0 / 60.0);

    _ = try engine.eval("(fbl.scene/pop!)");
    try engine.runFrame(1.0 / 60.0);
    try testing.expectEqual(@as(usize, 0), engine.audio.entries.items.len);
}
