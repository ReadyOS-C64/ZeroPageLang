# Memory Model

M0 reserves the default `prg_kernal` layout from the spec:

- `$0801-$080C`: BASIC `SYS 2061` stub.
- `$080D+`: generated code.
- `$FB/$FC`: compiler-owned zero-page pointer for console screen/color RAM writes.
- `$FD/$FE`: compiler-owned zero-page pointer for length-counted PETSCII string reads.
- `$D020`: VIC-II border color register used by `examples/border.zag64`.

Compiler-owned static storage is emitted in the PRG after generated code and helpers. This includes scalar locals/params, struct fields, mutable string buffers, fixed-size local arrays, module-scope string constants, and module-scope fixed scalar array constants. Fixed array v1 keeps each array at or below 255 bytes so the generated 6502 indexed addressing can stay simple.

Generated assembly includes comment-only `zag64_section_begin` / `zag64_section_end` markers for code, static frame storage, compiler scratch, runtime data, and flattened module rodata. These markers make ownership observable for tests and future map output, but they do not move storage yet. Static locals, params, helper scratch, and module constants remain in the current emitted order.

64tass reserves double-underscore symbol names, so M0 emits `zag64_test_exit` as the assembly label for the test-exit concept.

Inline asm memory writes are explicit programmer side effects. Zag64 preserves CPU registers and flags around inline asm, but it does not try to sandbox writes to RAM, I/O, zero page, or ROM-visible addresses.
