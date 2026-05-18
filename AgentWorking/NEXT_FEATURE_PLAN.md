# Next Feature Plan: Manifest-Driven Dependency Disk Loading

## Recommendation

The target-side registry-row slice makes the multi-module shape visible in C64 memory: row `0` remains the current module, dependency rows are initialized as unloaded, `isLoaded("dep_id")` can read those rows, and each row has deterministic manifest filename and REU cache slot metadata. The next DLL-roadmap slice should let the loader populate dependency rows from the disk manifest, but still stop short of dependency dynamic calls.

Start with explicit loading into dependency REU cache slots, not callable dependency exports. The useful next proof is that Zag64 can use `.modules.disk_manifest` to load a named dependency payload from disk into that dependency row's planned REU cache slot, set that row's loaded/refcount bytes, and leave the shared C64 load window reserved for the current executable module until a later call/resolve design decides how dependency code enters RAM.

## Proposed Surface

Keep source metadata unchanged:

```zig
pub const zag64_options = .{
    .modules = .{
        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        .reu_cache = .{ .addr = 0x030000, .size = 0x001800 },
        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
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

Add a narrow loader API such as `z64.module.loadDependency("math_core") bool` or a similarly explicit name. It should:

- require a declared dependency id and manifest filename;
- require `.disk_staging`, `.registry`, and `.disk_manifest`;
- KERNAL-load the dependency payload into staging;
- copy staging bytes into that dependency row's planned REU cache slot;
- set only that dependency row's loaded/refcount bytes;
- not copy dependency code into the shared C64 load window;
- not apply or execute dependency relocations yet unless a non-executing dependency relocation check is added first.

## Tests To Add

- Parser/backend tests for the new explicit dependency-load API and dependency-row lowering.
- Host EMU fixtures with multiple virtual module files proving dependency disk load success, missing file failure, staging bytes, dependency REU cache bytes, and row loaded/refcount state.
- Compile-fail fixtures for unknown/nonliteral dependency ids, missing manifest/staging/registry metadata, current module passed to dependency loader, and attempts to dynamically call dependency exports.
- Sidecar checks proving manifest filename order still matches row order.
- E2E/VICE demo with visible proof and mounted D64 containing current plus dependency payload files.
- Full major-gate VICE regression through the established 16 MB REU harness.

## Boundaries

- No dependency dynamic calls.
- No dependency export resolution.
- No dependency RAM-window execution.
- No dependency relocation patching into C64 RAM unless a separate non-executing check lands first.
- No external sidecar consumption.
- No UCI/Ultimate direct loading.
- No banking or ROM-under-RAM execution.
- No persistent mutable module state.

## Documentation

Update `docs/language.md`, `docs/abi.md`, `docs/memory-model.md`, `docs/reu-overlays.md`, `docs/testing.md`, `AgentWorking/REU_HEAP_MODULE_ROADMAP.md`, and `AgentWorking/LEARNINGS.md`. Keep the lesson explicit: dependency payloads may become cache-resident before they are callable.
