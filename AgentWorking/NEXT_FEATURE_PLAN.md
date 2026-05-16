# Next Feature Plan: Module Dependency Metadata Validation

## Recommendation

Current-module loading now has the three intended policies for the single-record registry: explicit `.manual`, startup `.preload`, and explicit-call `.on_demand`. The next DLL-roadmap slice should make dependency metadata more concrete before building a multi-module registry or resolver.

The key goal is still metadata and validation, not dependency loading. Existing executable loader APIs should continue to reject non-empty `.deps`; the new work should define what dependency ids mean in source, sidecars, binary records, and diagnostics so a later resolver has a stable contract.

## Proposed Surface

```zig
pub const zag64_module = .{
    .id = "enemy_ai",
    .abi = 1,
    .flags = .{},
    .exports = .{ .tick = tick },
    .deps = .{ "math_core", "pathing" },
};
```

Dependency ids should keep the existing lowercase ASCII id rules. Declaration order should become ABI-visible in sidecars, just like export order, and duplicate dependency ids should be rejected with a clear diagnostic.

## Tests To Add

- Parser/validation tests for multiple dependencies, stable order, duplicate ids, invalid ids, and imported-source metadata rejection.
- JSON and binary sidecar assertions that dependency records remain deterministic and match each other.
- Compile-fail fixtures proving executable APIs (`load`, `loadFromDisk`, `isLoaded`, `unload`, `call`, `.preload`, and `.on_demand`) still reject non-empty dependencies until the resolver exists.
- E2E/VICE demo that declares dependency metadata but does not invoke executable loader APIs, proving normal code still runs and sidecars are generated.
- No-output-change tests for programs without `zag64_module`.

## Boundaries

- No dependency resolver.
- No multi-module registry table.
- No disk search path or D64 multi-file loading.
- No dependency refcount ownership.
- No dynamic import/export linking.
- No UCI/Ultimate direct loading.
- No banking or ROM-under-RAM execution.

## Documentation

Update `docs/language.md`, `docs/abi.md`, `docs/memory-model.md`, `docs/reu-overlays.md`, `docs/testing.md`, `AgentWorking/REU_HEAP_MODULE_ROADMAP.md`, and `AgentWorking/LEARNINGS.md`. Keep the lesson explicit: dependency metadata can be valid and inspectable before it is loadable.
