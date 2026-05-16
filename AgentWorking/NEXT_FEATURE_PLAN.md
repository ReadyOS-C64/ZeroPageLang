# Next Feature Plan: Mounted Disk Module Load Proof

## Recommendation

The first `z64.module.loadFromDisk("id", "filename")` implementation now has parser/lowering support, staging-buffer validation, generated disk-payload PRG output, KERNAL `SETNAM`/`SETLFS`/`LOAD` codegen, REU proxying, relocation patching, host failure-path coverage, and VICE-visible fallback behavior.

The next DLL-roadmap slice should remove the remaining testing weakness: prove a successful KERNAL disk load under VICE using a mounted generated module file, without relying on embedded `z64.module.load` fallback.

## Proposed Surface

No new source syntax is required. Reuse the current API:

```zig
const z64 = @import("z64");

if (z64.module.loadFromDisk("enemy_runtime", "enemyrt")) {
    const maybe = z64.module.call("enemy_runtime", "tick", .{5});
}
```

The difference is in tooling and tests: the generated `.z64mod.disk.prg` should be made visible to VICE as the requested KERNAL filename, and the demo should fail visibly if `loadFromDisk` returns `false`.

## Tests To Add

- Unit or script tests that the generated disk payload can be copied or packaged under the exact filename used by `loadFromDisk`.
- VICE harness support for either attaching the build directory as a disk device or creating/attaching a D64 containing the generated payload file.
- A dedicated small demo that calls `loadFromDisk` with no embedded fallback, then calls a relocated dynamic export and sets border `5`.
- VICE assertions for visible `DISK LOAD OK`, border `5`, loaded-window jump-table byte, and a dynamic-call result that can only happen after successful disk loading.
- Host tests should continue to cover deterministic KERNAL-load failure unless a host disk provider is added deliberately.
- Full `zig build test`, `section-marker-test`, `emu-test`, `e2e`, `vice-test`, and `git diff --check` remain the gate.

## Boundaries

- No dependency resolver.
- No multi-module registry.
- No UCI/Ultimate direct loading.
- No banking or ROM-under-RAM execution.
- No persistent mutable module state.
- No lazy loading; disk load remains explicit.
- Do not remove the embedded `z64.module.load` path; it remains the controlled in-memory loader and fallback for non-disk tests.
