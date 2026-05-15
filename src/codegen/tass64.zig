const backend_tests = @import("tass64/backend_tests.zig");
const map = @import("tass64/map.zig");
const pipeline = @import("tass64/pipeline.zig");
const sections = @import("tass64/sections.zig");

pub const emitProgram = pipeline.emitProgram;
pub const emitMapJson = map.emitJson;

test {
    _ = backend_tests;
    _ = map;
    _ = pipeline;
    _ = sections;
}
