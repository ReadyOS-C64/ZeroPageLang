# Next Feature Plan: Emit Section Map Metadata

## Recommendation

The next memory-roadmap slice should emit a machine-readable section map from the ownership model that now exists in assembly comments and physical function-frame placement.

This should produce a `.z64map.json`-style artifact for compiled programs without changing generated PRG behavior.

## Proposed Surface

- Keep the source language and `c64_static` semantics unchanged.
- Preserve current physical placement:
  - function code followed by that function's static frame;
  - compiler scratch, call-arg temps, runtime state, module rodata, and module array constants in the global tail.
- Record section owner, kind, address space, lifetime, label, address, and size where 64tass label output makes that observable.
- Include function-owned static frame labels such as params, locals, arrays, string buffers, aggregate fields, loop slots, payload slots, and storage-backed return records.
- Treat scalar returns as register ABI values, not static frame labels.

## Tests To Add

- Compiler/backend tests for map record shape and stable owner/kind naming.
- CLI tests that compile a small program and write the map artifact next to PRG/ASM/labels output.
- Fixtures covering main, helper functions, imported/prefixed functions, compiler scratch, runtime state, module strings, module arrays, local arrays, string buffers, aggregates, optionals, and hidden loop/payload slots.
- Compile-fail or diagnostic tests for malformed map/output options once CLI flags are added.
- A representative PRG comparison proving map emission does not change PRG bytes.
- `zig build section-marker-test`, `zig build emu-test`, and end-of-slice `zig build vice-test` with the headless VICE UI plan count.

## Boundaries

- Do not add a software stack ABI in this pass.
- Do not move module rodata, runtime state, or compiler scratch.
- Do not add REU, heap, far pointer, or dynamic module runtime behavior.
- Do not make the map a linker input yet; it is observability for the next storage and module-loader slices.

## Docs And Notes

Update `docs/abi.md`, `docs/memory-model.md`, `docs/testing.md`, `AgentWorking/REU_HEAP_MODULE_ROADMAP.md` if the staged ordering changes, and `AgentWorking/LEARNINGS.md`.
