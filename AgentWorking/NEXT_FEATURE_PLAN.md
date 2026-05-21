# Next Feature Plan: Low-Level Graph Node Calls

## Recommendation

Graph-node dependency sidecars are now accepted and validated for transitive rows. The next module slice should make `z64.module.call("graph_node", "export", .{...})` dispatch through those compile-time sidecars when the row is already REU-cache-resident.

## Scope

- Allow direct source syntax for calling a transitive dependency only when its sidecar is supplied at compile time.
- Keep graph rows REU-cache-resident until the known call explicitly activates one row into the shared load window.
- Preserve the current fast path: already-loaded direct calls should still avoid graph scans or target-side names.
- Do not add transitive autoload policy in this slice; callers should load/acquire the graph first.

## Tests To Add

- Backend tests proving graph-node calls lower to known row + ordinal dispatch.
- Host EMU fixtures for graph-node calls after graph acquire/release and for rejected transitive calls without sidecars.
- Compile-fail fixtures for unknown graph ids, missing sidecars, unsupported signatures, and attempts at runtime method lookup.
- E2E and VICE coverage only after the ABI shape is nailed down.

## Boundaries

- No runtime method-name lookup, JSON parsing, signature tables, or reflection.
- No UCI, banking, multi-window execution, or persistent mutable state snapshots beyond the existing declared ranges.
- Do not make graph ownership imply callability; loaded/refcounted rows and active jump-table dispatch remain separate concepts.
