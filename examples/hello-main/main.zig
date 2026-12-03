const host = @import("host");

// Web entry point: emscripten's callMain invokes `__main_argc_argv`;
// native builds use `main` directly (examples/triangle convention).
pub fn main() void {
    // Script errors print engine-side before this error surfaces.
    host.run(.{ .title = "fabula hello-main", .main = "scripts/hello/main.janet" }) catch
        @panic("hello-main: boot failed");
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
