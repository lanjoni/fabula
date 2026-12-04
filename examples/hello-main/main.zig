const host = @import("host");
const eng = @import("engine");

// Web entry point: emscripten's callMain invokes `__main_argc_argv`;
// native builds use `main` directly (examples/triangle convention).
pub fn main() void {
    // Script errors print engine-side before this error surfaces.
    host.run(.{
        .title = "fabula hello-main",
        .scripts = "examples/hello-main/scripts",
        .setup = &setup,
    }) catch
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

// Game cfuns bind in the game's own namespace inside the setup hook.
// hello/log prints a value to the host stdout (console.log on web).
fn setup(e: *eng.Engine) anyerror!void {
    e.define("hello/log", helloLog, "(hello/log v)\n\nPrints v to the host standard output.");
}

fn helloLog(v: []const u8) void {
    eng.jz.printZ("hello: {s}\n", .{v});
}
