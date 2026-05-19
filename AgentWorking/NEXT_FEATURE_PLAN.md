# Next Feature Plan: Manifest-Driven Dependency Graph Loading

## Recommendation

Dependency graph metadata is now validated and visible in sidecars, so the next slice should make it executable in the narrowest possible way: an explicit `z64.module.loadDependencyGraph("dep") bool` that loads prerequisites plus the requested direct dependency into their planned REU cache slots. This should still stop short of transitive dynamic calls or target-side dependency resolution.

## Scope

- Add `z64.module.loadDependencyGraph("dep_id") bool` for direct dependency ids.
- Require `zag64_module`, `.modules.load_window`, `.reu_cache`, `.disk_staging`, `.registry`, `.disk_manifest`, and `.dependency_graph`.
- Load graph rows in topological order: prerequisites first, then the requested direct dependency.
- Use manifest filenames and planned row cache slots from the graph sidecar order.
- Acquire already-loaded rows by incrementing refcount without disk IO.
- Roll back only rows acquired by this API call, in reverse order, if a later row fails.

## Tests To Add

- Backend tests for topological order, manifest filename use, row cache slot math, rollback paths, refcount increments, and on-demand helper emission.
- Host EMU fixtures with three mounted module payloads proving success, missing prerequisite rollback, already-loaded count increments, independent row bytes, REU cache bytes, and no load-window mutation until a direct dependency call activates a row.
- Compile-fail fixtures for unknown/nonliteral ids, missing graph/manifest/staging/registry metadata, cycles, stack-function use, and attempts to call transitive-only exports.
- A visible small demo with mounted dependency graph payloads and VICE REU byte assertions.

## Boundaries

- No transitive dependency export calls.
- No dynamic graph resolver or target-side names.
- No UCI/Ultimate direct loading, banking, multi-window execution, or runtime metadata parsing.
- Existing direct dependency calls remain compile-time-known ordinal dispatch.
