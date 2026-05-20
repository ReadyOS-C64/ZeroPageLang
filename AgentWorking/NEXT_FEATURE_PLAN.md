# Next Feature Plan: Typed Dependency Graph Lifecycle Binding

## Recommendation

Graph-aware preload now makes direct dependency graphs REU-cache-resident before `main` without activation. The next useful ergonomic slice is typed lifecycle sugar for the existing graph loader: `Binding.loadGraph()` should lower to `z64.module.loadDependencyGraph("dep_id")` while preserving the same compile-time-known, non-reflective module binding model.

## Scope

- Add `Binding.loadGraph() bool` on module-scope dependency bindings created with `z64.module.import(.dep_id, .{ ... })`.
- Lower exactly to the existing low-level `z64.module.loadDependencyGraph("dep_id")` helper.
- Require a direct dependency id, dependency graph metadata, registry, disk manifest, disk staging, load window, REU cache, and the existing dependency sidecar inputs.
- Keep current-module bindings, transitive-only graph nodes, and stack-function use rejected.
- Do not add `releaseGraph`, transitive export calls, target-side names, signature tables, or runtime metadata parsing.

## Tests To Add

- Parser/backend tests for typed `loadGraph` lowering and helper liveness.
- Compile-fail fixtures for current-module binding use, missing graph metadata, missing loader/registry/manifest/staging metadata, stack-function use, and unknown/transitive-only ids.
- Host EMU fixture proving `Binding.loadGraph()` loads prerequisite and direct rows, leaves the active window untouched until a typed call, and then dispatches through the known ordinal.
- Visible demo `76` plus VICE plan with mounted graph payloads, visible success text, border `5`, REU cache samples, and active-window proof after the typed call.

## Boundaries

- No target-side names, signature tables, reflection, JSON/binary parsing, UCI, banking, multi-window execution, or transitive export calls.
- No ownership increments for already-loaded rows; typed graph loading remains an idempotent residency goal.
- No graph-aware current-module binding behavior.
