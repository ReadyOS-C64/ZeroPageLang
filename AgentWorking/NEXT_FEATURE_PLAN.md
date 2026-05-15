# Next Feature Plan: Leaf Scalar Stack Frame Codegen

## Recommendation

The next memory-roadmap slice should make the already-planned `.stack` layout executable for the smallest useful case: leaf functions with scalar params, scalar locals, hidden scalar slots, and compiler scratch. Keep `.auto`, recursion, aggregate stack frames, and mixed static/stack bridges out of this slice.

## Proposed Surface

- Reuse the existing `pub const zag64_options = .{ ... };` metadata.
- Require `.stack = .{ .base, .size }` when any function selects `.stack`.
- Emit a software stack pointer in compiler-owned zero-page or configured runtime state.
- For a leaf `.stack` function, emit prologue/epilogue that reserves and releases the planner byte size.
- Address params, locals, hidden scalar slots, and scratch through frame-relative loads/stores.
- Keep scalar returns in `A` or `A`/`X`.
- Reject nested calls from stack functions until call-preservation and bridge rules are implemented.

## Tests To Add

- Unit tests for emitted prologue/epilogue shape, stack pointer initialization, frame-relative byte/word access, and leaf-only diagnostics.
- Host-emulated fixtures for scalar params, locals, assignments, math, `for` hidden indexes, scalar switch scratch, pointer scratch, and optional payload materialization in a leaf stack function.
- Compile-fail fixtures for nested calls from `.stack` functions, stack overflow metadata, missing stack region, `.auto`, and aggregate stack contents that remain unsupported.
- Assembly/PRG size checks proving `.static` programs do not change and `.stack` programs grow only by the expected runtime/prologue pieces.
- End-of-slice `zig build test`, `zig build section-marker-test`, `zig build emu-test`, `zig build e2e`, and `zig build vice-test`.

## Boundaries

- Do not add recursion yet.
- Do not add bridges between static and stack callers/callees yet.
- Do not move aggregate storage to the stack.
- Do not introduce REU, heaps, `.z64mod`, relocation, or new map schema fields in this slice.
