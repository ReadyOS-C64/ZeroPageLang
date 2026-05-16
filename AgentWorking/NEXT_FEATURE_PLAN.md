# Next Feature Plan: Loader Window Design Before Runtime Loading

## Recommendation

The module lane now has metadata sidecars, a binary `.z64mod` skeleton, stable export ordinals, jump-table order, `abs16` relocation discovery, and split `lo8`/`hi8` relocation records for immutable module rodata address immediates. The next slice should design and validate the first loader window contract before any code copies modules into RAM.

Keep the next slice mostly file-format and diagnostics oriented. Do not add KERNAL disk IO, UCI paths, REU module cache allocation, relocation application, registry state, or dynamic export calls until the RAM window, relocation bounds, and dependency surface are locked down.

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

Add compiler/linker metadata for a future load window, likely under `zag64_options.modules`, without changing runtime behavior yet:

```zig
pub const zag64_options = .{
    .modules = .{
        .load_window = .{ .addr = 0xa000, .size = 0x1000, .page_aligned = true },
        .reu_cache = .{ .addr = 0x020000, .size = 0x010000 },
    },
};
```

This should validate page alignment, nonzero sizes, C64 address fit, REU 16 MB fit, reserved-region overlap, stack/heap overlap, and payload size fit for generated `.z64mod` payloads. If source metadata feels premature, first implement the same checks as CLI/linker options and record the source shape as planned.

## Tests To Add

- Unit tests for load-window metadata parsing and validation.
- Unit tests that selected `.z64mod` payload length, jump table length, section ranges, and relocation payload offsets all fit inside the configured window.
- Compile-fail fixtures for non-page-aligned windows, reserved memory overlap, payload too large, REU cache overflow, and unsupported module dependency shapes.
- Script checks that demos `42` and `43` still emit ordinal and relocation records while a module with an undersized window fails clearly.
- Full `zig build test`, `section-marker-test`, `emu-test`, `e2e`, and `vice-test` remain the gate.

## Boundaries

- No runtime loader or relocation patch application.
- No dynamic calls or generated import stubs.
- No KERNAL or UCI disk streaming.
- No REU cache population yet; this is a checked contract for the later loader.
