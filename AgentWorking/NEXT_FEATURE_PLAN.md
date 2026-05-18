# Next Feature Plan: Dependency Relocation And Window Activation Design

## Recommendation

The manifest-driven dependency loader makes dependency payloads cache-resident in REU and observable through dependency registry rows. The next DLL-roadmap slice should design the first explicit activation path that copies one loaded dependency from its REU cache slot into the shared C64 load window and applies relocation records, while still stopping short of dynamic dependency calls.

Keep the next step narrow: prove the row-to-window activation mechanics and metadata checks before export resolution. A dependency can be loaded in REU, selected for activation, copied into the same configured load window used by the current module, relocated with the already proven `abs16`/`lo8`/`hi8` math, and marked as the active window owner. Calls should still be rejected until a later slice defines dependency export lookup, ordinals, and refcount ownership.

## Proposed Surface

Add an explicit API such as:

```zig
const z64 = @import("z64");

if (z64.module.activateDependency("math_core")) {
    // dependency payload is now relocated into the shared load window,
    // but dependency exports are still not dynamically callable yet.
}
```

It should:

- require a declared dependency id;
- require the dependency row to be loaded through `loadDependency`;
- copy only that row's REU cache slot into `.modules.load_window`;
- apply relocation records using the same target calculation as the simulator/current loader;
- record which registry row currently owns the shared load window;
- leave dependency dynamic calls unsupported.

## Tests To Add

- Parser/backend tests for the explicit activation API and active-window-owner state.
- Host EMU fixtures proving activation succeeds after `loadDependency`, fails before load, patches `abs16`/`lo8`/`hi8` bytes, and does not mutate row `0`.
- Compile-fail fixtures for unknown/nonliteral ids, missing registry/manifest/staging metadata, stack-function use, and attempts to call dependency exports.
- E2E/VICE demo with mounted dependency payload files, dependency load, dependency activation, visible proof text, border `5`, and load-window byte assertions.
- Section-marker checks for runtime-owned activation helper code/data.
- Full major-gate VICE regression through the established 16 MB REU harness.

## Boundaries

- No dependency dynamic calls yet.
- No dependency export resolution yet.
- No dependency refcount ownership beyond reserved bytes.
- No dependency unload/eviction policy.
- No external sidecar consumption beyond the compiler-known manifest/runtime payloads.
- No UCI/Ultimate direct loading.
- No banking or ROM-under-RAM execution.
- No persistent mutable module state.

## Documentation

Update `docs/language.md`, `docs/abi.md`, `docs/memory-model.md`, `docs/reu-overlays.md`, `docs/testing.md`, `AgentWorking/REU_HEAP_MODULE_ROADMAP.md`, and `AgentWorking/LEARNINGS.md`. Keep the lesson explicit: activation into the shared C64 load window is still separate from dependency export callability.
