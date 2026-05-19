# Next Feature Plan: Dependency Graph Metadata Plan

## Recommendation

Direct dependency rows now have real ownership semantics, so the next slice should make the broader dependency graph explicit as metadata before any graph loader owns runtime behavior. The graph should describe direct and transitive dependency rows, validate ordering and cycles, and emit sidecar records that tooling can inspect.

## Scope

- Add `.modules.dependency_graph` metadata keyed by enum-literal module ids.
- Require every direct dependency to have a graph node and every edge to target a known node.
- Extend disk-manifest validation so every graph node has a unique C64-safe filename.
- Emit JSON/binary graph rows and edges in deterministic order: current row, direct dependencies in source order, then transitive-only nodes in first-seen graph order.
- Keep runtime behavior unchanged: no transitive loading, no dependency calls beyond direct sidecar-validated dependencies, and no new target registry mutation unless an API references it.

## Tests To Add

- Parser/CLI tests for valid graph metadata, deterministic row ordering, sidecar JSON/binary matching, cycle detection, missing nodes, unknown edge targets, missing manifest filenames, duplicate filenames, and too-small registry capacity.
- Compile-fail fixtures for self-dependency, graph cycles, missing graph nodes, unknown edge targets, missing manifest entries, and capacity too small for graph rows.
- A visible small demo proving ordinary runtime still works while sidecar assertions check graph rows and edges.

## Boundaries

- No transitive dependency disk loading yet.
- No dependency dynamic calls for transitive-only nodes.
- No dependency graph resolver on target.
- No UCI/Ultimate direct loading, banking, multi-window execution, or runtime metadata parsing.
