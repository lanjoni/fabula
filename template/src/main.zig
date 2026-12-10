const std = @import("std");
const host = @import("host");

extern fn getenv(name: [*:0]const u8) ?[*:0]u8;

var lib_buf: [512]u8 = undefined;

// The fbl editor stubs are engine-owned: native dev resolves them from
// the engine checkout (FABULA_DIR, the same env scripts/check uses);
// the wasm bundle preloads them itself so it needs no env.
fn fblLib() []const u8 {
    const dir = getenv("FABULA_DIR") orelse return "scripts/lib";
    return std.fmt.bufPrint(&lib_buf, "{s}/scripts/lib", .{std.mem.span(dir)}) catch "scripts/lib";
}

pub fn main() void {
    host.run(.{
        .title = "My Fabula Game",
        .scripts = "scripts",
        .fbl_lib = fblLib(),
    }) catch @panic("my-game: run failed");
}

fn emscriptenMain(argc: c_int, argv: [*][*:0]u8) callconv(.c) c_int {
    _ = argc;
    _ = argv;
    main();
    return 0;
}

comptime {
    @export(&emscriptenMain, .{ .name = "__main_argc_argv" });
}
