# Next Feature Plan: Typed Graph Ownership Bindings

## Recommendation

The low-level graph ownership pair is now explicit: `acquireDependencyGraph` owns one ref per row and `releaseDependencyGraph` drops one ref per row. The next slice should expose that lifecycle through typed dependency bindings so source can keep the ergonomic module interface without changing the underlying ordinal/row ABI.

## Scope

- Add `Binding.acquireGraph() bool` for direct dependency bindings.
- Add `Binding.releaseGraph() void` for direct dependency bindings.
- Keep `Binding.loadGraph()` as idempotent residency-only sugar.
- Reject current-module bindings, stack-function use, transitive-only ids, missing graph metadata, missing registry/manifest/staging/cache metadata, and missing dependency sidecars where typed calls need them.
- Keep target code free of binding names, method-name lookup, signature tables, JSON parsing, and runtime graph metadata parsing.

## Tests To Add

- Parser/backend tests proving typed methods lower exactly to the low-level graph helpers.
- Host EMU fixture covering typed acquire/release, refcounts, null callability after final release, reacquire, and direct typed dispatch.
- Compile-fail fixtures for current binding misuse, missing graph metadata, stack-function use, and transitive-only ids.
- Visible demo plus VICE plan for typed graph ownership behavior.

## Boundaries

- Do not add transitive dependency calls.
- Do not make typed graph ownership a new target ABI.
- Do not change `loadGraph`; it remains residency-only and idempotent.
