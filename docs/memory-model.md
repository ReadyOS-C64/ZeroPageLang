# Memory Model

M0 reserves the default `prg_kernal` layout from the spec:

- `$0801-$080C`: BASIC `SYS 2061` stub.
- `$080D+`: generated code.
- `$FB/$FC`: compiler-owned zero-page pointer for console screen/color RAM writes.
- `$FD/$FE`: compiler-owned zero-page pointer for length-counted PETSCII string reads.
- `$D020`: VIC-II border color register used by `examples/border.zig64`.

Compiler-owned static storage is emitted in the PRG after generated code and helpers. This includes scalar locals/params, struct fields, mutable string buffers, fixed-size local arrays, module-scope string constants, and module-scope fixed scalar array constants. Fixed array v1 keeps each array at or below 255 bytes so the generated 6502 indexed addressing can stay simple.

64tass reserves double-underscore symbol names, so M0 emits `zig64_test_exit` as the assembly label for the test-exit concept.

Inline asm memory writes are explicit programmer side effects. Zig64 preserves CPU registers and flags around inline asm, but it does not try to sandbox writes to RAM, I/O, zero page, or ROM-visible addresses.
