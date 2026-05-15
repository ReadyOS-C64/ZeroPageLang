# Next Feature Plan: Far View Materialize And Flush

## Recommendation

The next memory-roadmap slice should build on typed far REU struct-array views by adding bulk materialize/flush helpers through named near heaps. `get`/`set` now prove structured record staging, but they still pay REU setup cost per record. The next step should copy a range or whole far view into near RAM, let ordinary code work at C64 RAM speed, then flush the changed bytes back to REU.

## Proposed Surface

```zig
if (z64.reu.heap("assets").allocBytes(@sizeOf(Enemy) * 100)) |bytes| {
    var far_enemies = z64.reu.view(Enemy, bytes, 100);
    if (far_enemies.materialize("main")) |local| {
        updateEnemies(local);
        far_enemies.flush(local);
        z64.heap("main").reset();
    }
}
```

- `materialize("heap")` requires a configured near heap name and returns a nullable near storage view or pointer-like handle over `count * @sizeOf(T)` bytes.
- `flush(local)` copies the materialized byte range back to the original far address.
- Start with whole-view materialize/flush. Range materialization can follow if the full copy shape is stable.
- The local view should expose the same `.len`, `get`, and `set` surface where feasible, but backed by direct near RAM rather than REU transfers.
- Keep allocation explicit and nullable; no hidden heap use.

## Tests To Add

- Unit/backend tests for parsing/lowering `materialize` and `flush`, helper emission on demand, near heap selection, byte counts, and runtime-owned helper/staging markers.
- Host-emulated fixtures proving materialize, near mutation, flush, reset/reuse, OOM returning `null`, and behavior with records above `$00ffff`.
- Compile-fail fixtures for unknown/nonliteral near heap names, missing near heap config, insufficient literal near heap capacity where provable, stack-function use, wrong local view passed to `flush`, and direct pointer/far-handle mixing.
- E2E and VICE demo `38` with a far enemy table materialized into a near heap, modified, flushed, read back, visible proof text, and border color.
- Section-marker and map checks for any new runtime-owned materialize/flush helpers.

## Boundaries

- Do not add `.z64mod`, relocation, module registries, KERNAL file loading, disk-to-REU loading, or dynamic module execution yet.
- Do not add full `FarPtr(T)` arithmetic or make far memory decay into `*T`/`[]T`.
- Keep byte-oriented `FarBytes` APIs available for low-level transfers and tests.
- Keep fixed-block/freelist near heap integration out of the first materialize slice unless arena behavior makes it trivial.
