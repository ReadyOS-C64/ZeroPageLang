# Next Feature Plan: Far View Range Materialization Or Iteration Helpers

## Recommendation

Whole-view `FarView.materialize("heap")` / `flush(local)` now gives Zag64 the first explicit "work locally, then bulk-copy back to REU" path. The next memory-roadmap slice should avoid jumping to dynamic modules yet and instead refine typed far storage ergonomics around either range materialization or small storage-view iteration helpers.

Preferred next slice: add range materialization over typed far views. This keeps the REU setup-cost model front and center while avoiding a requirement to allocate an entire large collection into scarce near RAM.

## Proposed Surface

```zig
if (z64.reu.heap("assets").allocBytes(@sizeOf(Enemy) * 100)) |bytes| {
    var far_enemies = z64.reu.view(Enemy, bytes, 100);
    if (far_enemies.materializeRange("main", 20, 10)) |local| {
        updateEnemies(local);
        far_enemies.flushRange(20, local);
        z64.heap("main").reset();
    }
}
```

- `materializeRange("heap", start, count)` requires a configured near arena heap string literal and compile-time or scalar range arguments.
- Return type remains compiler-known `?NearView(T)`, with `.len`, `get`, and `set` only.
- `flushRange(start, local)` copies exactly the materialized count back to the far view at `start`.
- Reject ranges that are literal out of bounds; decide whether runtime out-of-bounds traps, returns `null`, or is documented invalid behavior before implementation.
- Keep allocation explicit and nullable; no hidden heap use or automatic cleanup.

## Tests To Add

- Unit/backend tests for parsing/lowering range materialize/flush, byte offset computation, range count metadata on `NearView`, helper emission on demand, and unchanged output for programs that use only whole-view APIs.
- Host-emulated fixtures proving literal and runtime start/count ranges, local mutation, flush back to the correct REU offset, near heap OOM returning `null`, and high REU addresses above `$00ffff`.
- Compile-fail fixtures for literal out-of-bounds ranges, zero literal count, wrong near-view count on flush, wrong struct type, stack-function use, fixed heap materialization, and pointer/far-handle escapes.
- E2E and VICE demo `39` with a larger far enemy table, a materialized subrange, local mutation, range flush, readback proof text, and border color.
- Section-marker and map checks for any new runtime-owned helper/staging storage.

## Boundaries

- Do not add `.z64mod`, relocation, module registries, KERNAL file loading, disk-to-REU loading, or dynamic module execution yet.
- Do not add full `FarPtr(T)` arithmetic or make far memory decay into `*T`/`[]T`.
- Keep byte-oriented `FarBytes` APIs available for low-level transfers and tests.
- Keep fixed-block/freelist near heap integration out unless there is a specific allocation-ownership model for partial views.
- Do not add dirty tracking; range flush remains explicit.
