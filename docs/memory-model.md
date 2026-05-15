# Memory Model

M0 reserves the default `prg_kernal` layout from the spec:

- `$0801-$080C`: BASIC `SYS 2061` stub.
- `$080D+`: generated code.
- `$FB/$FC`: compiler-owned zero-page pointer for console screen/color RAM writes.
- `$FD/$FE`: compiler-owned zero-page pointer for length-counted PETSCII string reads.
- `$F7/$F8`: default Zag64 software stack `sp` pointer pair.
- `$F9/$FA`: default Zag64 software stack `fp` pointer pair.
- `$DF00-$DF0A`: 17xx REU register window used by `z64.reu` raw transfer helpers when an REU is present.
- `$D020`: VIC-II border color register used by `examples/border.zag64`.

Function-owned static frame storage is emitted in the PRG immediately after the owning function's generated code section. This includes scalar locals/params, struct fields, mutable string buffers, fixed-size local arrays, hidden loop/payload slots, and storage-backed return records. The storage still has static lifetime and is still non-reentrant; the placement is now colocated so future loadable modules can keep function code and its private frame storage together.

Compiler scratch, global static-call argument temps, stack-bridge return scratch, and runtime state remain in the global tail area after generated code and helpers. Stack-to-stack bridge argument temps live inside the caller's Zag64 software-stack frame as planner-owned compiler scratch slots so arguments can be evaluated before `fp` switches to the callee frame. The current stack bridge return scratch is `zag64_stack_ret_lo` plus `zag64_stack_ret_hi` when a byte or word return must survive bridge cleanup. Module-scope string constants and module-scope fixed scalar array constants are emitted in source-module-owned rodata groups in the same tail region. Fixed array v1 keeps each array at or below 255 bytes so the generated 6502 indexed addressing can stay simple.

Raw REU helpers reserve runtime tail storage only when referenced. Transfer helpers use `zag64_reu_c64_addr`, `zag64_reu_addr`, and `zag64_reu_len` to stage register values before writing `$DF02-$DF0A`; `z64.reu.fill` also reserves `zag64_reu_fill_byte` as the repeated one-byte C64 source. These slots are emitted as runtime-owned data. REU addresses are far storage and cannot be converted into ordinary near pointers.

Named near heaps reserve user-configured C64 RAM regions through main-source `zag64_options.heaps`. Arena heaps use one cursor word. Fixed-block heaps use a cursor word plus a free-list head word; each freed fixed block stores the previous free-list head in its first two bytes. Heap regions must be nonzero, fit the 16-bit C64 address space, avoid other configured heaps, avoid the Zag64 software stack region, avoid `$0000-$07ff`, avoid `$d000-$dfff` including the REU register window, and avoid the final compiled PRG range checked after 64tass output is known. Heap runtime state is emitted only when heap APIs are referenced: per-heap cursor/free-head words plus shared allocation/free scratch such as `zag64_heap_len`, `zag64_heap_new_cursor`, and `zag64_heap_result`. Heap state and helpers are runtime-owned sections. Returned heap addresses are ordinary near pointers, not far handles.

Generated assembly includes `zag64_section_begin` / `zag64_section_end` markers for code, static frame storage, compiler scratch, runtime data, and module rodata. These markers make ownership observable for tests and `.z64map.json` output. Function static-frame markers now correspond to physical placement next to the owning function. RoData markers now use source-module owners such as `module:main` and imported aliases instead of one flattened owner.

`zag64c compile` emits `out.prg.z64map.json` from the generated assembly markers and 64tass label file. The map is not a linker input yet; it records section ownership and concrete addresses so future stack, REU, heap, and module work can validate memory ownership without reverse-engineering assembly.

Main-source `zag64_options` may now declare a Zag64 software stack region with `.stack = .{ .base = ..., .size = ... }`. The region is validated for nonzero size and 64K address-space fit. Optional `.stack.zp` metadata can override the default `sp` and `fp` zero-page pointer pairs; the pairs must be two bytes wide, non-overlapping, and outside the existing `$fb-$fe` compiler/runtime pointer reservation.

When any function selects `.stack`, the compiler initializes the Zag64 software stack in normal C64 RAM before static `main` code executes, or inside stack `main` before its frame is reserved. Stack helpers called from static code use frame-relative scalar loads/stores through `(zag64_stack_fp),y`; the inline caller bridge points `fp` at the current `sp`, copies scalar arguments into the helper frame, reserves the frame, calls the helper, then releases the frame. Stack callers invoking static helpers copy scalar arguments into the callee's static parameter slots, save the caller `fp` pair temporarily on the Zag64 software stack, advance `sp` by two bytes, call the static helper, pop/restore `fp`, and reload any scalar return from compiler scratch. Stack callers invoking stack helpers save arguments in caller-frame scratch, save the caller `fp` pair on the Zag64 software stack, switch `fp` to the callee frame base, reserve the callee frame, call the helper, release the callee frame, then pop/restore the caller `fp`. The stack grows upward from `.stack.base`; `sp` points to the next free byte and `fp` points to the active frame base. Frame-relative offsets increase from zero and cover scalar params, scalar locals, hidden scalar captures, and compiler scratch. These offsets are internal compiler metadata, not `.z64map.json` section records.

Executable Zag64 software-stack code is checked before each stack reservation. Main prologues, stack-helper frames, bridge-saved `fp` pairs, and nested stack-call frames verify that the resulting next-free `sp` does not exceed `.stack.base + .stack.size`. Overflow branches through a nearby guard label to `zag64_stack_overflow_trap`, which executes `BRK` and loops. Host runtime-fail fixtures treat that BRK as a clean expected failure; normal pass fixtures and VICE demos must never reach it.

64tass reserves double-underscore symbol names, so M0 emits `zag64_test_exit` as the assembly label for the test-exit concept.

Inline asm memory writes are explicit programmer side effects. Zag64 preserves CPU registers and flags around inline asm, but it does not try to sandbox writes to RAM, I/O, zero page, or ROM-visible addresses.
