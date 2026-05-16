# Next Feature Plan: Module On-Demand Policy

## Recommendation

Current-module module loading now has explicit manual calls, mounted-D64 disk loading, and a startup `.preload` policy. The next DLL-roadmap slice should add the next policy mode, `.on_demand`, while keeping the same current-module-only registry and disk filename contract.

The important distinction is that `.on_demand` should be a checked call-site behavior, not general dynamic linking. It may call the existing disk loader immediately before a guarded `z64.module.call` when the current module is not loaded. It should not add dependencies, multi-module lookup, UCI, banking, or arbitrary dotted-call lowering.

## Proposed Surface

```zig
pub const zag64_options = .{
    .modules = .{
        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        .policy = .{
            .current = .{
                .mode = .on_demand,
                .filename = "enemyrt",
            },
        },
    },
};
```

Initial `.on_demand` behavior should affect only explicit `z64.module.call("id", "export", .{...})` sites. If the registry loaded byte is false, the call site invokes the existing disk loader, then retries the normal checked dispatch. If loading still fails, the call returns `null`.

## Tests To Add

- Parser/validation tests accepting `.on_demand` only with `.filename` and configured disk staging.
- Unit/codegen tests proving `.manual` and `.preload` behavior remains unchanged.
- Assembly-shape tests proving on-demand call sites emit a loaded check, disk-load call, second loaded check, and then normal jump-table dispatch.
- Host smoke where on-demand load fails deterministically and the call returns `null`.
- VICE demo with no explicit `load` and no startup preload; first `z64.module.call` loads from mounted D64 and then succeeds.
- Compile-fail fixtures for `.on_demand` with deps, missing filename, missing disk staging, stack-function call sites, and unsupported export signatures.

## Boundaries

- No dependency resolver.
- No multi-module registry.
- No UCI/Ultimate direct loading.
- No banking or ROM-under-RAM execution.
- No ordinary dotted-call autoload.
- No persistent mutable module state.
