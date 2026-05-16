# Next Feature Plan: Disk-Backed KERNAL Module Loading

## Recommendation

The current-module loader can now load, unload, observe state, and call scalar stack exports through the relocated load-window jump table. The next DLL-roadmap slice should move module bytes out of the embedded seed path and prove the first disk-backed loading route.

Keep the boundary narrow: one current module, empty deps, one configured load window, one REU cache, KERNAL file reads into an explicit staging buffer, and the same relocation records already used by the embedded loader.

## Proposed Surface

```zig
const z64 = @import("z64");

if (z64.module.loadFromDisk("enemy_runtime", "enemyrt")) {
    const maybe = z64.module.call("enemy_runtime", "tick", .{5});
}
```

The filename should be a compile-time string literal in this first slice. The existing `load("id")` embedded path should remain available for tests and demos until disk loading is stable.

## Tests To Add

- Unit/backend tests for parsing/lowering, literal id/filename validation, KERNAL helper emission, staging-buffer metadata validation, REU cache proxying, and reuse of existing relocation patch code.
- Host-emulated tests can use a deterministic fake disk/file provider if available; otherwise keep the host proof at helper-shape/sidecar level and rely on VICE for real KERNAL behavior.
- Compile-fail fixtures for unknown ids, nonliteral filenames, missing loader metadata, missing staging-buffer metadata, deps, stack-function use, unsupported `z64.module` members, and missing/oversized module files where statically knowable.
- E2E and VICE demo coverage with a generated `.z64mod` file loaded by KERNAL path, visible `DISK LOAD OK`, border `5`, and a subsequent dynamic call proving loaded-window execution.
- Full `zig build test`, `section-marker-test`, `emu-test`, `e2e`, `vice-test`, and `git diff --check` remain the gate.

## Boundaries

- No dependency resolver.
- No multi-module registry.
- No UCI/Ultimate direct loading.
- No banking or ROM-under-RAM execution.
- No persistent mutable module state.
- No lazy loading; disk load remains explicit.
