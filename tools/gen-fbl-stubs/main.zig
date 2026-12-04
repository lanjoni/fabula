const engine = @import("engine");

pub fn main() !void {
    const e = try engine.Engine.boot(.{});
    defer e.shutdown();
    _ = try e.evalFile("tools/gen-fbl-stubs.janet");
}
