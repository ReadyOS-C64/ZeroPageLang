const backend_tests = @import("tass64/backend_tests.zig");
const pipeline = @import("tass64/pipeline.zig");
const sections = @import("tass64/sections.zig");

pub const emitProgram = pipeline.emitProgram;

test {
    _ = backend_tests;
    _ = pipeline;
    _ = sections;
}
