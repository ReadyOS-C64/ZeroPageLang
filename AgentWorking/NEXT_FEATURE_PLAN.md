# Next Feature Plan: Stack Caller Bridge Support

## Recommendation

The next memory-roadmap slice should let stack functions call outward through one narrow boundary. Start with stack caller to static callee, because existing runtime helpers and many current user helpers still use the static ABI. Keep stack-to-stack calls, recursion, aggregates, REU, heaps, and modules out of this slice.

## Proposed Surface

- Continue using `pub const zag64_options = .{ ... };`.
- Allow a leaf `.stack` function to call a `.static` helper when all arguments and returns are scalar.
- Generate a stack-to-static bridge at the call site:
  - evaluate stack-frame scalar arguments,
  - copy them into the static callee's existing parameter slots,
  - preserve any live stack scratch required by the caller,
  - `jsr` the static helper,
  - keep scalar returns in `A` or `A`/`X` for normal stack expression use.
- Keep stack-to-stack calls and recursion rejected until nested frame preservation is designed.

## Tests To Add

- Unit tests for stack caller bridge emission, byte/word arg copy, return use in stack expressions, and unchanged static-only assembly.
- Host-emulated fixtures where stack `main` calls static helpers returning byte, bool, and word values.
- Compile-fail fixtures for stack-to-stack calls, call-containing arguments that would need nested bridge state, aggregate params/returns, and runtime helper calls that are still unsupported.
- Small-demo/e2e coverage with stack `main` calling a static helper to produce a visible border state.
- End-of-slice `zig build test`, `zig build section-marker-test`, `zig build emu-test`, `zig build e2e`, and full `zig build vice-test`.

## Boundaries

- Do not add recursion yet.
- Do not add general stack-to-stack calls yet.
- Do not move aggregate storage to the stack.
- Do not introduce REU, heaps, `.z64mod`, relocation, or new map schema fields in this slice.
