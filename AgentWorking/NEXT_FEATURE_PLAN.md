# Next Feature Plan: Executable Dependency State Save/Restore

## Recommendation

Dependency persistent-state metadata is now sidecar-visible. The next slice should make those dependency state ranges executable: save the active dependency's declared mutable ranges before another module overwrites the shared C64 load window, then restore the target dependency's ranges after activation rebuilds its payload and relocation patches.

## Scope

- Reuse `.modules.state.deps` metadata and its dependency-ordinal REU snapshot slots.
- Save an active dependency's declared ranges before switching to another dependency or row `0`.
- Restore a dependency's declared ranges after that dependency is activated from its REU cache slot into the shared load window.
- Keep current-module save/restore semantics unchanged.
- Keep state copying byte-range based and explicit; no automatic mutable-state discovery.

## Tests To Add

- Backend tests for dependency save-before-switch and restore-after-activation codegen.
- Host EMU fixtures for two dependencies switching active rows while preserving only declared mutable bytes.
- Host assertions for dependency snapshot REU bytes, active-row transitions, stale-window non-callability, and reload/reactivation behavior.
- Compile-fail fixtures for any remaining invalid dependency state metadata gaps.
- A visible small demo plus VICE plan proving dependency state survives unload/reactivation through the established 16 MB REU harness.

## Boundaries

- No runtime reflection.
- No dependency graph resolver or transitive loader.
- No UCI/Ultimate direct loading.
- No banking or multi-window execution.
- No automatic state discovery; only explicit metadata ranges are persistent.
