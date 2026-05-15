# Next Feature Plan: Direct Stack-To-Stack Calls

## Recommendation

The next memory-roadmap slice should allow one `.stack` function to call another `.stack` function directly. This should be done before recursion, because it proves nested Zag64 software-stack frame ownership without the extra complexity of self-calls or unbounded depth.

## Proposed Surface

- Continue using `pub const zag64_options = .{ ... };`.
- Allow stack callers to invoke non-exported stack helpers when all arguments and returns are scalar.
- Generate a stack-to-stack bridge that:
  - evaluates scalar arguments from the caller frame,
  - saves the caller `fp` pair on the Zag64 software stack,
  - points `fp` at the callee frame base,
  - copies arguments into the callee frame,
  - advances `sp` by the callee frame size,
  - `jsr`s the stack helper,
  - saves scalar returns in compiler scratch while releasing the callee frame,
  - restores the caller `fp`,
  - reloads `A` or `A`/`X`.
- Keep exported non-main stack functions rejected until the dynamic-module ABI defines export call rules.

## Tests To Add

- Unit tests for direct stack-to-stack bridge emission, nested `fp` save/restore, custom `.stack.zp`, byte/word/usize-shaped arg copies, and scalar return preservation.
- Host-emulated fixtures for stack `main -> stack helper`, stack helper -> stack helper, and stack -> stack -> static paths.
- Compile-fail fixtures for recursive stack calls, exported non-main stack callees, nested call-containing arguments if not supported in the first bridge, aggregate params/returns, and oversized nested callee frames.
- Small-demo/e2e/VICE coverage with stack `main` calling a stack helper to produce visible border state.
- End-of-slice `zig build test`, `zig build section-marker-test`, `zig build emu-test`, `zig build e2e`, and full `zig build vice-test`.

## Boundaries

- Do not add recursion yet.
- Do not add aggregate stack frames.
- Do not introduce REU, heaps, `.z64mod`, relocation, or new map schema fields in this slice.
- Do not use the 6502 hardware stack for caller frame preservation.
