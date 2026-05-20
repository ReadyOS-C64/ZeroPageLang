# Next Feature Plan: Graph-Aware Dependency On-Demand

## Recommendation

Manifest-driven graph loading is now explicit and rollback-tested, but ordinary dependency on-demand policy still loads only the directly called dependency. The next useful slice is to make dependency `.on_demand` optionally graph-aware for direct dependency calls, so a call can load prerequisites plus the target row before activation while preserving the compile-time-known ordinal dispatch model.

## Scope

- Add metadata that opts a direct dependency policy into graph loading, likely under `.modules.policy.deps.<id>`.
- Reuse `z64.module.loadDependencyGraph("dep_id")` for the lazy-load path when the called direct dependency row is unloaded.
- Keep `.manual` unchanged and keep current-module `.manual`, `.preload`, and `.on_demand` unchanged.
- Preserve the key boundary: only the direct dependency being called becomes active/callable; transitive prerequisites become REU-cache-resident only.
- Ensure refcount ownership remains explicit: graph-aware lazy loading should ensure rows are resident idempotently. It must not increment refs for already-loaded rows; callers that need ownership should use `acquireDependency` / typed `Binding.acquire`.

## Tests To Add

- Backend tests that graph-aware on-demand emits the graph loader call and still dispatches through a known ordinal jump-table entry with no target-side name lookup.
- Host EMU fixtures proving lazy graph load success, missing prerequisite rollback/null return, already-loaded prerequisite idempotency, explicit acquire/release interaction, and no transitive export callability.
- Compile-fail fixtures for graph-aware policy without graph metadata, unknown dependency ids, stack-function calls, and transitive-only call attempts.
- A visible small demo with mounted graph payloads and VICE REU/cache/window assertions.

## Boundaries

- No runtime reflection, method-name lookup, signature parsing, JSON/binary parsing, UCI, banking, or multi-window execution.
- No implicit ordinary dotted-call autoload outside the typed binding path.
- No dependency export dispatch for transitive-only graph nodes until sidecar inputs and callability rules are deliberately expanded.
