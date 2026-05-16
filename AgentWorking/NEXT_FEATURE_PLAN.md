# Next Feature Plan: Module Load Policy Metadata

## Recommendation

The mounted-D64 proof closes the main gap in the KERNAL disk-loading slice: VICE now loads a generated `.z64mod.disk.prg` from a real D64 image under the requested filename and then calls a relocated export through the normal module call path.

The next DLL-roadmap slice should add source-level module load policy metadata. Keep it current-module-only and metadata/runtime-policy focused; do not add dependencies, multi-module registries, UCI, banking, or automatic dynamic calls yet.

## Proposed Surface

Extend `zag64_options.modules` with explicit policy:

```zig
pub const zag64_options = .{
    .modules = .{
        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        .policy = .{
            .current = .{
                .mode = .manual, // .manual, .preload, or .on_demand later
                .filename = "enemyrt",
            },
        },
    },
};
```

Start with `.manual` and `.preload` only. `.manual` preserves today’s explicit `load` / `loadFromDisk` calls. `.preload` runs the existing disk-load path during startup before `main`, returns a visible/observable failure state, and keeps `z64.module.call` checked by the registry loaded flag.

## Tests To Add

- Unit tests for parsing/validating `.modules.policy.current`, accepted modes, missing filename for disk preload, unknown fields, and sidecar policy recording.
- Assembly-shape tests that `.manual` emits no startup preload code while `.preload` emits one startup call to the existing disk loader.
- Host smoke should continue to show deterministic disk-load failure for preload because the Peddle runner does not mount disk files.
- Add a VICE demo with `.preload` and no explicit source-level load call; it should use the mounted D64 path, call a relocated export, print visible success text, and set border `5`.
- Keep section-marker, e2e, VICE, and `git diff --check` gates.

## Boundaries

- No dependency resolver.
- No multi-module registry.
- No UCI/Ultimate direct loading.
- No banking or ROM-under-RAM execution.
- No persistent mutable module state.
- No dynamic-call autoload yet; even preload should leave `call` explicitly checked.
