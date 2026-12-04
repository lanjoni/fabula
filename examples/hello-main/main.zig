const std = @import("std");
const host = @import("host");
const eng = @import("engine");
const j = @import("engine").janet;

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
    e.define("hello/log", &cfunLog, "(hello/log v)\n\nPrints v to the host standard output.");
}

extern var stdout: ?*anyopaque;
extern fn fputs(s: [*:0]const u8, stream: ?*anyopaque) c_int;

fn cfunLog(argc: i32, argv: [*c]j.Janet) callconv(.c) j.Janet {
    j.janet_fixarity(argc, 1);
    const s = j.janet_to_string(argv[0]);
    const head = j.janet_string_head(s);
    var buf: [1024]u8 = undefined;
    const line = std.fmt.bufPrintZ(&buf, "hello: {s}\n", .{s[0..@intCast(head.*.length)]}) catch
        j.janet_panic("hello/log: value too long");
    _ = fputs(line.ptr, stdout);
    return j.janet_wrap_nil();
}
