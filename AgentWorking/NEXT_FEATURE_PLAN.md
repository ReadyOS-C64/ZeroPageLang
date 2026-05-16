# Next Feature Plan: Module Relocation Refinement Before Loader Windows

## Recommendation

The module lane now has metadata sidecars, a binary `.z64mod` skeleton, stable export ordinals, jump-table order, and first `abs16` relocation discovery for compiler-emitted module-local `JSR` operands. The next slice should refine relocation coverage and validation before any runtime loader applies patches.

Keep this slice file-format and diagnostics oriented. Do not add KERNAL disk IO, UCI paths, REU module cache allocation, RAM-window loading, relocation application, registry state, or dynamic export calls yet.

## Proposed Surface

Reuse the current source metadata:

```zig
pub const zag64_module = .{
    .id = "enemy_ai",
    .abi = 1,
    .flags = .{},
    .exports = .{ .tick = tick, .score = score },
    .deps = .{ "math" },
};
```

The compiler should continue to emit JSON and binary sidecars. Relocation records should grow from the first code-to-code `abs16` path into a more complete observable contract:

- label-address immediates emitted by Zag64 codegen, such as `#<label` and `#>label`,
- module rodata references selected into the payload,
- clear diagnostics when a module-export call graph reaches an address form that cannot be represented,
- stable tests for payload offsets across the jump-table prefix and selected code/rodata ranges.

## Tests To Add

- Unit tests for code-to-rodata relocation markers and binary records.
- Unit tests for unsupported relocation shapes producing diagnostics instead of missing records.
- Compile-fail fixtures for exported module call graphs that reference inline asm, runtime helpers, or static-frame-only storage in ways the relocation model cannot describe.
- Script checks that demo `42` still has ordinals and nonempty relocations, and add a new artifact-only fixture if rodata relocation needs a visible compiled proof.
- Full `zig build test`, `section-marker-test`, `emu-test`, `e2e`, and `vice-test` should remain the gate.

## Boundaries

- No runtime loader or relocation patch application.
- No dynamic calls or generated import stubs.
- No REU module cache or disk streaming.
- No C64 OS byte-scanning strategy; relocation metadata stays compiler-emitted and label-driven.
