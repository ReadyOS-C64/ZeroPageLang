# Next Feature Plan: Graph Lifecycle Release Semantics

## Recommendation

Typed `Binding.loadGraph()` now gives source code an ergonomic way to make a direct dependency graph REU-cache-resident without adding target-side reflection. The next useful slice is to decide and implement explicit graph release semantics, so graph residency has a matching lifecycle story before dependency callability expands further.

## Scope

- Add an explicit low-level graph release or ownership API only if the runtime can keep it small and predictable.
- Preserve the existing split between idempotent residency goals and explicit ownership refs.
- Keep transitive graph nodes non-callable unless a later slice supplies compile-time sidecars and a direct callability rule for them.
- Avoid target-side names, signature tables, graph metadata parsing, UCI, banking, or multi-window dispatch.

## Tests To Add

- Backend tests for graph release/refcount codegen and rollback/ownership interactions.
- Host EMU fixtures with already-loaded prerequisites, partial graph residency, release ordering, and stale-window non-callability.
- Compile-fail fixtures for transitive call attempts and missing graph metadata.
- Visible small demo plus VICE plan if runtime behavior becomes user-visible.

## Boundaries

- Do not make ordinary typed export calls graph-aware unless the dependency policy explicitly asks for it.
- Do not add dependency export reflection or runtime method lookup.
- Do not erase REU cache bytes on release unless a later memory-reclamation feature deliberately owns that cost.
