# Next Feature Plan: Dependency Graph Callability Expansion

## Recommendation

Typed graph ownership is now just ergonomic sugar over the low-level graph acquire/release helpers. The next module slice should decide whether transitive graph nodes ever become callable, and if so do it without runtime reflection: callers still need compile-time sidecars, known ordinals, known scalar signatures, and explicit dependency ids.

## Scope

- Explore direct source syntax for calling a transitive dependency only when its sidecar is supplied at compile time.
- Keep graph rows REU-cache-resident until a known call explicitly activates one row into the shared load window.
- Preserve the current fast path: already-loaded direct calls should still avoid graph scans or target-side names.
- Consider whether graph-aware on-demand policies should load prerequisites and then allow only explicitly declared callable rows.

## Tests To Add

- Backend tests proving any new callability still lowers to known row + ordinal dispatch.
- Host EMU fixtures for direct dependency calls after graph acquire/release and for rejected transitive calls without sidecars.
- Compile-fail fixtures for unknown graph ids, missing sidecars, unsupported signatures, and attempts at runtime method lookup.
- E2E and VICE coverage only after the ABI shape is nailed down.

## Boundaries

- No runtime method-name lookup, JSON parsing, signature tables, or reflection.
- No UCI, banking, multi-window execution, or persistent mutable state snapshots beyond the existing declared ranges.
- Do not make graph ownership imply callability; loaded/refcounted rows and active jump-table dispatch remain separate concepts.
