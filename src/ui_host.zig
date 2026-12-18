const std = @import("std");
const rl = @import("raylib_h");
const eng = @import("engine");

// Raylib-side UI adapter behind the engine's fbl.render/fbl.draw font
// and texture hooks: owns Font/Texture2D objects and measures lines.

pub const UiHost = struct {
    fonts: std.AutoHashMapUnmanaged(u32, rl.Font) = .empty,
    textures: std.AutoHashMapUnmanaged(u32, rl.Texture2D) = .empty,

    fn alloc() std.mem.Allocator {
        return eng.fbl.allocator;
    }

    pub fn init() UiHost {
        return .{};
    }

    pub fn deinit(self: *UiHost) void {
        var fi = self.fonts.valueIterator();
        while (fi.next()) |font| rl.UnloadFont(font.*);
        var ti = self.textures.valueIterator();
        while (ti.next()) |texture| rl.UnloadTexture(texture.*);
        self.fonts.deinit(alloc());
        self.textures.deinit(alloc());
        self.* = undefined;
    }

    pub fn hooks(self: *UiHost) eng.ui.Hooks {
        return .{
            .ctx = @ptrCast(self),
            .load_font = loadFont,
            .unload_font = unloadFont,
            .load_texture = loadTexture,
            .unload_texture = unloadTexture,
            .measure = measure,
        };
    }

    fn selfOf(ctx: *anyopaque) *UiHost {
        return @ptrCast(@alignCast(ctx));
    }

    fn loadFont(ctx: *anyopaque, handle: u32, path: [:0]const u8, size: f32) bool {
        const self = selfOf(ctx);
        const font = rl.LoadFontEx(path.ptr, @intFromFloat(size), null, 0);
        if (!rl.IsFontValid(font)) return false;
        self.fonts.put(alloc(), handle, font) catch {
            rl.UnloadFont(font);
            return false;
        };
        return true;
    }

    fn unloadFont(ctx: *anyopaque, handle: u32) void {
        const self = selfOf(ctx);
        if (self.fonts.fetchRemove(handle)) |kv| rl.UnloadFont(kv.value);
    }

    fn loadTexture(ctx: *anyopaque, handle: u32, path: [:0]const u8, out_size: *[2]f32) bool {
        const self = selfOf(ctx);
        const texture = rl.LoadTexture(path.ptr);
        if (!rl.IsTextureValid(texture)) return false;
        self.textures.put(alloc(), handle, texture) catch {
            rl.UnloadTexture(texture);
            return false;
        };
        out_size.* = .{ @floatFromInt(texture.width), @floatFromInt(texture.height) };
        return true;
    }

    fn unloadTexture(ctx: *anyopaque, handle: u32) void {
        const self = selfOf(ctx);
        if (self.textures.fetchRemove(handle)) |kv| rl.UnloadTexture(kv.value);
    }

    fn measure(ctx: *anyopaque, font_handle: u32, text: []const u8, size: f32, spacing: f32) [2]f32 {
        const self = selfOf(ctx);
        const font = if (font_handle == 0)
            rl.GetFontDefault()
        else
            self.fonts.get(font_handle) orelse rl.GetFontDefault();
        var stack: [1024]u8 = undefined;
        if (text.len < stack.len) {
            @memcpy(stack[0..text.len], text);
            stack[text.len] = 0;
            const v = rl.MeasureTextEx(font, @ptrCast(&stack), size, spacing);
            return .{ v.x, v.y };
        }
        const buf = alloc().allocSentinel(u8, text.len, 0) catch return .{ 0, 0 };
        defer alloc().free(buf);
        @memcpy(buf[0..text.len], text);
        const v = rl.MeasureTextEx(font, buf.ptr, size, spacing);
        return .{ v.x, v.y };
    }
};
