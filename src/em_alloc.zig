// Emscripten's dlmalloc owns the wasm linear-memory heap; a Zig
// page_allocator side-tracks it via memory.grow and corrupts views
// (bufferData "srcOffset + length too large" mid-upload on web), so
// wasm example apps allocate through malloc. Native builds get malloc
// via libc. Not for engine core: engine code owns its allocations.
const std = @import("std");

extern fn malloc(size: usize) ?*anyopaque;
extern fn realloc(ptr: ?*anyopaque, size: usize) ?*anyopaque;
extern fn free(ptr: ?*anyopaque) void;

const vtable: std.mem.Allocator.VTable = .{
    .alloc = emAlloc,
    .resize = emResize,
    .remap = emRemap,
    .free = emFree,
};

pub const allocator: std.mem.Allocator = .{ .ptr = undefined, .vtable = &vtable };

fn emAlloc(_: *anyopaque, len: usize, alignment: std.mem.Alignment, _: usize) ?[*]u8 {
    // malloc guarantees max_align_t; every alignment used here is smaller.
    if (alignment.toByteUnits() > 16) return null;
    return @ptrCast(malloc(@max(len, 1)) orelse return null);
}

fn emResize(_: *anyopaque, memory: []u8, _: std.mem.Alignment, new_len: usize, _: usize) bool {
    if (new_len <= memory.len) return true;
    // No malloc_usable_size on wasm; realloc via remap handles growth.
    return false;
}

fn emRemap(_: *anyopaque, memory: []u8, alignment: std.mem.Alignment, new_len: usize, _: usize) ?[*]u8 {
    if (alignment.toByteUnits() > 16) return null;
    return @ptrCast(realloc(memory.ptr, @max(new_len, 1)) orelse return null);
}

fn emFree(_: *anyopaque, memory: []u8, _: std.mem.Alignment, _: usize) void {
    free(memory.ptr);
}
