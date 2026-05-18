const backend_tests = @import("tass64/backend_tests.zig");
const frame_layout = @import("tass64/frame_layout.zig");
const map = @import("tass64/map.zig");
const module_sidecars = @import("tass64/module_sidecars.zig");
const pipeline = @import("tass64/pipeline.zig");
const sections = @import("tass64/sections.zig");

pub const emitProgram = pipeline.emitProgram;
pub const emitProgramWithOptions = pipeline.emitProgramWithOptions;
pub const parseDependencyModuleJson = module_sidecars.parseMetadataJson;
pub const parseDependencyRelocSimJson = module_sidecars.parseRelocSimJson;
pub const mergeDependencySidecars = module_sidecars.mergeSidecars;
pub const DependencyModule = module_sidecars.DependencyModule;
pub const DependencyMetadataSidecar = module_sidecars.MetadataSidecar;
pub const DependencyRelocSimSidecar = module_sidecars.RelocSimSidecar;
pub const EmitOptions = module_sidecars.EmitOptions;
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
    _ = module_sidecars;
    _ = pipeline;
    _ = sections;
}
