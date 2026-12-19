const std = @import("std");
const catalog = @import("catalog.zig");

pub fn main(init: std.process.Init) !void {
    var args = std.process.Args.iterate(init.minimal.args);
    defer args.deinit();
    _ = args.next();
    const name = args.next() orelse {
        std.debug.print("usage: fabula-examples <example>\n", .{});
        return error.MissingExample;
    };
    if (!catalog.run(name)) {
        std.debug.print("fabula-examples: unknown example '{s}'\n", .{name});
        return error.UnknownExample;
    }
}
