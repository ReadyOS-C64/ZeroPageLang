# Next Feature Plan: Scalar Stack Frame Layout Planner

## Recommendation

The next memory-roadmap slice should add a frame-layout planner for `.stack` functions without changing generated machine code yet.

The compiler now parses and validates `zag64_options` for stack regions and frame policy. The next step is to compute the scalar stack frame shape that future codegen will consume, then keep `.stack`/`.auto` rejected until a later slice emits prologue/epilogue code.

## Proposed Surface

- Reuse the existing `pub const zag64_options = .{ ... };` metadata.
- For a function whose effective policy is `.stack`, compute offsets for supported scalar params, scalar locals, near pointer locals, and scalar compiler scratch.
- Keep aggregates out of stack frames: structs, arrays, unions, optionals, mutable strings, and aggregate return slots remain static or fail under `.stack` during this planner slice.
- Emit planner details only through tests or debug/internal metadata, not `.z64map.json` yet.
- Continue to fail selected `.stack`/`.auto` policies before codegen so no source silently claims stack behavior.

## Tests To Add

- Unit tests for planner offsets, frame byte size, byte/word alignment policy, params, locals, return convention, and compiler scratch reservation.
- Negative tests for aggregate locals/params/returns under `.stack`.
- CLI/lowering tests proving `.static` output remains unchanged and `.stack` still fails with the existing diagnostic after planning succeeds internally.
- Host compile-fail fixtures for unsupported stack-frame aggregate shapes.
- End-of-slice `zig build test`, `zig build section-marker-test`, `zig build emu-test`, `zig build e2e`, and `zig build vice-test`.

## Boundaries

- Do not emit stack prologues/epilogues yet.
- Do not introduce recursion, reentrancy, REU, heaps, `.z64mod`, relocation, or map schema changes.
- Do not move current static storage again in this slice.
