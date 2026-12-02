const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const engine_mod = b.createModule(.{
        .root_source_file = b.path("src/engine.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    engine_mod.addIncludePath(b.path("vendor/janet"));
    engine_mod.addCSourceFile(.{ .file = b.path("vendor/janet/janet.c"), .flags = &.{} });

    const exe = b.addExecutable(.{
        .name = "fabula",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "engine", .module = engine_mod },
            },
        }),
    });
    b.installArtifact(exe);

    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());
    const run_step = b.step("run", "Run the fabula engine");
    run_step.dependOn(&run_cmd.step);

    const test_step = b.step("test", "Run engine tests");
    const tests = b.addTest(.{ .root_module = engine_mod });
    test_step.dependOn(&b.addRunArtifact(tests).step);
}
