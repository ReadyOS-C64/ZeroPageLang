# Next Feature Plan: Non-Executing Module Relocation Simulator

## Recommendation

The module lane now has JSON and binary sidecars, export ordinals, `abs16`/`lo8`/`hi8` relocation records, and validated loader-window/REU-cache requirements. The next slice should prove relocation application off-target before adding any C64 runtime loader.

Keep this as analysis/file-format work. Do not add KERNAL disk IO, UCI paths, REU module cache population, banking, runtime registry state, `z64.module.load`, or dynamic export calls yet.

## Proposed Surface

No new source syntax should be needed. Reuse:

```zig
pub const zag64_options = .{
    .modules = .{
        .load_window = .{ .addr = 0xa000, .size = 0x1000 },
        .reu_cache = .{ .addr = 0x020000, .size = 0x010000 },
    },
};
```

Add a compiler-side or script-side simulator that reads the generated `.z64mod` metadata, copies the jump-table-first payload into an in-memory image at `.load_window.addr`, applies relocation records against that image, and writes a deterministic report or sidecar for tests.

## Tests To Add

- Unit tests for applying `abs16`, `lo8`, and `hi8` relocations to a window image at different page-aligned bases.
- Sidecar tests proving relocation application changes only the expected operand bytes and leaves payload bytes otherwise unchanged.
- Compile-fail or simulator-fail fixtures for relocation targets outside the selected payload, payloads larger than the configured window/cache, missing loader metadata when simulation is requested, and unsupported relocation kinds.
- E2E/script checks for demos `42`, `43`, and `44`, including a relocated window image/report.
- Full `zig build test`, `section-marker-test`, `emu-test`, `e2e`, and `vice-test` remain the gate.

## Boundaries

- No runtime loader or C64 relocation patching.
- No dynamic calls or generated import stubs.
- No KERNAL/UCI disk streaming.
- No REU cache population yet; the simulator proves the metadata math first.
