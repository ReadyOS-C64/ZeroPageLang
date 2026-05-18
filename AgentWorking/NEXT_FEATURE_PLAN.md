# Next Feature Plan: Dependency Unload And Refcount Ownership

## Recommendation

Compile-time-known dependency calls now prove the intended DLL model: the compiler owns export ordinals and signatures, while runtime owns only loaded/active row state. The next useful slice should make dependency lifecycle ownership explicit before adding broader loader policies.

The end-state source API should not stay permanently stringly. Keep `z64.module.call("dep", "export", .{...})` as the low-level bring-up and diagnostic form for now, but aim the module/DLL system toward typed module bindings once lifecycle semantics are stable:

```zig
const EnemyAI = z64.module.import(.enemy_ai, .{
    .score = fn (u8) u8,
});

if (EnemyAI.load()) {
    if (EnemyAI.score(value)) |score| {
        c64.vic.border = score;
    }
}
```

That future binding must lower to the same row/ordinal/signature facts that sidecar-driven dependency calls use today. Runtime should still perform only loaded/active checks, optional activation, and `JSR load_window + ordinal * 3`; no method-name lookup, no runtime signature table, and no reflection.

Add current registry semantics for dependency unload/refcount ownership while staying current-runtime-table-only:

- `z64.module.unloadDependency("dep_id") void` clears a dependency row only when its reserved refcount permits it;
- loaded dependency rows keep their REU cache bytes until overwritten, just like current-module unload leaves the window bytes stale;
- clearing the active row happens only when the unloaded dependency row currently owns the shared load window;
- dependency calls after unload return `null` until `loadDependency` runs again;
- current-module row `0` behavior remains source-compatible.

## Tests To Add

- Backend tests for dependency unload helper emission, active-row clearing, and no payload/disk helper emission when only unload/isLoaded are used.
- Host EMU fixtures proving loadDependency -> call -> unloadDependency -> null call -> reload -> call, plus stale load-window bytes remaining non-callable.
- Compile-fail fixtures for unknown/nonliteral ids, current-module id passed to `unloadDependency`, missing registry/manifest/staging metadata, and stack-function use.
- E2E/VICE demo with mounted dependency payload files, dependency call, dependency unload, reload, and visible proof text/border `5`.
- Section-marker checks for runtime-owned dependency lifecycle helper code/data.
- Full major-gate VICE regression through the established 16 MB REU harness.

## Boundaries

- No runtime reflection or method-name lookup.
- No dependency dynamic calls beyond already sidecar-known ordinals.
- No typed module binding syntax in this lifecycle slice; keep it as the next ergonomics layer after unload/refcount semantics are settled.
- No multi-window/banking yet.
- No UCI/Ultimate direct loading.
- No dependency graph resolver or automatic transitive loading.
- No persistent mutable module state snapshots.

## Documentation

Update `docs/language.md`, `docs/abi.md`, `docs/memory-model.md`, `docs/reu-overlays.md`, `docs/testing.md`, `AgentWorking/REU_HEAP_MODULE_ROADMAP.md`, and `AgentWorking/LEARNINGS.md`. Keep the distinction crisp: dependency loaded state, active load-window ownership, and callability are related but not the same thing.
