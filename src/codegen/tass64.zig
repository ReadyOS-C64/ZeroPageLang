const backend_tests = @import("tass64/backend_tests.zig");
const pipeline = @import("tass64/pipeline.zig");

pub const emitProgram = pipeline.emitProgram;

test {
    _ = backend_tests;
    _ = pipeline;
}
