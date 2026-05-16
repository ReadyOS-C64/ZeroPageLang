# Next Feature Plan: First Runtime Module Loader Window

## Recommendation

The module lane now has metadata and binary sidecars, stable export ordinals, `abs16`/`lo8`/`hi8` relocation records, loader-window/REU-cache validation, and a non-executing relocation simulator that proves patch math against an in-memory window image. The next slice should begin the runtime loader carefully: copy a module payload from REU to one fixed C64 RAM window and apply the already-proven relocation records.

Keep this first runtime slice narrow. Do not add KERNAL disk loading, UCI direct loading, dependency resolution, unload, multiple modules, registry lookup by name, dynamic calls from normal source, or banking beyond a documented fixed-window assumption.

## Proposed Surface

Start with an internal runtime helper and compiler-known test/demo hook rather than a full public module API:

```zig
const z64 = @import("z64");

// Future public shape, not necessarily the first implementation surface.
z64.module.load("enemy_reloc_sim") bool
```

For the first executable proof, the compiler can embed or stage the generated `.z64mod` payload through a controlled test path, copy it into the configured `.modules.load_window`, apply relocation records, and expose a visible success result. Real disk-to-REU loading can come after the memory copy and relocation path is proven.

## Tests To Add

- Unit tests that the runtime loader helper uses the same target calculation as `.z64mod.relocsim.json`.
- Backend tests for copying the jump-table-first payload to the configured load window and applying `abs16`, `lo8`, and `hi8` patches.
- Host-emulated tests that inspect the load window bytes after simulated load and compare them to the relocation-sim report.
- Compile-fail fixtures for missing loader metadata, payload too large, unsupported relocation kinds, and attempts to load unknown module ids.
- E2E and VICE demo coverage with a visible proof and sidecar/script assertions that simulator output still matches the loaded window bytes.
- Full `zig build test`, `section-marker-test`, `emu-test`, `e2e`, and `vice-test` remain the gate.

## Boundaries

- No KERNAL or UCI disk streaming yet.
- No dependency resolver or module registry lifetime model yet.
- No generated dynamic export calls from source yet.
- No multiple load windows or module eviction.
- No mutable module-state persistence.
