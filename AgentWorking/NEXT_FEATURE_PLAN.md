# Next Feature Plan: One-Record Module Unload

## Recommendation

The runtime loader now has a minimal registry around the current module: `z64.module.load("id")` is idempotent, and `z64.module.isLoaded("id")` exposes whether the configured load window is populated.

The next slice should add explicit `z64.module.unload("id")` for the same one current-module record before generated dynamic export calls or disk loading. Keep unload intentionally small: clear registry state only, do not erase the load window, do not reclaim REU cache, and do not snapshot mutable state.

## Proposed Surface

```zig
const z64 = @import("z64");

_ = z64.module.load("enemy_runtime");
z64.module.unload("enemy_runtime");
```

`unload` should require the same compile-time id, empty dependency set, and loader metadata as `load` / `isLoaded`. It should return `void` for the first slice and simply set `loaded = 0` and `refcount = 0`.

## Tests To Add

- Unit/backend tests for parser/lowering, registry-state clearing, on-demand helper emission, and static/no-module output identity.
- Host-emulated tests that `load` sets `isLoaded`, `unload` clears it, and a later `load` repopulates/repairs the window.
- Compile-fail fixtures for unknown/nonliteral ids, missing module/loader metadata, non-empty deps, unsupported `z64.module` members, and stack-function use.
- E2E and VICE demo coverage with visible `UNLOAD OK` proof and a memory assertion that reloading still restores the jump table.
- Full `zig build test`, `section-marker-test`, `emu-test`, `e2e`, `vice-test`, and `git diff --check` remain the gate.

## Boundaries

- No dependency resolver.
- No multiple module records or eviction.
- No generated dynamic export calls.
- No disk/UCI loading.
- No banking or ROM-under-RAM execution.
- No persistent mutable module state.
