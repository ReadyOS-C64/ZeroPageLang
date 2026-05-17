const backend_tests = @import("tass64/backend_tests.zig");
const frame_layout = @import("tass64/frame_layout.zig");
const map = @import("tass64/map.zig");
const pipeline = @import("tass64/pipeline.zig");
const sections = @import("tass64/sections.zig");

pub const emitProgram = pipeline.emitProgram;
pub const emitMapJson = map.emitJson;
pub const emitModuleBinary = map.emitModuleBinary;
pub const emitModuleDiskManifestJson = map.emitModuleDiskManifestJson;
pub const emitModuleMetadataJson = map.emitModuleMetadataJson;
pub const emitModuleRelocationSimulationJson = map.emitModuleRelocationSimulationJson;
pub const validateModuleLoaderRequirements = map.validateModuleLoaderRequirements;
pub const effectiveFramePolicy = frame_layout.effectivePolicy;
pub const exprContainsCall = frame_layout.exprContainsCall;
pub const planStackFrames = frame_layout.planStackFrames;

test {
    _ = backend_tests;
    _ = frame_layout;
    _ = map;
    _ = pipeline;
    _ = sections;
}
