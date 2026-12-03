// Emscripten's dlmalloc owns the wasm linear-memory heap; a Zig
// page_allocator side-tracks it via memory.grow and corrupts views
// (bufferData "srcOffset + length too large" mid-upload on web), so
// wasm example apps allocate through malloc. Native builds get malloc
// via libc. Not for engine core: engine code owns its allocations.
//
// Alignment: dlmalloc's malloc/realloc only guarantee 8 bytes, but the
// engine (zphysics rvec_align) demands 16 — every allocation therefore
// goes through posix_memalign(16) (zphysicsRealloc's aligned slices
// panic on @alignCast in safe builds otherwise; glibc malloc masked
// this on native). Growth never relocates in place: realloc's result
// alignment is unguaranteed, so remap declines and the caller copies.
const std = @import("std");

extern fn posix_memalign(memptr: *?*anyopaque, alignment: usize, size: usize) c_int;
extern fn free(ptr: ?*anyopaque) void;

const vtable: std.mem.Allocator.VTable = .{
    .alloc = emAlloc,
    .resize = emResize,
    .remap = emRemap,
    .free = emFree,
};

pub const allocator: std.mem.Allocator = .{ .ptr = undefined, .vtable = &vtable };

fn emAlloc(_: *anyopaque, len: usize, alignment: std.mem.Alignment, _: usize) ?[*]u8 {
    var ptr: ?*anyopaque = null;
    // max_align_t on wasm32 is 16; ask for at least that so Jolt's
    // aligned slices and Zig's @alignCast checks both hold.
    if (posix_memalign(&ptr, @max(alignment.toByteUnits(), 16), @max(len, 1)) != 0) return null;
    return @ptrCast(ptr);
}

fn emResize(_: *anyopaque, memory: []u8, _: std.mem.Alignment, new_len: usize, _: usize) bool {
    // Shrinking never moves the pointer; growth can, and dlmalloc does
    // not guarantee the aligned result remap requires.
    return new_len <= memory.len;
}

fn emRemap(_: *anyopaque, memory: []u8, _: std.mem.Alignment, new_len: usize, _: usize) ?[*]u8 {
    if (new_len > memory.len) return null;
    return memory.ptr;
}

fn emFree(_: *anyopaque, memory: []u8, _: std.mem.Alignment, _: usize) void {
    free(memory.ptr);
}
