# Next Feature Plan: Physically Colocate Function Static Slots

## Recommendation

The next roadmap slice is to move function-owned static frame storage from the global tail block into colocated sections near the owning function, using the `zag64_section_*` marker coverage as the safety net.

## Proposed Surface

- Keep the source language and `c64_static` semantics unchanged.
- Preserve static lifetime and non-reentrancy.
- Move one storage class at a time, starting with scalar params/locals for simple functions.
- Keep compiler scratch and runtime state in their current global positions until function-owned storage movement is proven.
- Preserve stable structural labels (`while_N`, `if_N`, `for_N`) and existing helper label behavior.

## Tests To Add

- Backend shape tests proving function-owned storage appears inside or adjacent to the owning function section.
- Host-emulated fixtures proving params, locals, nested calls, and static caller isolation still behave exactly as before.
- PRG byte baseline comparison for representative fixtures, with expected byte changes documented because storage addresses/order will intentionally move.
- Map/marker tests ensuring moved storage still carries the correct owner and section kind.
- `zig build vice-test` at the end of the phase, reported with the headless VICE UI plan count, because physical storage movement must be proven in real VICE-visible programs as well as host emulation.

## Boundaries

- Do not introduce software stack frames in this pass.
- Do not move module rodata, runtime state, or compiler scratch until function static frames are stable.
- Do not add REU, heap, or dynamic module behavior.

## Docs And Notes

Update `docs/abi.md`, `docs/memory-model.md`, `AgentWorking/LEARNINGS.md`, and this file after the slice lands.

---

# Next Feature Plan: Pointer-Struct Address Optimization

## Recommendation

The next best step is not another language feature. It is a focused optimization pass for pointer-to-struct field address materialization.

Today Zag64 supports the source shape we wanted for in-place helpers:

```zig
fn applyMove(game: *Game, index: u8) void {
    game.board.cells[index] = game.turn;
}
```

That is the right API direction, but the first implementation repeats a lot of address setup for each `game.board...` field access. TicZagToe proves the tradeoff: pointer-to-struct made the source more idiomatic, but the sample grew from the first optimization result until the sample was manually reshaped into a hybrid value/pointer style.

## Proposed v1 Optimization Surface

- Keep the source language unchanged.
- Keep `*Struct` semantics unchanged: flattened static storage, auto-deref field paths, no raw integer struct pointers, no volatile struct pointers, no many-item struct pointers.
- Optimize repeated pointer-struct field address calculation inside a local safe region.
- Prefer simple, behavior-preserving patterns first:
  - cache `base + constant flattened field offset` when multiple nearby field accesses share the same struct pointer;
  - avoid recomputing a nested struct base such as `&game.board` when the helper already has it available;
  - generate tighter lowering for array fields whose base offset is constant and whose runtime index is already materialized.
- Preserve conservative optimizer boundaries around labels, branches, calls, inline asm, volatile accesses, stack operations, and `test6502` hooks unless a test proves the narrower transformation safe.

## Tests To Add

- Unit tests for optimized pointer-struct field lowering shape:
  - repeated scalar field reads;
  - repeated nested array element reads/writes;
  - mixed word and byte fields;
  - runtime index preservation when the index expression itself reads through a struct pointer.
- Pure emu tests that keep the current `struct_pointers.zag64` and `struct_pointer_in_place_game.zag64` behavior intact while stressing optimized patterns.
- A TicZagToe size regression check in the size-report workflow, comparing:
  - original pre-optimization baseline;
  - after round 1 de-bloat;
  - after pointer-to-struct;
  - after pointer-field optimization.

## Boundaries

- Do not introduce a full IR or global optimizer in this pass.
- Do not add pointer arithmetic, pointer comparison, pointer casts, struct slices, arrays of structs, or heap allocation.
- Do not hide output changes behind weak tests. Any address materialization optimization needs host-emulated proof and the TicZagToe VICE plan should continue to pass.

## Docs And Notes

Update `docs/abi.md`, `docs/testing.md`, `AgentWorking/OPTIMIZATION_FINDINGS.md`, `AgentWorking/LEARNINGS.md`, and `AgentWorking/SESSION_NOTES.md`.

The durable nuance: in-place source shape is an API/semantics win, but it only becomes a size win when pointer field address calculation is made cheap.
