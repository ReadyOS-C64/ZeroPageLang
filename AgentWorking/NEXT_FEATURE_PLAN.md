# Next Feature Plan: Scalar Stack ABI Metadata

## Recommendation

The next memory-roadmap slice should introduce Zig-shaped stack/frame configuration metadata and diagnostics without moving parameters or locals onto a software stack yet.

This creates the source-level contract for method-by-method frame policy before changing the ABI.

## Proposed Surface

- Accept top-level `pub const zag64_options = .{ ... };` as compiler metadata.
- Recognize `.abi.default_frame` with `.static`, `.stack`, or `.auto`.
- Recognize per-function `.abi.functions.<name>.frame` overrides.
- Keep all codegen behavior static-frame-only in this slice.
- Diagnose unsupported stack selection clearly: `.static` is accepted, `.stack` and `.auto` parse but fail during lowering until scalar stack codegen lands.

## Tests To Add

- Parser/lowering tests for valid `zag64_options` frame metadata.
- Compile-fail fixtures for invalid frame names, unknown functions, malformed option shapes, and `.stack`/`.auto` selection before stack ABI support exists.
- Backend tests proving accepted `.static` metadata does not change assembly or `.z64map.json` ownership.
- End-of-slice `zig build test`, `zig build section-marker-test`, `zig build emu-test`, `zig build e2e`, and `zig build vice-test`.

## Boundaries

- Do not implement software stack storage, stack pointer runtime helpers, recursion, reentrancy, heaps, REU, `.z64mod`, or relocation.
- Do not invent non-Zig annotation syntax.
- Do not let metadata silently fall back when it names unknown functions or unsupported policies.
