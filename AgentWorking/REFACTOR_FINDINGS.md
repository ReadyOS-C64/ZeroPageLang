# Refactor Findings

## 2026-05-13: 64tass Backend Structure Refactor

- Baseline status before edits had only unrelated dirty files: `.gitignore` and `examples/text_demo.zig`.
- Baseline PRG manifest captured 275 generated PRGs under `build/refactor-baseline/pre/prg.sha256`.
- No behavior bugs were intentionally fixed during this pass.
- The first safe split kept behavior-bearing lowering methods on `Emitter` and extracted low-risk backend support modules:
  - `src/codegen/tass64.zig`: public facade preserving `emitProgram`.
  - `src/codegen/tass64/emitter.zig`: orchestration and existing lowering methods.
  - `src/codegen/tass64/bindings.zig`: binding, array reference, address target, and string source data shapes.
  - `src/codegen/tass64/types.zig`: stateless scalar/array/switch/layout helpers.
  - `src/codegen/tass64/runtime.zig`: literal runtime routine emission and C64 address helpers.
  - `src/codegen/tass64/expr.zig`: backend operator enums.
  - `src/codegen/tass64/inline_asm_emit.zig`: inline-asm mnemonic classification.
- Deferred follow-up: split `Emitter` methods further by statement, expression, storage, C64 runtime call-sites, and `test6502` hook emission only as additional byte-preserving moves. Avoid combining that extraction with optimization or bug fixes.
- Final verification passed with all required suites, and the post-refactor 275-entry PRG manifest matched the baseline exactly.

## 2026-05-14: Second Safe Refactor Before Optimization

- Baseline status before edits again had only unrelated dirty files: `.gitignore` and `examples/text_demo.zig`.
- Baseline verification passed through the full PRG-producing suite, including host emu, small demos, sample apps, and optional VICE automation. The round2 baseline captured 275 generated PRGs under `build/refactor-baseline/round2/prg.sha256`.
- Added `src/codegen/tass64/pipeline.zig` as the internal seam for later optimization:
  - `emitUnoptimizedAssembly(...)` preserves the current direct 64tass backend path.
  - `finalizeAssembly(...)` is deliberately a no-op in this pass.
- Extracted more backend support without changing generated behavior:
  - `backend_tests.zig`: backend unit tests imported by the facade.
  - `test6502_emit.zig`: test hook labels, calls, string labels, and stubs.
  - `inline_asm_emit.zig`: inline asm instruction emission and operand rewriting.
  - `storage.zig`: static slot emission, string/array constants, array data, struct/array copies, and storage-scan helpers.
- Deferred follow-up: expression and statement lowering remain on `Emitter` because that is the likely optimization hotspot. Split them only when there is a concrete optimizer-facing design, and keep any split byte-preserving.
- No suspicious output or known codegen bug was fixed in this pass. The only implementation wrinkle was avoiding Zig inferred-error-set cycles by having recursive extracted storage helpers call sibling functions directly rather than routing through `Emitter` wrappers.
- Final verification passed with all required suites and optional VICE paths. The post-refactor 275-entry PRG manifest under `build/refactor-after/round2/prg.sha256` matched the round2 baseline exactly.

## 2026-05-14: Third Safe Refactor Before Optimization

- Baseline status before edits again had only unrelated dirty files: `.gitignore` and `examples/text_demo.zig`.
- Baseline verification passed through the full PRG-producing suite, including host emu, small demos, sample apps, and optional VICE automation. The round3 baseline captured 275 generated PRGs under `build/refactor-baseline/round3/prg.sha256`.
- Added `src/codegen/tass64/optimizer.zig` as the explicit optimizer insertion point. Its `finalizeAssembly(...)` is deliberately a no-op and is called through `pipeline.finalizeAssembly(...)`.
- Extracted C64-facing builtin call-site emission into `src/codegen/tass64/c64_emit.zig`: console, string buffers, KERNAL strings, keyboard helpers, screen/color helpers, hex display, and sleep calls.
- Kept core statement dispatch and expression lowering on `Emitter`. This should be the last behavior-preserving reshuffle before optimizer work; future optimizer commits may intentionally change output, but only with targeted tests and PRG delta review.
- Mid-refactor verification passed `zig build test` and `zig build emu-test` with unchanged emu counts.
- Final verification passed with all required suites and optional VICE paths. The post-refactor 275-entry PRG manifest under `build/refactor-after/round3/prg.sha256` matched the round3 baseline exactly.
