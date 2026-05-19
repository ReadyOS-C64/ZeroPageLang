# Next Feature Plan: Dependency Refcount Ownership

## Recommendation

Dependency preload and on-demand now cover the direct dependency loading policies while keeping callability tied to loaded rows and active window ownership. The next slice should firm up dependency refcount ownership before adding graph resolution: make the reserved dependency refcount byte mean something observable for direct dependency loads, calls, and unloads, while still avoiding transitive dependency loading.

## Scope

- Define direct dependency refcount semantics for repeated `loadDependency`, `.preload`, `.on_demand`, typed `Binding.load()`, and `unloadDependency`.
- Keep the runtime small: one byte per row, no dependency graph resolver, no shared ownership across parents, and no target-side module names or signature metadata.
- Preserve stale-byte rules: clearing callability must not pretend to erase the load window, REU cache, or snapshot bytes.
- Keep compile-time-known ordinal dispatch unchanged.

## Tests To Add

- Backend tests for refcount increments/decrements or capped behavior, depending on the chosen semantics.
- Host EMU fixtures for repeated load/on-demand/load binding combinations and unload ordering.
- Compile-fail fixtures for unsupported dependency ownership patterns if any new boundaries are added.
- A visible small demo plus VICE plan proving the chosen refcount behavior survives disk-backed loading and typed calls.

## Boundaries

- No transitive dependency resolver yet.
- No UCI/Ultimate direct loading.
- No banking or multi-window execution.
- No runtime method lookup, signature reflection, JSON parsing, or binary metadata parsing.
