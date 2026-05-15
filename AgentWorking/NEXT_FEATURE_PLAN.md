# Next Feature Plan: Source Module RoData Groups

## Recommendation

The next memory-roadmap slice should move flattened module-owned rodata from a single `owner=module:flattened` bucket toward source-module ownership groups.

This keeps the work inside colocated/static storage before moving on to stack ABI or REU runtime support.

## Proposed Surface

- Keep source semantics and PRG behavior unchanged.
- Preserve current function code/static-frame colocation.
- Preserve compiler scratch, runtime state, and call-arg temps in the global tail.
- Change module-scope strings and fixed array constants from `owner=module:flattened` toward stable module owners when import provenance is available.
- Keep static imports statically linked; this is not dynamic module loading yet.
- Update `.z64map.json` so rodata sections expose the same module owner names as assembly markers.

## Tests To Add

- Backend/CLI tests proving main-source and imported module rodata get distinct owners.
- Map tests for module string constants and fixed array constants.
- Existing section-marker tests updated to assert rodata map ownership.
- PRG comparison proving the owner metadata change does not alter bytes unless physical rodata grouping is intentionally moved.
- End-of-slice `zig build test`, `zig build section-marker-test`, `zig build emu-test`, `zig build e2e`, and `zig build vice-test`.

## Boundaries

- Do not add stack ABI, REU, heaps, far pointers, `.z64mod`, relocation, or runtime module registry behavior.
- Do not change `@import` syntax.
- Do not make `.z64map.json` a linker input.

## Docs And Notes

Update `docs/abi.md`, `docs/memory-model.md`, `docs/testing.md`, `AgentWorking/REU_HEAP_MODULE_ROADMAP.md`, and `AgentWorking/LEARNINGS.md`.
