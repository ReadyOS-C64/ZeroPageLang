# Memory Model

M0 reserves the default `prg_kernal` layout from the spec:

- `$0801-$080C`: BASIC `SYS 2061` stub.
- `$080D+`: generated code.
- `$FB/$FC`: compiler-owned zero-page pointer for console screen/color RAM writes.
- `$FD/$FE`: compiler-owned zero-page pointer for length-counted PETSCII string reads.
- `$D020`: VIC-II border color register used by `examples/border.zag64`.

Function-owned static frame storage is emitted in the PRG immediately after the owning function's generated code section. This includes scalar locals/params, struct fields, mutable string buffers, fixed-size local arrays, hidden loop/payload slots, and storage-backed return records. The storage still has static lifetime and is still non-reentrant; the placement is now colocated so future loadable modules can keep function code and its private frame storage together.

Compiler scratch, call-argument temps, and runtime state remain in the global tail area after generated code and helpers. Module-scope string constants and module-scope fixed scalar array constants are emitted in source-module-owned rodata groups in the same tail region. Fixed array v1 keeps each array at or below 255 bytes so the generated 6502 indexed addressing can stay simple.

Generated assembly includes `zag64_section_begin` / `zag64_section_end` markers for code, static frame storage, compiler scratch, runtime data, and module rodata. These markers make ownership observable for tests and `.z64map.json` output. Function static-frame markers now correspond to physical placement next to the owning function. RoData markers now use source-module owners such as `module:main` and imported aliases instead of one flattened owner.

`zag64c compile` emits `out.prg.z64map.json` from the generated assembly markers and 64tass label file. The map is not a linker input yet; it records section ownership and concrete addresses so future stack, REU, heap, and module work can validate memory ownership without reverse-engineering assembly.

Main-source `zag64_options` may now declare a future software stack region with `.stack = .{ .base = ..., .size = ... }`. The region is validated for nonzero size and 64K address-space fit, but no storage is allocated there yet. The current ABI remains static-only; `.stack` and `.auto` frame policies are deliberately rejected until scalar stack codegen exists.

When a function selects `.stack`, the compiler computes an internal scalar frame layout as a validation step before rejecting codegen. Frame-relative offsets increase from zero and describe only future stack storage for scalar params, locals, hidden scalar captures, and compiler scratch. These offsets are not concrete C64 addresses, are not emitted to `.z64map.json`, and do not change generated PRG bytes for `.static` programs.

64tass reserves double-underscore symbol names, so M0 emits `zag64_test_exit` as the assembly label for the test-exit concept.

Inline asm memory writes are explicit programmer side effects. Zag64 preserves CPU registers and flags around inline asm, but it does not try to sandbox writes to RAM, I/O, zero page, or ROM-visible addresses.
