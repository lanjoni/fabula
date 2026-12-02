const std = @import("std");
const engine = @import("engine");

pub fn main() !void {
    const e = try engine.Engine.boot();
    defer e.shutdown();
    _ = try e.eval("(print (string \"fabula boot ok; janet \" janet/version))");
}
