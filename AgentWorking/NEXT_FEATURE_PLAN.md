# Next Feature Plan: Raw REU Runtime And Host Simulation

## Recommendation

The next memory-roadmap slice should add the raw REU runtime layer now that scalar Zag64 software-stack calls support nested frames, recursion, and checked overflow. Keep this slice low-level: prove transfers and host simulation before adding heaps, far pointers, or dynamic modules.

## Proposed Surface

- Add a `z64.reu` API for presence, C64-to-REU copy, REU-to-C64 copy, swap, compare, and fill.
- Model REU addresses as 24-bit values in the compiler/runtime boundary, while keeping source syntax Zig-shaped.
- Add a Peddle-host REU simulation path for `$DF00-$DF0A` behavior sufficient to test generated programs.
- Keep real REU/VICE behavior optional and environment-gated, but wire a dedicated VICE plan when the local harness supports it.

## Tests To Add

- Unit tests for API parsing/lowering, invalid argument shapes, address/length diagnostics, and helper emission only when referenced.
- Host-emulated pass fixtures for copy, swap, compare, fill, chunk boundaries, and C64-visible verification after REU transfers.
- Compile-fail fixtures for invalid REU addresses, unsupported pointer/far-memory mixing, non-scalar lengths, and unsupported typed convenience calls.
- Runtime-fail fixtures for checked out-of-range transfers if the first slice includes checked runtime behavior.
- Small-demo/e2e/VICE coverage with an REU transfer producing visible screen or border state, plus count updates in the normal test docs.

## Boundaries

- Do not add near heaps, far heaps, `FarPtr`, `FarSlice`, `.z64mod`, relocation, module registries, or disk loading in this slice.
- Do not make REU memory look like ordinary near pointers.
- Prefer bulk-transfer APIs over scalar field-style convenience until the performance model is tested.
