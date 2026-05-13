# Testing

M0 test layers:

- Zig unit tests for diagnostics, source loading, tool discovery, PRG helpers, and host memory loading.
- Negative Zig64 semantic tests for valid Zig syntax rejected by the target subset, such as `@import("std")`, `defer`, and unsupported integer widths.
- First vertical slice assembly generation for `examples/border.zig64`.
- Optional 64tass assembly when `64tass` is available through env, local tooling, or `PATH`.

Current small-demo coverage:

- `examples/small/01_border.zig64`: C64 border register write.
- `examples/small/02_flow.zig64`: `u8`, `while`, `+=`, `if/else`, screen chars/text.
- `examples/small/03_functions.zig64`: positional params, scalar returns, nested calls, bool branch.
- `examples/small/04_types.zig64`: `u8`, `i8`, `bool`, `u16`, `i16`, `usize`.
- `examples/small/05_struct_fields.zig64`: fixed-field struct initializer and field reads.
- `examples/small/06_module_main.zig64`: local `.zig64` module import and dotted module calls.
- `examples/small/07_loop_control.zig64`: `break`, `continue`, and observable loop counters.
- `examples/small/08_assignment_math.zig64`: plain assignment, `-=`, and binary subtraction.
- `examples/small/09_console_scroll.zig64`: Zig-style tuple formatter arguments, stream-style console printing, newline/wrap/scroll, format placeholders, and CIA-backed sleep.
- `examples/small/10_inline_asm.zig64`: inline 6502 assembly, block-local labels, branch rewriting, external KERNAL `JSR` preservation, and `@name` access to byte params/locals.
- `examples/small/10_console_scroll_human.zig64`: human-paced console scroll using frame waits between lines.
- `examples/small/11_strings_petscii.zig64`: module-scope PETSCII string constants, compile-time `++`, length-counted console output, KERNAL `CHROUT`, and KERNAL `SETNAM`.
- `examples/small/12_mutable_strings.zig64`: fixed-capacity mutable string buffers, runtime append, string assignment from `++`, console output, KERNAL `CHROUT`, and KERNAL `SETNAM`.
- `examples/small/13_string_controls.zig64`: explicit PETSCII/ASCII byte contexts, `\xNN`, multiline strings, and compile-time PETSCII control constants.
- `examples/small/14_keyboard_input.zig64`: PETSCII keyboard polling, buffered wait/read behavior, key constants, and VICE keyboard input automation.
- `examples/small/15_array_lookup.zig64`: module-scope lookup tables, mutable local byte arrays, word arrays, `.len`, indexed mutation, and visible lookup output.

Fast host coverage:

- `zig build test` lowers every small demo and checks for expected assembly features.

Host 6502/6510 emulation:

- `zig build emu-test` runs the pure Zig unit tests first, then compiles selected Zig64 fixtures through `zig64c` and 64tass.
- The generated PRGs are loaded into a Peddle-backed host 6510 runner without launching VICE.
- The runner starts at the `main` label, stops at `zig64_test_exit` or explicit `test6502` pass/fail hooks, and asserts screen RAM, border color, KERNAL output, and test hook observations.
- Host hooks currently stub KERNAL `CHROUT` `$ffd2`, queued `GETIN` `$ffe4`, and `SETNAM` `$ffbd`, and provide deterministic reads for `$dc04` and `$d012` so sleep loops terminate.
- Pure language fixtures live under `tests/fixtures/emu/lang/pass/` and use only `@import("test6502")`, not `c64`. They assert compiler-output behavior for scalar locals and assignment, local `const`, inferred scalar locals, boolean values, `!`, short-circuit `and`/`or`, byte and word expressions, unsigned multiplication, unsigned bitwise masks, unsigned shifts, scalar expression-valued `if`, limited scalar block expressions, scalar discard statements, fixed-size scalar arrays and indexed element mutation, `u16`/`i16`/`usize` math, scalar equality/inequality, unsigned ordered comparisons, function calls/parameters/returns, nested call expressions, local imports and namespace aliases, `if`/`else if`/`while`/`break`/`continue`, helper returns, simple struct fields and expression-valued initializers, string literals and compile-time concat, Zig multiline-string comment-line skipping, and inline asm register/local behavior.
- Compile-negative fixtures live under `tests/fixtures/emu/lang/fail_compile/` and must include a `// zig64-emu-error: ...` marker that matches the expected diagnostic substring.
- Runtime-negative fixtures live under `tests/fixtures/emu/lang/fail_runtime/` and must fail through a `test6502` assertion or explicit fail hook.
- C64-facing emulator smoke fixtures live under `tests/fixtures/emu/smoke/`; the runner also keeps the `examples/small/` host-emulated smoke checks.
- `tests/fixtures/emu/smoke/keyboard_input.zig64` covers PETSCII keyboard polling, blocking buffered keypress reads, `c64.key.*` comparisons, and the host runner keyboard queue.
- `tests/fixtures/emu/lang/pass/arrays.zig64` covers local and module fixed scalar arrays, `.len`, literal/runtime indexing, bool/signed/unsigned/word element types, mutation, compound assignment, calls, returns, scalar `if`, and scalar block expressions.
- `zig build emu-test` reports separate counts for language pass, language compile-fail, language runtime-fail, and smoke cases. Current language pass fixtures contain more than 650 pure `test6502.expect*` assertions, plus lower-level hook checks for hits, snapshots, and pass/fail behavior.
- The coverage map in `AgentWorking/ZIG_BEHAVIOR_EMU_COVERAGE.md` tracks the pinned Zig 0.16 behavior-test checkout and the RepoQL-indexed upstream `github://ziglang/zig/test/behavior/**` inventory.

Assembler-backed integration:

- `zig build e2e` runs `scripts/verify_small_demos.sh --skip-build`.
- The script compiles every small demo to a `.prg` through `zig64c` and 64tass.
- `zig64c compile` verifies each PRG load address is `$0801`.

Optional VICE integration:

- `scripts/verify_small_demos.sh --vice` compiles the small demos, generates VICE plans, and asserts visible screen text for demos 02 through 15. Demo 14 also injects PETSCII key bytes through the VICE task harness.
- Current value checks also assert visible hex output such as `TOTAL=06`, `U16=0400`, `X=05`, and `TOTAL=07`.
- The console-scroll VICE smoke asserts scrolled output including `LINE 1C`, `LINE 1D`, and `DONE 1E`.
- The PETSCII string VICE smoke asserts `STRING DEMO`, `HELLO, WORLD`, `CONSOLE PUTS OK`, `KERNAL CHROUT OK`, and `SETNAM OK`.
- The mutable string VICE smoke asserts `MUTABLE STRING DEMO`, `HELLO, MUTABLE OK`, `RUNTIME APPEND`, `KERNAL BUFFER OK`, and `BUFFER SETNAM OK`.
- The string-controls VICE smoke asserts `CONTROLS DEMO`, `REVERSE`, `RAW BYTE: A`, `BUFFER`, and `ASCII PROXY: OK`.
- The array-lookup VICE smoke asserts `ARRAY DEMO`, `LOOKUP 04 07 09`, `WORD 0101`, and `ARRAY OK`.
- The border-only demo remains covered by assembler integration and the generic border VICE plan.
