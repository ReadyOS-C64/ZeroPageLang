# Next Feature Plan: Dependency Persistent State Snapshots

## Recommendation

Current-module state snapshots are now executable. The next slice should extend the same idea to dependency rows, but only as an explicit dependency-state contract: dependency bytes become preserved because source metadata says which load-window ranges are mutable, not because unload or activation pretends stale memory is meaningful.

## Scope

- Add dependency state metadata under `.modules.state.deps`, keyed by declared dependency id.
- Keep range records load-window-relative and byte-oriented.
- Reserve one REU snapshot slot per dependency row after the dependency cache slots, or document a deterministic slot formula if the layout differs.
- Save an active dependency's declared ranges before another row overwrites the shared load window.
- Restore a dependency's declared ranges after dependency activation copies and relocates its cached payload into the load window.
- Keep current-module snapshot semantics unchanged.

## Tests To Add

- Parser and validation tests for dependency state metadata, duplicate/unknown ids, overlapping ranges, zero ranges, cache-size fit, and 16 MB REU fit.
- Backend tests proving dependency activation saves the previous active dependency when needed and restores the newly activated dependency after relocation.
- Host EMU fixtures for two dependencies switching active rows while preserving only declared mutable bytes.
- Compile-fail fixtures for missing dependency metadata, unsupported dependency state modes, bad ranges, too-small REU cache, and stack-function misuse.
- A visible small demo and VICE plan proving dependency state survives unload/reactivation through the established 16 MB REU harness.

## Boundaries

- No runtime reflection.
- No dependency graph resolver or transitive loader.
- No UCI/Ultimate direct loading.
- No banking or multi-window execution.
- No automatic state discovery; only explicit metadata ranges are persistent.
