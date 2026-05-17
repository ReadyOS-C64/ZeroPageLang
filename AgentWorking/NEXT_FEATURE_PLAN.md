# Next Feature Plan: Multi-Module Runtime Registry Rows And Manifest-Driven Load Planning

## Recommendation

The dependency disk-manifest slice now makes package filenames and ordering inspectable: current module first, dependency rows in dependency ordinal order, with JSON, binary, and `.z64mod.diskmanifest.json` sidecars. The next DLL-roadmap slice should move from metadata-only planning toward the first target-side multi-module registry shape, while still avoiding dependency dynamic calls.

Start with runtime registry rows and load planning, not full dependency execution. The useful next proof is that Zag64 can reserve and initialize current/dependency registry rows, associate each row with manifest filenames and configured REU cache/window planning data, and keep executable APIs honest until dependency loading is deliberately enabled.

## Proposed Surface

Keep the existing metadata shape:

```zig
pub const zag64_options = .{
    .modules = .{
        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        .registry = .{ .capacity = 3 },
        .disk_manifest = .{
            .current = "enemyrt",
            .deps = .{
                .math_core = "mathcore",
                .pathing = "pathing",
            },
        },
    },
};
```

Add target-side registry storage for the planned rows only when a module API references registry/loader behavior. Row `0` remains the current module; dependency rows follow dependency ordinals. Record loaded state, reserved refcount, filename metadata/ordinal constants, and planned cache/window offsets, but keep dependency rows unloaded and non-callable.

## Tests To Add

- Parser/unit coverage confirming registry+disk-manifest metadata still preserves row order and filenames.
- Backend tests for emitted multi-row runtime registry data, owner/runtime section markers, row constants, and no emission for metadata-only/no-API programs.
- Host EMU tests reading row bytes and proving current-module load/unload still affects row `0` only.
- Compile-fail fixtures proving dependency `load`, `loadFromDisk`, `isLoaded`, `unload`, `call`, `.preload`, and `.on_demand` remain rejected until dependency loading lands.
- Sidecar tests ensuring disk-manifest packaging records still match runtime row constants.
- E2E/VICE demo with ordinary visible output plus runtime row observability where feasible.
- Full major-gate VICE regression through the established 16 MB REU harness.

## Boundaries

- No dependency file loading yet.
- No dependency dynamic calls.
- No dependency export resolution.
- No dependency refcount ownership.
- No external sidecar consumption.
- No UCI/Ultimate direct loading.
- No banking or ROM-under-RAM execution.
- No persistent mutable module state.

## Documentation

Update `docs/language.md`, `docs/abi.md`, `docs/memory-model.md`, `docs/reu-overlays.md`, `docs/testing.md`, `AgentWorking/REU_HEAP_MODULE_ROADMAP.md`, and `AgentWorking/LEARNINGS.md`. Keep the lesson explicit: runtime rows can become observable before they are allowed to load or call dependency modules.
