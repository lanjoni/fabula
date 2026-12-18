const std = @import("std");
const rl = @import("raylib_h");
const eng = @import("engine");

// Raylib-side audio adapter behind the engine's fbl.audio hooks: owns
// Sound/Music objects, streams, and the master volume.

pub const AudioHost = struct {
    sounds: std.AutoHashMapUnmanaged(u32, rl.Sound) = .empty,
    musics: std.AutoHashMapUnmanaged(u32, rl.Music) = .empty,

    fn alloc() std.mem.Allocator {
        return eng.fbl.allocator;
    }

    pub fn init() AudioHost {
        return .{};
    }

    pub fn deinit(self: *AudioHost) void {
        var si = self.sounds.valueIterator();
        while (si.next()) |sound| rl.UnloadSound(sound.*);
        var mi = self.musics.valueIterator();
        while (mi.next()) |music| rl.UnloadMusicStream(music.*);
        self.sounds.deinit(alloc());
        self.musics.deinit(alloc());
        self.* = undefined;
    }

    pub fn hooks(self: *AudioHost) eng.audio.Hooks {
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
            .set_master_volume = setMasterVolume,
            .ready = ready,
        };
    }

    fn selfOf(ctx: *anyopaque) *AudioHost {
        return @ptrCast(@alignCast(ctx));
    }

    fn loadSound(ctx: *anyopaque, handle: u32, path: [:0]const u8) bool {
        const self = selfOf(ctx);
        const sound = rl.LoadSound(path.ptr);
        if (!rl.IsSoundValid(sound)) return false;
        self.sounds.put(alloc(), handle, sound) catch {
            rl.UnloadSound(sound);
            return false;
        };
        return true;
    }

    fn loadMusic(ctx: *anyopaque, handle: u32, path: [:0]const u8) bool {
        const self = selfOf(ctx);
        const music = rl.LoadMusicStream(path.ptr);
        if (!rl.IsMusicValid(music)) return false;
        self.musics.put(alloc(), handle, music) catch {
            rl.UnloadMusicStream(music);
            return false;
        };
        return true;
    }

    fn unloadSound(ctx: *anyopaque, handle: u32) void {
        const self = selfOf(ctx);
        if (self.sounds.fetchRemove(handle)) |kv| {
            rl.StopSound(kv.value);
            rl.UnloadSound(kv.value);
        }
    }

    fn unloadMusic(ctx: *anyopaque, handle: u32) void {
        const self = selfOf(ctx);
        if (self.musics.fetchRemove(handle)) |kv| {
            rl.StopMusicStream(kv.value);
            rl.UnloadMusicStream(kv.value);
        }
    }

    fn soundOf(self: *AudioHost, handle: u32) ?*rl.Sound {
        return self.sounds.getPtr(handle);
    }

    fn musicOf(self: *AudioHost, handle: u32) ?*rl.Music {
        return self.musics.getPtr(handle);
    }

    fn playSound(ctx: *anyopaque, handle: u32) void {
        if (selfOf(ctx).soundOf(handle)) |sound| rl.PlaySound(sound.*);
    }

    fn stopSound(ctx: *anyopaque, handle: u32) void {
        if (selfOf(ctx).soundOf(handle)) |sound| rl.StopSound(sound.*);
    }

    fn pauseSound(ctx: *anyopaque, handle: u32) void {
        if (selfOf(ctx).soundOf(handle)) |sound| rl.PauseSound(sound.*);
    }

    fn resumeSound(ctx: *anyopaque, handle: u32) void {
        if (selfOf(ctx).soundOf(handle)) |sound| rl.ResumeSound(sound.*);
    }

    fn soundPlaying(ctx: *anyopaque, handle: u32) bool {
        const sound = selfOf(ctx).soundOf(handle) orelse return false;
        return rl.IsSoundPlaying(sound.*);
    }

    fn setSound(ctx: *anyopaque, handle: u32, props: eng.audio.Playback) void {
        const sound = selfOf(ctx).soundOf(handle) orelse return;
        rl.SetSoundVolume(sound.*, props.volume);
        rl.SetSoundPitch(sound.*, props.pitch);
        rl.SetSoundPan(sound.*, props.pan);
    }

    fn playMusic(ctx: *anyopaque, handle: u32) void {
        if (selfOf(ctx).musicOf(handle)) |music| rl.PlayMusicStream(music.*);
    }

    fn stopMusic(ctx: *anyopaque, handle: u32) void {
        if (selfOf(ctx).musicOf(handle)) |music| rl.StopMusicStream(music.*);
    }

    fn pauseMusic(ctx: *anyopaque, handle: u32) void {
        if (selfOf(ctx).musicOf(handle)) |music| rl.PauseMusicStream(music.*);
    }

    fn resumeMusic(ctx: *anyopaque, handle: u32) void {
        if (selfOf(ctx).musicOf(handle)) |music| rl.ResumeMusicStream(music.*);
    }

    fn musicPlaying(ctx: *anyopaque, handle: u32) bool {
        const music = selfOf(ctx).musicOf(handle) orelse return false;
        return rl.IsMusicStreamPlaying(music.*);
    }

    fn setMusic(ctx: *anyopaque, handle: u32, props: eng.audio.MusicProps) void {
        const music = selfOf(ctx).musicOf(handle) orelse return;
        music.looping = props.loop;
        rl.SetMusicVolume(music.*, props.playback.volume);
        rl.SetMusicPitch(music.*, props.playback.pitch);
        rl.SetMusicPan(music.*, props.playback.pan);
    }

    fn updateMusic(ctx: *anyopaque) void {
        const self = selfOf(ctx);
        var it = self.musics.valueIterator();
        while (it.next()) |music| rl.UpdateMusicStream(music.*);
    }

    fn seekMusic(ctx: *anyopaque, handle: u32, seconds: f32) void {
        if (selfOf(ctx).musicOf(handle)) |music| rl.SeekMusicStream(music.*, seconds);
    }

    fn musicTime(ctx: *anyopaque, handle: u32) [2]f32 {
        const music = selfOf(ctx).musicOf(handle) orelse return .{ 0, 0 };
        return .{ rl.GetMusicTimePlayed(music.*), rl.GetMusicTimeLength(music.*) };
    }

    fn setMasterVolume(ctx: *anyopaque, volume: f32) void {
        _ = ctx;
        rl.SetMasterVolume(volume);
    }

    fn ready(ctx: *anyopaque) bool {
        _ = ctx;
        return rl.IsAudioDeviceReady();
    }
};
