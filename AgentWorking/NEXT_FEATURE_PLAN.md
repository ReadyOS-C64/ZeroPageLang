# Next Feature Plan: Static Caller To Stack Callee Bridge

## Recommendation

The next memory-roadmap slice should keep expanding the Zag64 software stack, but only one boundary wider: allow a `.static` caller to call a leaf `.stack` helper with scalar params and scalar returns. This is the natural follow-up to executable stack `main` because dynamic-module exports will eventually need stable call boundaries, while recursion, stack-to-stack calls, aggregates, REU, heaps, and modules can still wait.

## Proposed Surface

- Continue using `pub const zag64_options = .{ ... };`.
- Allow `.functions = .{ .helper = .{ .frame = .stack } }` for non-exported leaf helpers called from static code.
- Generate a static-to-stack bridge at each call site or as a reusable stub:
  - copy scalar args into the callee frame in declaration order,
  - set `fp = sp`,
  - reserve the callee frame size,
  - `jsr helper`,
  - release the callee frame,
  - preserve scalar return values in `A` or `A`/`X`.
- Keep stack callees leaf-only: no user calls, no C64 runtime/helper calls, no recursion, no aggregate storage.
- Preserve the existing static ABI for callers and for helpers that still select `.static`.

## Tests To Add

- Unit tests for bridge emission, scalar arg layout, byte/word return preservation, custom zero-page stack pointers, and unchanged static-only assembly.
- Host-emulated fixtures for static callers invoking stack helpers with byte, bool, word, and pointer-shaped scalar arguments and returns.
- Compile-fail fixtures for stack callees that call another function, stack helpers with aggregate params/returns/locals, calls that would need stack-to-stack bridges, and oversized callee frames.
- Small-demo/e2e coverage with visible output or border state from a static `main` calling a stack helper.
- End-of-slice `zig build test`, `zig build section-marker-test`, `zig build emu-test`, `zig build e2e`, and full `zig build vice-test`.

## Boundaries

- Do not add recursion yet.
- Do not add stack caller to static callee bridges yet.
- Do not add stack caller to stack callee calls yet.
- Do not move aggregate storage to the stack.
- Do not introduce REU, heaps, `.z64mod`, relocation, or new map schema fields in this slice.
