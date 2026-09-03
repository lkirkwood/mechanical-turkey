const std = @import("std");

// Although this function looks imperative, note that its job is to
// declaratively construct a build graph that will be executed by an external
// runner.
pub fn build(b: *std.Build) void {
    // Standard target options allows the person running `zig build` to choose
    // what target to build for. Here we do not override the defaults, which
    // means any target is allowed, and the default is native. Other options
    // for restricting supported target set are available.
    const target = b.standardTargetOptions(.{});

    // Standard optimization options allow the person running `zig build` to select
    // between Debug, ReleaseSafe, ReleaseFast, and ReleaseSmall. Here we do not
    // set a preferred release mode, allowing the user to decide how to optimize.
    const optimize = b.standardOptimizeOption(.{});

    // We will also create a module for our other entry point, 'main.zig'.
    const lib_mod = b.createModule(.{
        // `root_source_file` is the Zig "entry point" of the module. If a module
        // only contains e.g. external object files, you can make this `null`.
        // In this case the main source file is merely a path, however, in more
        // complicated build scripts, this could be a generated file.
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });

    // main executable
    const main_exe = b.addExecutable(.{
        .name = "mechturkey",
        .root_module = lib_mod,
    });
    b.installArtifact(main_exe);

    const unit_tests = b.addTest(.{
        .root_module = lib_mod,
    });
    const coverage_tests = b.addTest(.{
        .root_module = lib_mod,
    });

    coverage_tests.setExecCmd(&[_]?[]const u8{
        "kcov",
        "--include-pattern",
        "src/",
        "kcov-output", // output dir for kcov
        null, // to get zig to use the --test-cmd-bin flag
    });

    const run_unit_tests = b.addRunArtifact(unit_tests);
    const run_coverage_tests = b.addRunArtifact(coverage_tests);

    const test_step = b.step("test", "Run unit tests");
    test_step.dependOn(&run_unit_tests.step);
    test_step.dependOn(&b.addInstallArtifact(
        unit_tests,
        .{ .dest_sub_path = "unit-tests" },
    ).step);

    const coverage_step = b.step("coverage", "Run unit tests with kcov coverage report");
    coverage_step.dependOn(&run_coverage_tests.step);

    // // Benchmarking module
    // const bench_mod = b.createModule(.{
    //     .root_source_file = b.path("src/bench.zig"),
    //     .target = target,
    //     .optimize = .ReleaseFast,
    // });

    // const bench_exe = b.addExecutable(.{
    //     .name = "bench",
    //     .root_module = bench_mod,
    // });

    // b.installArtifact(bench_exe);

    // const run_bench = b.addRunArtifact(bench_exe);

    // if (b.args) |args| {
    //     run_bench.addArgs(args);
    // }

    // const bench_step = b.step("bench", "Run benchmarks");
    // bench_step.dependOn(&run_bench.step);
}
