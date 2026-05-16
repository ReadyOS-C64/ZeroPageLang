# Next Feature Plan: Minimal Module Registry State

## Recommendation

The runtime loader now has its first executable proof: `z64.module.load("id")` stages the current module payload through REU, copies it into one configured C64 load window, and applies `abs16`, `lo8`, and `hi8` relocations using the same math as `.z64mod.relocsim.json`.

The next slice should add tiny registry state around that loaded window before adding disk loading or dynamic export calls. Keep it one-module and current-module-only, but make load state observable and prepare the ABI shape for refcounts/unload.

## Proposed Surface

```zig
const z64 = @import("z64");

if (z64.module.load("enemy_runtime")) {
    if (z64.module.isLoaded("enemy_runtime")) {
        // window is populated
    }
}
```

`unload` can either remain metadata/planning-only for this slice or clear the one loaded flag without reclaiming anything. Do not add dynamic export calls yet.

## Tests To Add

- Unit/backend tests for runtime-owned registry data, on-demand helper emission, and no output change for programs that do not use `z64.module`.
- Host-emulated tests that `load` sets `isLoaded`, repeated `load` is idempotent for the one current module, and missing REU keeps the flag clear if that path can be modeled.
- Compile-fail fixtures for unknown/nonliteral ids, dependency-bearing modules, `isLoaded` without module metadata, and registry APIs inside `.stack` functions.
- E2E and VICE demo coverage with visible `LOAD/LOADED OK` proof and a memory assertion that the window still contains the loaded jump table.
- Full `zig build test`, `section-marker-test`, `emu-test`, `e2e`, `vice-test`, and `git diff --check` remain the gate.

## Boundaries

- No KERNAL or UCI disk streaming.
- No dependency resolver.
- No multiple module records or eviction.
- No generated dynamic export calls.
- No banking or ROM-under-RAM execution.
- No persistent mutable module state.
