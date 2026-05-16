# Next Feature Plan: Guarded Dynamic Export Calls

## Recommendation

The runtime loader now has a minimal current-module lifecycle: `load` populates and relocates the configured window, `isLoaded` observes the loaded flag, and `unload` clears the registry state without pretending to reclaim memory.

The next slice should add the first generated dynamic export-call stubs for the current module. Keep the boundary narrow: calls are only valid after explicit `load`/`isLoaded` discipline, target only scalar stack exports already present in the module jump table, and remain current-module-only.

## Proposed Surface

```zig
const z64 = @import("z64");

if (z64.module.load("enemy_runtime")) {
    const result = z64.module.call("enemy_runtime", "tick", .{5});
}
```

The exact source spelling can be refined before implementation, but it should remain explicit enough that load cost and failure are visible. A generated stub should dispatch through the loaded window's jump table, not through the original statically linked function label.

## Tests To Add

- Unit/backend tests for parsing/lowering, jump-table ordinal lookup, scalar argument passing, return preservation, and checked loaded-state guard emission.
- Host-emulated tests proving a loaded module export can be called through the relocated window, and that unloaded calls fail cleanly in the chosen checked form.
- Compile-fail fixtures for unknown module ids, unknown export names, nonliteral ids/exports, aggregate params/returns, dependency graphs, missing loader metadata, stack-function use where unsupported, and calls after no module metadata.
- E2E and VICE demo coverage with visible `CALL OK` proof and a memory/assertion path showing the call went through the load window.
- Full `zig build test`, `section-marker-test`, `emu-test`, `e2e`, `vice-test`, and `git diff --check` remain the gate.

## Boundaries

- No disk/UCI loading.
- No dependency resolver.
- No multiple module records.
- No banking or ROM-under-RAM execution.
- No persistent mutable module state.
- No implicit lazy load until explicit call stubs are proven.
