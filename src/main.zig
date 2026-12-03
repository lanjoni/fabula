const engine = @import("engine");

pub fn main() !void {
    const e = try engine.Engine.boot(.{});
    defer e.shutdown();
    const r = try e.eval("(type (get module/cache \"scripts/lib/fbl/input.janet\"))");
    _ = r;
}
