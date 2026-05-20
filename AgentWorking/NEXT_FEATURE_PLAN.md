# Next Feature Plan: Graph-Aware Dependency Preload Policy

## Recommendation

Graph-aware on-demand now ensures prerequisites only when an explicit dependency call finds the direct dependency row unloaded. The next useful slice is to apply the same `.graph = true` option to dependency preload policy, so startup can make a direct dependency and its prerequisites REU-cache-resident before `main` while still leaving the shared C64 load window inactive until an explicit call.

## Scope

- Permit `.modules.policy.deps.<id> = .{ .mode = .preload, .graph = true }`.
- Reuse the existing `loadDependencyGraph("dep_id")` helper sequence from the BASIC-entry startup block for graph-aware dependency preloads.
- Preserve dependency ordinal order for multiple preload entries.
- Keep preload as residency only: rows become loaded/refcount `1`, but no dependency is activated into the C64 load window before a later call.
- Keep `.manual`, direct `.preload`, direct `.on_demand`, and current-module policy behavior unchanged.

## Tests To Add

- Parser/backend tests that `.graph = true` is valid for dependency preload and still invalid for unsupported modes or current-module policy.
- Host EMU fixtures using `.program_entry` with mounted dependency payloads to prove prerequisite-before-target load, row loaded/refcount bytes, REU cache bytes, and no active dependency before the first call.
- Missing-disk preload fixture proving startup failure leaves rows observable as unloaded without trapping.
- A visible small demo and VICE plan with mounted graph payloads, visible success text, border `5`, and active-window proof after an explicit direct dependency call.

## Boundaries

- No target-side names, signature tables, reflection, JSON/binary parsing, UCI, banking, multi-window execution, or transitive export calls.
- No ownership increments for already-loaded rows; preload remains an idempotent residency goal.
- No graph-aware current-module policy.
