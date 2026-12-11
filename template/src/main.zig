const host = @import("host");

pub fn main() void {
    host.run(.{
        .title = "My Fabula Game",
        .scripts = "scripts",
        .fbl_lib = if (@import("builtin").cpu.arch.isWasm()) "/scripts/lib" else @import("game_options").fbl_lib,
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
