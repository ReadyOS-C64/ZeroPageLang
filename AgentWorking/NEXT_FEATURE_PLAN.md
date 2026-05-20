# Next Feature Plan: Explicit Dependency Graph Release

## Recommendation

`z64.module.acquireDependencyGraph("dep_id")` now gives graph residency an explicit ownership path while preserving idempotent `loadDependencyGraph`. The next slice should add the matching release API so callers can drop one graph ownership ref without pretending stale REU or load-window bytes have been erased.

## Scope

- Add `z64.module.releaseDependencyGraph("dep_id") void`.
- Release rows in reverse topological order.
- Decrement each loaded row by one; only final release clears loaded/refcount bytes.
- Clear `zag64_module_registry_active_row` only when a final-released row owns the shared load window.
- Keep transitive graph nodes non-callable and avoid target-side names, signature tables, graph metadata parsing, UCI, banking, or multi-window dispatch.

## Tests To Add

- Backend tests for reverse-topological release codegen and active-row clearing.
- Host EMU fixtures for repeated acquire/release, idempotent release on unloaded rows, stale-window non-callability, and reload/acquire after final release.
- Compile-fail fixtures for unknown/nonliteral ids, missing graph metadata, missing registry/manifest/staging/cache metadata, and stack-function use.
- Visible small demo plus VICE plan for graph release/reacquire behavior.

## Boundaries

- Do not make graph release erase REU cache slots, staging bytes, or load-window bytes.
- Do not make transitive dependencies callable.
- Do not change `loadDependencyGraph`; it remains residency-only and idempotent.
