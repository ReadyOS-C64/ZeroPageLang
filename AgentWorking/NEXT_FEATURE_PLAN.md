# Next Feature Plan: First Multi-Module Registry Design

## Recommendation

Dependency metadata is now ordered and inspectable, but executable module APIs remain current-module-only and empty-deps-only. The next DLL-roadmap slice should design the first multi-module registry shape before attempting dependency disk loading or dynamic dependency calls.

Keep this as a narrow metadata/runtime-state design slice. The goal is to define how multiple module records would be represented, validated, and observed, not to resolve files from disk yet.

## Proposed Surface

Continue using source metadata for module constraints:

```zig
pub const zag64_module = .{
    .id = "enemy_ai",
    .abi = 1,
    .flags = .{},
    .exports = .{ .tick = tick },
    .deps = .{ "math_core", "pathing" },
};
```

Add internal registry planning for each dependency id: stable ordinal, module id, desired state, reserved refcount, load-window/cache placeholders, and dependency edges. Public runtime behavior should remain unchanged unless the slice deliberately adds an observer.

## Tests To Add

- Unit tests for registry-plan construction from dependency ordinals and current-module metadata.
- Validation tests for duplicate ids across current module/dependencies, reserved registry capacity, and dependency graph shape.
- Sidecar assertions if the registry plan becomes observable JSON.
- Compile-fail fixtures proving executable APIs still reject non-empty dependency graphs until loading exists.
- No-output-change tests for programs without `zag64_module`.
- E2E/VICE only if the slice adds a visible observer; otherwise keep VICE as the major-gate regression pass.

## Boundaries

- No dependency disk loading.
- No D64 multi-file search path.
- No dynamic dependency calls.
- No UCI/Ultimate direct loading.
- No banking or ROM-under-RAM execution.
- No persistent mutable module state.

## Documentation

Update `docs/language.md`, `docs/abi.md`, `docs/memory-model.md`, `docs/reu-overlays.md`, `docs/testing.md`, `AgentWorking/REU_HEAP_MODULE_ROADMAP.md`, and `AgentWorking/LEARNINGS.md`. Keep the lesson explicit: the registry shape should be validated before it owns file IO or callability.
