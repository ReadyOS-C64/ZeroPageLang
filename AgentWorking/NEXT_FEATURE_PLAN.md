# Next Feature Plan: Dependency On-Demand Policy

## Recommendation

Dependency preload is now executable and keeps the distinction between REU-cache residency and C64 load-window callability. The next slice should add `.modules.policy.deps.<id>.mode = .on_demand` so explicit dependency calls can lazily run the same manifest-driven row loader when a direct dependency is not yet cached.

## Scope

- Extend dependency policy validation to accept `.on_demand`.
- Keep `.manual` dependencies non-autoloading and `.preload` dependencies startup-loaded.
- At low-level and typed dependency call sites, if the dependency row is unloaded and policy is `.on_demand`, call `zag64_module_load_dependency_rowN`, recheck the row loaded byte, then activate and dispatch through the known ordinal jump table.
- Return `null` if lazy loading fails.
- Keep dependency call dispatch compile-time-known: no target-side names, signature tables, JSON parsing, or runtime reflection.

## Tests To Add

- Backend tests for the loaded-check, lazy row-loader call, second loaded-check, activation, and ordinal dispatch sequence.
- Host EMU fixtures for mounted-D64 success and missing-disk nullable failure, with row, active-row, staging, REU cache, and load-window assertions.
- Compile-fail fixtures for missing manifest/staging/registry, unknown dependency ids, unsupported policy modes, and stack-function dynamic call boundaries.
- A visible small demo plus VICE plan proving the first typed dependency call loads from disk and succeeds without an explicit `loadDependency`.

## Boundaries

- No transitive dependency resolver.
- No ordinary dotted-call autoload outside explicit typed module bindings.
- No UCI/Ultimate direct loading.
- No banking or multi-window execution.
- No dependency graph refcount ownership.
