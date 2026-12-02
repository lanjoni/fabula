const std = @import("std");

// Pin glibc so Zig builds its own CRT: host crt1.o (GCC 16 .sframe sections)
// breaks this toolchain's linker, see docs/journal.md Phase 0 session 2.
const pinned_glibc = std.SemanticVersion{ .major = 2, .minor = 38, .patch = 0 };

fn resolveTarget(b: *std.Build) std.Build.ResolvedTarget {
    const target = b.standardTargetOptions(.{});
    if (target.query.abi == null and target.query.os_tag == null and target.query.cpu_arch == null) {
        // Only fix up the implicit native Linux target.
        if (b.graph.host.result.os.tag == .linux) {
            var query = target.query;
            query.abi = .gnu;
            query.glibc_version = pinned_glibc;
            return b.resolveTargetQuery(query);
        }
    }
    if (target.result.os.tag == .linux and target.result.abi.isGnu() and target.query.glibc_version == null) {
        var query = target.query;
        query.glibc_version = pinned_glibc;
        return b.resolveTargetQuery(query);
    }
    return target;
}

pub fn build(b: *std.Build) void {
    const target = resolveTarget(b);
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

    // Vendored C++/C deps must always compile: pull their artifacts and run
    // their own test suites as part of the engine test step.
    const zjolt_dep = b.dependency("zjolt", .{ .target = target, .optimize = optimize });
    _ = zjolt_dep.artifact("joltc");
    test_step.dependOn(&zjolt_dep.builder.top_level_steps.get("test").?.step);

    const zrecast_dep = b.dependency("zrecast", .{ .target = target, .optimize = optimize });
    _ = zrecast_dep.artifact("zrecast");
    test_step.dependOn(&zrecast_dep.builder.top_level_steps.get("test").?.step);

    // Phase 0 renderer gate: Mach renders a triangle in a native window.
    const mach_dep = b.dependency("mach", .{
        .target = target,
        .optimize = optimize,
        .core = true,
        .sysgpu = true,
    });
    const mach_mod = mach_dep.module("mach");

    const triangle_mod = b.createModule(.{
        .root_source_file = b.path("src/triangle/App.zig"),
        .target = target,
        .optimize = optimize,
    });
    triangle_mod.addImport("mach", mach_mod);

    // Mirrors Mach's public addExecutable: app module imported by the Mach
    // core entrypoint.
    const entrypoint_mod = mach_dep.builder.createModule(.{
        .root_source_file = mach_dep.builder.path("src/entrypoint/main.zig"),
        .target = target,
        .optimize = optimize,
    });
    entrypoint_mod.addImport("app", triangle_mod);
    const triangle_exe = b.addExecutable(.{
        .name = "fabula-triangle",
        .root_module = entrypoint_mod,
    });
    const install_triangle = b.addInstallArtifact(triangle_exe, .{});
    b.getInstallStep().dependOn(&install_triangle.step);

    const triangle_run = b.addRunArtifact(triangle_exe);
    const run_triangle_step = b.step("run-triangle", "Run the Mach triangle gate app");
    run_triangle_step.dependOn(&triangle_run.step);
}
