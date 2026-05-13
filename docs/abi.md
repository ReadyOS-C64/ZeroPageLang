# ABI

M0 emits a fixed startup stub and a simple `RTS` return path.

Current temporary call ABI:

- Functions are emitted as 6502 subroutines and return with `RTS`.
- Function parameters are stored in static slots named `function_param`; byte-sized params use `.byte` slots and word-sized params use `.word` slots.
- `u8`, `i8`, and `bool` return values are returned in `A`.
- `enum(u8)` values are one-byte tags and use the same `A`/static byte slot convention as `u8`, while keeping type checks in Zag64 lowering.
- `u16`, `i16`, and `usize` return values are returned as low byte in `A` and high byte in `X`.
- Callers evaluate argument expressions into compiler-owned scratch words named `zag64_call_arg_N`, then copy the needed low byte or full word into the callee's static parameter slots before `JSR`. Nested calls use deeper scratch slots while the outer call's pending argument values remain intact.
- Locals are static slots named `function_local`.
- `u16`, `i16`, and `usize` locals are reserved as `.word` slots and support the current simple expression grammar for initialization, assignment, `+=`, `-=`, `*=`, `&=`, `|=`, `^=`, `<<=`, `>>=`, `+`, `-`, unsigned `*`, and unsigned bitwise/shift operators.
- Fixed-size local arrays are static slots named `function_array`. Byte-sized scalar and enum arrays are contiguous bytes. Word-sized scalar arrays store each element as low byte then high byte. Module-scope `const` arrays are emitted as `zag64_arr_name` byte tables and use the same byte/word layout.
- Literal array indices lower to direct label offsets. Runtime indices use `,Y` indexed addressing; word-array indices are doubled before indexing. There are no runtime bounds checks in v1, and each array is limited to 255 bytes so these simple addressing paths stay valid.
- Array values are storage, not standalone by-value ABI values. Arrays are not accepted as params, returns, assignment RHS values, or call arguments; only scalar element reads flow through `A` or `A`/`X`. Arrays embedded inside structs are copied as part of exact-type struct copies.
- `for` loops reserve a hidden static word counter named `function_for_N_index`. Captured array payloads and optional index captures are static slots named like ordinary locals; payloads are read-only scalar copies, and index captures are `usize` words. `for (array, 0..)` and `for (0..array.len)` use the array's fixed length, and all v1 loop counts stay within the same 255-byte array/indexing limit.
- Scalar `switch` expressions and statements evaluate the operand once into the compiler-owned scratch word `zag64_switch_value`, then compare prong selectors in source order. Byte, bool, and enum switches use the low byte; word-sized switches use low byte plus high byte. Switch helper labels use the internal scratch-label namespace so stable structural labels such as `if_N`, `while_N`, and `for_N` do not move.
- Struct-like locals, params, and return slots are flattened to static storage named by field path, such as `function_game_move_count`, `function_game_board_cells`, and `function_game_history`. Nested struct fields are flattened recursively. Fixed array fields use the same byte/word element layout as local arrays.
- Limited struct values are implemented as exact-type flattened copies. A caller copies each flattened field into `callee_param_field` slots before `JSR`; a struct-returning function writes `function_return_field` slots; the caller copies those slots into the destination local or assignment target. Same-type local initialization and assignment copy the same flattened byte/word/array fields. There is no pointer identity, stack lifetime, dynamic address, or layout-compatible conversion between different struct names.
- Addition/subtraction and bitwise binary expressions currently use a compiler-owned static scratch word `zag64_math_tmp`; byte operations use the low byte.
- Multiplication uses compiler-owned static scratch words `zag64_mul_lhs`, `zag64_mul_rhs`, and `zag64_mul_result`, plus a generated `zag64_mul16` helper. The helper treats operands as unsigned 16-bit values and returns the low 16 bits in `A`/`X`; byte contexts store only `A`.
- Shifts use compiler-owned static scratch bytes/words `zag64_shift_count` and `zag64_shift_value`, plus generated `zag64_shl16` and `zag64_shr16` helpers when a program uses `<<`, `>>`, `<<=`, or `>>=`. The helpers treat the input as an unsigned 16-bit value, loop once per runtime count, and return the shifted low 16 bits in `A`/`X`; byte contexts store only `A`.
- Comparison expressions materialize `false` as `A=0` and `true` as `A=1`. Byte comparisons use the low byte of `zag64_math_tmp`; word comparisons compare `X` high byte first and `A` low byte second, preserving unsigned 16-bit ordering for `u16` and `usize`.
- Short-circuit `and`/`or` expressions also materialize `false` as `A=0` and `true` as `A=1`, but use branch control flow so the right-hand side is not evaluated when the left-hand side determines the result.
- Hex screen output currently uses a compiler-owned static scratch byte `zag64_hex_tmp`.
- Console output uses static cursor bytes `zag64_console_x` and `zag64_console_y`, a temporary character byte, and zero-page pointer `$fb/$fc` while writing to screen/color RAM.
- Module-scope string constants are emitted as fixed-length PETSCII byte tables. Console and KERNAL string helpers pass length in `A` and read bytes through zero-page pointer `$fd/$fe`.
- Mutable string buffers are static slots named `function_name_len` plus `function_name_data`. The length is one byte, capacity is fixed at compile time, and append truncates when the buffer is full.
- Runtime string append uses `$fb/$fc` as destination pointer, `$fd/$fe` as source pointer, and compiler-owned static scratch bytes for source length, destination length, capacity, and loop index.
- `c64.kernal.setName` lowers to KERNAL `SETNAM` with `A=len`, `X/Y=ptr`, and `JSR $ffbd`; strings are not NUL-terminated by default.
- `c64.keyboard.readPetscii()` lowers directly to KERNAL `GETIN` (`JSR $ffe4`) and returns the PETSCII byte in `A`, with `0` meaning no buffered key.
- `c64.keyboard.waitPetscii()` emits a helper only when used. The helper loops on `GETIN` until a nonzero byte appears, stores it in compiler-owned `zag64_keyboard_key`, loops until `GETIN` returns `0`, then returns the saved byte in `A`.
- `sleepTicks` watches the CIA1 Timer A low byte at `$dc04` and waits for it to change the requested number of times. It is a cooperative busy wait, not threading.
- `sleepFrames` watches VIC-II raster line `$d012` for frame boundaries. It is also a cooperative busy wait.
- Inline asm is emitted inside the current function. Zag64 analyzes each block for `A`, `X`, `Y`, and status flag clobbers, then emits save/restore code around the block as needed.
- External inline-asm `jsr` targets are treated as clobbering all registers and flags. Inline-asm labels are rewritten to generated block-local 64tass labels, so repeated source labels in different blocks do not collide.
- Inline asm may reference byte-sized params and locals with `@name`. The current supported storage types are `u8`, `i8`, and `bool`; these resolve to the existing static parameter/local slots.
- Inline asm may reference string storage through stable symbolic operands. `@const.data` resolves to `zag64_str_const`; `#<@const.data` and `#>@const.data` are pointer immediates; `#@const.len` is the module string's immediate byte length. `@buffer.data` and `@buffer.len` resolve to `function_buffer_data` and `function_buffer_len`. Module string constants are read-only from asm, while mutable buffer data and length are raw writable storage.
- `test6502` fixture hooks lower to generated `JSR zag64_test6502_*` labels. Each hook label emits an `RTS` stub so the PRG still assembles and can run outside the host runner, while `zig build emu-test` intercepts the `JSR` before stack/register mutation and records the pre-call CPU state. Expression-first assertions place byte results in `A`, word results in `A`/`X`, and string pointer/length observations in `$fd/$fe` plus `A` before the hook. `primeRegs` is the one hook that deliberately mutates host CPU state so restoration tests can seed known `A`/`X`/`Y`/`P` values.

This is intentionally simple and not re-entrant. It gives the first examples useful functions and modules while leaving the full `c64_static` ABI work for later milestones.

When expanding expression support, keep the ABI pressure visible. More Zig-like expression positions are welcome only when codegen preserves the relevant 6502 state: static parameter slots, `A`/`X`/`Y`, zero-page pointers, helper scratch bytes, and memory-mapped C64 registers. Prefer small compiler-owned scratch slots and focused host-emulated tests over silently relying on accidental register survival.
