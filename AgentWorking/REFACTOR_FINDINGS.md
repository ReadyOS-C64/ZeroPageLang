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
