# Next Feature Plan: Recursive Zag64 Software Stack Calls

## Recommendation

The next memory-roadmap slice should add bounded recursion for scalar `.stack` functions now that direct stack-to-stack calls have explicit nested frame ownership. This should come before REU or heap work because recursion needs stack-depth and overflow policy to be honest.

## Proposed Surface

- Continue using `pub const zag64_options = .{ ... };`.
- Allow self-recursive and mutually recursive `.stack` functions when params/returns remain scalar.
- Add a conservative overflow check before each recursive or nested stack frame reservation.
- Keep stack frame size `<= 255` for indexed frame-relative access.
- Keep bridge arguments with nested user calls rejected until nested argument evaluation has a stronger temporary model.
- Keep exported non-main stack functions rejected until dynamic-module ABI defines export call rules.

## Tests To Add

- Unit tests for recursion validation, overflow-check emission, custom `.stack.zp`, and unchanged static-only assembly.
- Host-emulated fixtures for factorial/countdown-style recursion, mutual recursion with bounded depth, scalar byte/word returns, and clean overflow failure behavior.
- Compile-fail fixtures for aggregate recursive boundaries, missing stack regions, exported recursive stack functions, and recursion that cannot be overflow-checked.
- Small-demo/e2e/VICE coverage with recursive stack code producing visible border state.
- End-of-slice `zig build test`, `zig build section-marker-test`, `zig build emu-test`, `zig build e2e`, and full `zig build vice-test`.

## Boundaries

- Do not add REU, heaps, `.z64mod`, relocation, or new map schema fields in this slice.
- Do not use the 6502 hardware stack for frame preservation.
- Do not support aggregate stack frames yet.
