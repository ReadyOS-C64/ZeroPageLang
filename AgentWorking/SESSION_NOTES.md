# Session Notes

- Read the full Markdown spec and implemented M0 plumbing.
- User requested a sibling `../zeropage-tooling` checkout for dependencies.
- VICE harness reference is a sibling `../agenticdevharness/tools/vice_tasks_dotnet` checkout, overrideable with `ZEROPAGE_VICE_TASKS`.
- Parser pivot: use Zig's own `std.zig.Ast.parse` as the authoritative syntax gate, then lower only the ZeroPage-supported subset into `src/ast.zig`.
- Current accepted subset includes no-arg `fn`/`export fn`, `u8` locals, no-arg function calls, `while (x < number)`, `if (x == number) else`, `+=`, string literals, char literals, `c64.vic.border`, `c64.screen.clear`, `putsAt`, and `putAt`.
- Vendored Zig 0.16.0 `lib/std/zig` parser/frontend support subtree under `third_party/zig-parser/std-zig/` per user guidance, replacing the earlier too-skinny three-file reference.
- Text demo verification: `examples/text_demo.zp64` compiles to `build/text_demo.prg` at load address `$0801`, size 912 bytes. VICE automation run `logs/vice_auto_20260512_155350` succeeded, asserting `ZEROPAGE TEXT DEMO` and `IF BRANCH OK` on screen.
- Negative tests added for Zig-valid but ZeroPage-invalid source: `@import("std")` and `defer`; async is rejected by Zig 0.16 syntax itself, so defer is the current valid-Zig unsupported control-flow example.
- Core demo slice added: `examples/core_demo.zp64` imports `examples/math_demo.zp64`, calls module functions with parameters, receives `u8`/`bool` returns, stores `u16`/`i16`/`usize` constants plus an `i8`, lowers a tiny struct initializer into static fields, uses `while`/`if`, and writes screen text/chars.
- Temporary ABI now uses static parameter/local slots and returns scalar values in A. This is not re-entrant but is enough for early C64-oriented examples.
- Latest VICE automation run `logs/vice_auto_20260512_161705` succeeded for `build/core_demo.prg`, asserting `CORE LANGUAGE DEMO`, `MODULE PARAM RETURN`, and `BOOL IF OK`.
- Small demo suite added under `examples/small/` to keep feature coverage fast and focused: border, flow control, function calls/returns, scalar type storage, struct fields, and local modules.
- `zig build test` now lowers every small demo and checks assembly features. `zig build e2e` compiles all six small demos through 64tass via `scripts/verify_small_demos.sh --skip-build`.
- Optional VICE small-demo run succeeded for visible-output demos:
  - flow: `logs/vice_auto_20260512_162112`
  - functions: `logs/vice_auto_20260512_162125`
  - types: `logs/vice_auto_20260512_162136`
  - struct fields: `logs/vice_auto_20260512_162148`
  - module import: `logs/vice_auto_20260512_162200`
- Codegen branch fix: generated `if`/`while` now uses a short conditional branch to a nearby label plus `jmp` around long blocks, avoiding 6502 branch-range failures caught by the small demos.
- Added `c64.screen.hexAt` and `c64.screen.hex16At` to make demo variables observable in VICE instead of merely computing and discarding values.
- Updated existing small demos and `examples/core_demo.zp64` to print computed variables and struct fields. Latest core demo VICE run: `logs/vice_auto_20260512_164026`.
- Added `examples/small/07_loop_control.zp64` for `break`/`continue` and `examples/small/08_assignment_math.zp64` for assignment, `-=`, and binary subtraction.
- Latest optional small-demo VICE run succeeded for all eight small demos with visible value assertions. New run IDs:
  - flow: `logs/vice_auto_20260512_163857`
  - functions: `logs/vice_auto_20260512_163909`
  - types: `logs/vice_auto_20260512_163920`
  - struct fields: `logs/vice_auto_20260512_163932`
  - module import: `logs/vice_auto_20260512_163944`
  - loop control: `logs/vice_auto_20260512_163955`
  - assignment math: `logs/vice_auto_20260512_164007`
- Added stream-style `c64.console.print` with `\n`, cursor advance, line wrap, bottom-row scrolling, `{s}`, `{x}`, and `{x16}` placeholders.
- Added `c64.time.sleepTicks(ticks)`, implemented as a busy wait watching CIA1 Timer A low byte `$dc04`.
- Added `examples/small/09_console_scroll.zp64`; latest optional small-demo VICE run succeeded for all nine demos. Console scroll run: `logs/vice_auto_20260512_164553`.
- Added ZeroPage inline assembler using `asm { ... }` syntax via a preparser that extracts blocks, rewrites placeholder calls for Zig parser validation, and lowers the placeholders back into `inline_asm` AST statements.
- Inline asm v1 accepts 6502/6510 instructions, operands, comments, blank lines, and block-local labels. Directives, macros, data declarations, stack-mutating instructions, `rts`/`rti`/`brk`, duplicate labels, nonlocal jumps, and too-far branches are rejected.
- Inline asm codegen rewrites labels to generated per-block 64tass labels and saves/restores clobbered `A`, `X`, `Y`, and flags. External `jsr` targets such as `$ffd2` are assumed to clobber everything.
- Added `examples/small/10_inline_asm.zp64` for border writes, a local label loop, and KERNAL `CHROUT` preservation before returning to ZeroPage screen output.
- Captured inline assembler design, constraints, diagnostics, and testing contract in `docs/inline-assembler.md`.
- Extended inline asm with `@name` operands for byte-sized params and locals (`u8`, `i8`, `bool`). Codegen rewrites these to the generated static slot labels after validating scope and type.
- Added `c64.time.sleepFrames(frames)`, implemented by watching VIC-II raster register `$d012`, and `examples/small/10_console_scroll_human.zp64` for human-paced scrolling. Launched interactively in VICE as process 82775.
- Clarified README and `third_party/zig-parser/README.md`: the vendored `std-zig/` tree is a byte-for-byte Zig 0.16.0 `lib/std/zig` reference copy, not compiled by the active build, while `zp64c` uses the host Zig `std.zig.Ast.parse` front door before ZeroPage lowering and 64tass codegen.
- Verified C64 KERNAL filename APIs use pointer plus length through `SETNAM`, not implicit NUL termination. ZeroPage string constants now follow that model: module-scope `const name = "text";` lowers to fixed-length PETSCII bytes with no automatic trailing zero.
- Added `src/petscii.zig` for ASCII-source to PETSCII encoding. Lowercase source normalizes to uppercase PETSCII for now; `\n` and `\r` encode as `$0d`.
- Added `c64.console.puts(string_constant)`, `{s}` formatting from string constants, `c64.kernal.puts(string_constant)`, and `c64.kernal.setName(string_constant)`.
- Important implementation fix: console string output must not use the same zero-page pointer as `consolePutChar`, because `consolePutChar` repoints `$fb/$fc` to screen/color rows. String reads now use `$fd/$fe`.
- Added `examples/small/11_strings_petscii.zp64` and VICE assertions for `STRING DEMO`, `HELLO WORLD`, `CONSOLE PUTS OK`, `KERNAL CHROUT OK`, and `SETNAM OK`.
- Negative string diagnostics now cover unsupported `++` string concat, sentinel/slice string types, runtime string variables, unsupported escapes, and bad `{s}`/`{x}` format argument shapes.
- Latest verification: `zig build test`, `zig build asm-test`, targeted PETSCII VICE run `logs/vice_auto_20260512_185757`, and full optional VICE run through all 11 small demos ending with `logs/vice_auto_20260512_190003` all succeeded.
- Committed the first PETSCII const-string slice as `8a70394 Add PETSCII const string support`.
- Re-ran the committed baseline VICE suite before extending strings; all 11 demos passed, ending with PETSCII run `logs/vice_auto_20260512_190445`.
- Added compile-time string concat for module-scope constants, including `"hello, " ++ "world"` and concat using earlier string constants.
- Added fixed-capacity mutable string buffers with `var msg = c64.string.buffer(capacity);`, string assignment from `++` expressions, `c64.string.append`, and `c64.string.clear`.
- Mutable buffers are static `len` plus data storage; runtime append truncates at capacity and can feed console output, KERNAL `CHROUT`, and KERNAL `SETNAM`.
- Added `examples/small/12_mutable_strings.zp64`; targeted VICE run `logs/vice_auto_20260512_191311` succeeded.
- Full optional VICE run with all 12 small demos succeeded, ending with mutable string run `logs/vice_auto_20260512_191617`.
- Added 8-bit string polish: `\xNN` exact byte escapes, rejection of Unicode `\u{...}` escapes, explicit `c64.string.petscii(...)` and `c64.string.ascii(...)` compile-time contexts, simple multiline string literals, and compile-time PETSCII control constants.
- PETSCII remains default for C64-visible text; ASCII proxy strings preserve lowercase and LF newlines for future host/system protocols. All strings remain 8-bit byte data.
- Added `examples/small/13_string_controls.zp64`; targeted VICE run `logs/vice_auto_20260512_192927` succeeded.
- Full optional VICE run with all 13 small demos succeeded, ending with string controls run `logs/vice_auto_20260512_193406`.
- Added fast host 6502/6510 emulation tests with Peddle vendored under `third_party/peddle/` at commit `c23e34a7e6516b284750b8c7caaa8c41948a407a`.
- Peddle is linked only into the `zeropage_emu_tests` runner used by `zig build emu-test`; the production `zp64c` executable and normal `zig build test` path remain pure Zig.
- The host runner compiles fixtures through `zp64c` and 64tass, loads PRGs at `$0801`, starts execution at the `main` label, stops at `zeropage_test_exit` or `test6502` pass/fail hooks, and asserts screen RAM, KERNAL output, border color, and hook observations.
- Added test-only `@import("test6502")` hooks that lower to generated `JSR zeropage_test6502_*` labels with `RTS` stubs. The host runner intercepts those `JSR`s before stack/register mutation so it can inspect the pre-call CPU state.
- Current host runner stubs KERNAL `CHROUT` `$ffd2`, `GETIN` `$ffe4`, and `SETNAM` `$ffbd`; `$dc04` and `$d012` reads are deterministic so sleep loops terminate without VICE.
- Expanded `zig build emu-test` with targeted fixtures derived from Zig's behavior-test categories that ZeroPage currently supports: scalar vars/assignment, bools, calls/params/returns, local imports, control flow, struct fields, string literals/concat, mutable strings, inline asm, and C64 builtins.
- Added nested function call expression support for call arguments. Codegen now evaluates arguments into depth-indexed `zeropage_call_arg_N` scratch slots before copying them into callee static parameter slots, so same-callee nested calls such as `add(add(1, 2), add(3, 4))` preserve both outer arguments.
- Updated `c64.console.print` to use Zig-style formatter tuples (`c64.console.print("{x}", .{value});`) and broadened value-like C64 API arguments so `border`, `putAt` character values, `hexAt`, formatter `{x}`, and sleep counts can be produced by supported expressions and nested function calls.
- `zig build emu-test` now host-emulates 25 compiler-output cases, including the 13 small demos, 10 focused feature fixtures, one positive `test6502` hook fixture, and one intentional negative fixture.
- Captured the durable language-design lesson in `AgentWorking/LEARNINGS.md` and `AGENTS.md`: keep source real-Zig-shaped first, make C64/6502 constraints explicit where they narrow the subset, and treat inline asm as a named/documented exception rather than a precedent for ad hoc syntax.
- Reorganized emulator fixtures into pure language fixtures under `tests/fixtures/emu/lang/{pass,fail_compile,fail_runtime}` and C64-facing smoke fixtures under `tests/fixtures/emu/smoke`.
- Expanded `test6502` with expression-first assertions: `expectEqualU8`, `expectEqualI8`, `expectEqualBool`, `expectEqualU16`, and `expectString`. Byte/bool assertions evaluate into `A`; word assertions evaluate into `A`/`X`; string assertions pass pointer/length through `$fd/$fe` plus `A`.
- Added more than 100 pure language assertions across pass fixtures for basics, scalars, assignment, expressions, bools, control flow, functions, modules, structs, strings, and inline asm. Added compile-negative fixtures for unsupported Zig constructs and runtime-negative fixtures for deliberate assertion failures.
- Added `AgentWorking/ZIG_BEHAVIOR_EMU_COVERAGE.md` to map Zig 0.16 behavior-test areas onto ZeroPage pass, partial, or unsupported coverage.
- Imported `github://ziglang/zig` into RepoQL for broad upstream behavior-test search. The exact `0.16.0` GitHub ref was not available as a remote branch/tag, so the local pinned `../zeropage-tooling/reference/zig-0.16.0/test/behavior` checkout remains the release-pinned reference while RepoQL indexes the live upstream repository.
- Added `test6502.primeRegs` so pure host fixtures can seed known `A`/`X`/`Y`/`P` state before inline asm. Expanded inline-asm language tests for byte params, writable byte params, `u8`/`i8`/`bool` locals, register/status restoration, and external `jsr` preservation.
- Expanded string language tests for empty strings, single-byte strings, case normalization, punctuation, quotes/backslashes, tabs, embedded NULs, exact `\xNN` bytes, newline/CR mapping, chained concat, and multiline strings. Added compile-negative fixtures for bad/unicode string escapes and non-byte inline-asm operands.
- Added a Zig behavior parity sweep before new language work: char literal screen-code cases, function param/local isolation, ignored-return and void calls, helper returns from loops/branches, richer struct initializer/read cases, duplicate/empty imports, and extra scalar/assignment byte/word boundary checks.
- Updated multiline string handling to skip indented `//\\...` comment lines, matching the Zig behavior-test shape while preserving ZeroPage's PETSCII newline mapping to `$0d`.
- Tightened word-sized assignment lowering so `u16`/`i16`/`usize` plain assignment writes both low and high bytes, and widened struct initializer field values to supported expressions so `.field = helper(local)` works naturally.
- Added compile-negative parity fixtures for escaped/unicode char literals, scalar globals, string-returning functions, `**` repetition, `while ... else`, and labeled `break`/`continue`.
- Verification for this parity sweep passed: `zig build test`, `zig build e2e`, `zig build emu-test`, and `scripts/verify_small_demos.sh --skip-build --vice`. Latest VICE smoke run ended with string-controls manifest `logs/vice_auto_20260512_212450/manifest.json`.
- Extended word-sized scalar behavior so `u16`/`i16`/`usize` use `A` low byte plus `X` high byte for expression assertions and function returns. Word params and nested word-call arguments are copied through word-sized `zeropage_call_arg_N` scratch slots before `JSR`.
- Added `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` for word carry, borrow, wraparound, init/assignment, `+=`, `-=`, mixed `u16 + u8`, `i16`/`usize` storage, word params/returns, mutable word params, caller-local isolation, and same-callee nested word calls.
- Verification after the word-math expansion passed: `zig build test`, `zig build e2e`, `zig build emu-test`, and `scripts/verify_small_demos.sh --skip-build --vice`. Latest VICE smoke run ended with string-controls manifest `logs/vice_auto_20260512_213154/manifest.json`.
- Added scalar comparison expressions and idiomatic boolean conditions. ZeroPage now accepts `==`, `!=`, `<`, `<=`, `>`, `>=`, unary `!`, bare bool `if`/`while` conditions, bool-return calls as conditions, and comparison results in var init, assignment, return, call args, and `test6502.expectEqualBool`.
- Comparison codegen materializes bool results as `A=0/1`; byte comparisons use the low byte of `zeropage_math_tmp`, while word comparisons compare `X` high byte before `A` low byte for unsigned `u16`/`usize` ordering. Ordered `i8`/`i16`, ordered `bool`, integer-as-condition, and short-circuit `and`/`or` are compile-negative boundaries.
- Added pure emu language fixtures `conditions.zp64` and `comparisons.zp64`, promoted bare bool conditions and `!` out of negative coverage, and added compile-negative fixtures for the new boundaries.
- Verification for scalar comparisons passed: `zig build test`, `zig build e2e`, `zig build emu-test`, and `scripts/verify_small_demos.sh --skip-build --vice`. Latest VICE smoke run ended with string-controls manifest `logs/vice_auto_20260512_215238/manifest.json`.
- Captured the codegen-label stability lesson from scalar comparisons: internal labels introduced by expression lowering should not consume the same counter as structural statement labels like `while_N`/`if_N`. Future label-number unit failures should first be triaged as anchor stability versus behavior before changing expectations.
- Added a deeper Zig 0.16 behavior parity coverage pass before new language work. New pure emu coverage exercises stored comparison results, bool params/returns in conditions, wider function arity, ignored byte/word returns with side effects, call-as-return, `if` without `else`, `while (true)` with return/break, nested unlabeled break/continue, signed equality/storage boundaries, repeated struct instances, and extra string concat/multiline cases.
- Added compile-negative parity fixtures for local `const`, inferred locals, standalone block scopes, typed `if` expressions, direct `else if`, labeled loops, `while` continue expressions, void value/parameter calls, by-value struct assignment/return, division, remainder, and shifts. Coverage-only verification passed with `zig build test` and `zig build emu-test`.
- Added Zig-style short-circuit `and`/`or` boolean expressions with precedence `!` > comparison > `and` > `or`. Codegen uses control flow and internal scratch labels so RHS calls are skipped when the LHS determines the result, and stable structural labels remain unaffected.
- Added `tests/fixtures/emu/lang/pass/parity/control/bool_short_circuit.zp64` using `test6502.hit` counts to prove skipped RHS evaluation across var init, assignment, return, call args, `if`, and `while`. Non-bool logical operands and unsupported block-expression RHS forms are compile-negative boundaries.
- Verification after short-circuit booleans passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `git diff --check`, and `scripts/verify_small_demos.sh --skip-build --vice`. Latest VICE smoke run ended with string-controls manifest `logs/vice_auto_20260512_221015/manifest.json`.
- Added another coverage-only Zig behavior parity fixture, `zig_behavior_control_extra.zp64`, before adding direct `else if`. It deepens pure host-emulated coverage for bool params/returns, comparison results passed through calls, eight-argument scalar calls, call-as-return, ignored byte/word returns with side effects, `while (true)` return/break paths, nested unlabeled break/continue, word conditions, and short-circuit precedence. Coverage-only verification passed with `zig build test` and `zig build emu-test`.
- Added direct Zig-style `else if` syntax by lowering it to the existing nested-`if` AST shape inside the `else` body. This keeps codegen and ABI unchanged while matching the natural `if.zig` behavior-test form. Promoted `else_if_syntax` to pure pass coverage and added `else_if_expression` as the remaining compile-negative boundary for expression-valued `if`.
- Verification after direct `else if` passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `git diff --check`, and `scripts/verify_small_demos.sh --skip-build --vice`. Latest VICE smoke run ended with string-controls manifest `logs/vice_auto_20260512_222440/manifest.json`.
- Added local scalar `const` and limited inferred scalar locals. Local `const` lowers to static storage with immutable source semantics; inferred locals reuse the current scalar expression type rules and deliberately do not add comptime, block-expression, string, struct, or top-level scalar constant support.
- Added pure emu pass fixtures `local_consts.zp64` and `inferred_locals.zp64`, plus compile-negative boundaries for const mutation, const inline-asm operands, inferred strings/structs/block expressions, oversized inferred integers, and top-level scalar const references.
- Verification after local const/inference passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `git diff --check`, and `scripts/verify_small_demos.sh --skip-build --vice`. Latest VICE smoke run ended with string-controls manifest `logs/vice_auto_20260512_224737/manifest.json`.
- Added another Zig behavior parity fixture, `zig_behavior_recent_extra.zp64`, to deepen coverage for direct `else if`, short-circuit side-effect skipping, local const/inferred storage, word comparisons, ignored scalar returns, mutable params, and signed values from typed sources.
- Added scalar expression-valued `if`, including typed and inferred locals, assignment, returns, call args, nested `else if`, bool/u8/u16/usize/i8/i16 values, comparisons, short-circuit conditions, and loop/branch conditions. Branch typing is deliberately explicit: bool branches match bool, signed branches must match signed type, unsigned byte/word branches may widen, and strings/structs/block payload forms remain compile-negative.
- Verification after scalar `if` expressions passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `git diff --check`, and `scripts/verify_small_demos.sh --skip-build --vice`. Latest VICE smoke run ended with string-controls manifest `logs/vice_auto_20260512_230658/manifest.json`.
- Added another parity fixture, `zig_behavior_recent_more.zp64`, for deeper scalar `if`, local const/inference, ignored returns, and short-circuit behavior before adding the next language feature.
- Added limited scalar block expressions with `break :label scalar_expr` and scalar `_ = expr;` discard statements. Block expression bodies reuse existing statements, but locals still lower to function-static slots, so this is a Zig-shaped control-flow expression rather than full lexical scoping.
- Promoted the old inferred-block and block-RHS negatives into positive coverage, and added compile-negative boundaries for missing/wrong block breaks, incompatible block results, string/struct block results, pointer/tuple/string discards, comptime blocks, and `undefined`.
- Verification after scalar block expressions passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `git diff --check`, and `scripts/verify_small_demos.sh --skip-build --vice`. Latest VICE smoke run ended with string-controls manifest `logs/vice_auto_20260512_232409/manifest.json`.
- Added another recent-feature parity sweep in `zig_behavior_recent_more.zp64` for nested scalar block expressions, discard side effects, bool pass-through, local const/inference, and word assignment ordering.
- Added unsigned scalar multiplication with `*` and `*=` for `u8`, `u16`, and `usize`. Codegen emits a `zeropage_mul16` helper with compiler-owned scratch words and returns the low 16 bits in `A`/`X`; byte contexts keep `A`.
- Added `tests/fixtures/emu/lang/pass/parity/scalars/multiplication.zp64` for byte/word/usize multiplication, precedence, nested calls, call args, returns, assignment, `*=`, scalar `if`, block expressions, discards, byte wrap, and low-word wrap.
- Replaced the old multiply-negative fixture with sharper boundaries for signed multiplication, bool multiplication, `*=` on const, bitwise `&`, and Zig wrapping multiply forms. Division, remainder, and shifts remain compile-negative.
- Verification after scalar multiplication passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `git diff --check`, and `scripts/verify_small_demos.sh --skip-build --vice`. The emu suite reported 31 language pass, 71 language compile-fail, 5 language runtime-fail, and 24 smoke cases. Latest VICE smoke run ended with string-controls manifest `logs/vice_auto_20260512_235944/manifest.json`.
- Added another numeric parity sweep in `zig_behavior_recent_more.zp64` for nested word multiplication, scalar block expressions, and assignment ordering before adding bitwise/shift operators.
- Added unsigned scalar bitwise and shift support: `&`, `|`, `^`, unary `~`, `<<`, `>>`, and compound `&=`, `|=`, `^=`, `<<=`, `>>=` for `u8`, `u16`, and `usize`. Bitwise results widen like unsigned arithmetic; shift results keep the left operand type.
- Codegen lowers byte/word masks through `zeropage_math_tmp` and emits `zeropage_shl16`/`zeropage_shr16` helpers only when shifts are used. The shift helpers loop over runtime counts and return the low 16 bits in `A`/`X`; byte contexts keep `A`.
- Added `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` for byte/word/usize masks and shifts, precedence, compound assignments, nested calls, returns, call args, scalar `if`, block expressions, discards, and byte/word fallout behavior. Replaced the old bitwise/shift unsupported negatives with sharper boundaries for signed/bool operands, const compound assignment, oversized literal shifts, exact/saturating shift builtins, bit-counting builtins, casts, and wrapping arithmetic.
- Verification after bitwise/shift support passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `git diff --check`, and `scripts/verify_small_demos.sh --skip-build --vice`. The emu suite reported 32 language pass, 88 language compile-fail, 5 language runtime-fail, and 24 smoke cases. Latest VICE smoke run ended with string-controls manifest `logs/vice_auto_20260513_002553/manifest.json`.
- Added C64 PETSCII keyboard input helpers: `c64.keyboard.readPetscii()` lowers directly to KERNAL `GETIN`, `c64.keyboard.waitPetscii()` emits a small buffered keypress helper only when used, and `c64.key.*` exposes scalar PETSCII/control constants for comparisons without string labels.
- Added `tests/fixtures/emu/smoke/keyboard_input.zp64` with a host keyboard queue to prove nonblocking reads, blocking wait/release behavior, key constants, and C64-facing border observation. Added compile-negative fixtures for unknown key constants, non-v1 ASCII reads, and using keyboard helpers as strings.
- Verification after PETSCII keyboard input passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `git diff --check`, and `scripts/verify_small_demos.sh --skip-build --vice`. The emu suite reported 32 language pass, 91 language compile-fail, 5 language runtime-fail, and 25 smoke cases. Latest VICE smoke run ended with string-controls manifest `logs/vice_auto_20260513_005550/manifest.json`.
- Added `examples/small/14_keyboard_input.zp64` plus a VICE UI automation smoke plan that waits for prompts, injects PETSCII `A` and cursor-down through `input.sequence`, and asserts the visible read/wait success text. Verification after adding the VICE UI keyboard demo passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `scripts/verify_small_demos.sh --skip-build --vice`, and `git diff --check`; the host emu suite now reports 26 smoke cases, and the keyboard VICE manifest is `logs/vice_auto_20260513_010731/manifest.json`.
- Added fixed-size scalar arrays for `[N]bool`, `[N]u8`, `[N]i8`, `[N]u16`, `[N]i16`, and `[N]usize`. ZeroPage now accepts local `var`/`const` arrays, module-scope `const` arrays, `[N]T{ ... }`, `[_]T{ ... }`, destination-typed `.{ ... }`, `.len`, `array[index]`, and element assignment/compound assignment for supported scalar operators.
- Array v1 is deliberately storage-oriented over the static-slot ABI: no array params, returns, by-value copies, slices, pointers/address-of, sentinel arrays, nested arrays, arrays of structs/strings, concat/repetition, or runtime bounds checks. Literal out-of-bounds indexes and arrays over 255 bytes are rejected.
- Added pure language parity coverage in `zig_behavior_scalar_extra.zp64` and `arrays.zp64`, plus compile-negative fixtures for unsupported array boundaries. The local Zig 0.16 `array.zig` sweep confirms the covered slice maps to literals, `.len`, indexing, and scalar element mutation while the rest remains pointer/slice/by-value/comptime-heavy.
- Added `examples/small/15_array_lookup.zp64` with a VICE smoke plan that asserts module lookup tables, mutable local arrays, word arrays, `.len`, and visible lookup output. Verification after arrays passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `scripts/verify_small_demos.sh --skip-build --vice`, and `git diff --check`; the host emu suite reports 34 language pass, 107 language compile-fail, 5 language runtime-fail, and 27 smoke cases. Latest VICE array smoke manifest is `logs/vice_auto_20260513_020758/manifest.json`.
- Added inline asm string interop with stable symbolic operands: `@name.data`, `#<@name.data`, `#>@name.data`, `#@const.len`, and `@buffer.len`. Module string constants are read-only from asm; mutable string buffers expose raw data and length storage.
- Added unit coverage for operand rewriting and unsafe forms, compile-negative fixtures for bare strings/const writes/runtime length immediates/unknown suffixes/unknown operands, host emu smoke coverage with `test6502.expectString`, and `examples/small/16_inline_asm_strings.zp64` for visible C64/VICE coverage.
- Verification after inline asm string interop passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `scripts/verify_small_demos.sh --skip-build --vice`, and `git diff --check`. The emu suite reports 34 language pass, 112 language compile-fail, 5 language runtime-fail, and 29 smoke cases. Latest VICE inline-asm-string manifest is `logs/vice_auto_20260513_104637/manifest.json`.
- Added a coverage-only parity pass before `for` work. `zig_behavior_recent_more.zp64` now stresses recent fixed-array, `.len`, runtime indexing, block expression, discard, word shift, bitwise, and module table behavior. Added compile-negative coverage for comptime array-size expressions.
- Coverage-only verification passed with `zig build test` and `zig build emu-test`; the host emu suite reports 34 language pass, 113 language compile-fail, 5 language runtime-fail, and 29 smoke cases.
- Added limited statement-only `for` loops over fixed scalar arrays and fixed `0..N` ranges. Supported forms are `for (array) |item|`, `for (array, 0..) |item, index|`, and `for (0..N) |index|`, including `_` discards, nested loops, `break`, `continue`, module const tables, runtime indexed mutation through captured indexes, and bool/u8/i8/u16/i16/usize element arrays.
- `for` lowering uses static payload/index slots plus a compiler-owned `function_for_N_index` counter slot. Payloads are read-only scalar copies, and v1 intentionally does not provide full lexical shadowing; repeated capture names in one function should stay rejected/avoided until ZeroPage grows scoped local storage.
- Added `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64`, narrowed compile-negative `for` boundaries, and added `examples/small/17_for_array_loop.zp64` with host emu and VICE smoke coverage for table iteration, indexed mutation, range loops, and visible lookup/sum output.
- Verification after limited `for` loops passed: `zig build test`, `zig build e2e`, `zig build emu-test`, and `scripts/verify_small_demos.sh --skip-build --vice`. The emu suite reports 35 language pass, 120 language compile-fail, 5 language runtime-fail, and 30 smoke cases. Latest VICE for-loop smoke manifest is `logs/vice_auto_20260513_111015/manifest.json`.
- Added a coverage-only parity sweep before scalar `switch` work. `zig_behavior_recent_more.zp64` now stresses fixed arrays mutated through `for (array, 0..)`, `.len` range loops, nested `for` inside scalar block expressions, `_` capture discards, ignored side-effect calls, table indexing through expressions, and module string constants. Updated the Zig behavior coverage matrix to make the current `array.zig`/`for.zig` coverage and remaining boundaries more explicit.
- Added limited scalar `switch` as statement and expression control flow. Supported operands are `bool`, `u8`, `i8`, `u16`, `i16`, and `usize`; selectors are compile-time scalar constants, comma lists, or unsigned ranges. The operand is evaluated once into `zeropage_switch_value`, and helper labels use internal scratch naming so stable `if_N`/`while_N`/`for_N` anchors are not perturbed.
- Added `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64` plus compile-negative switch boundaries for missing `else`, duplicate/overlapping selectors, signed/bool ranges, payload captures, switch loops/labeled switch, incompatible/non-scalar results, enum/type switches, and non-constant selectors.
- Added `examples/small/18_switch_dispatch.zp64` with host emu and VICE smoke coverage for scalar `switch` over PETSCII key constants, range dispatch, table iteration, and visible output.
- Verification after scalar `switch` passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `scripts/verify_small_demos.sh --skip-build --vice`, and `git diff --check`. The emu suite reports 36 language pass, 132 language compile-fail, 5 language runtime-fail, and 31 smoke cases. Latest VICE switch smoke manifest is `logs/vice_auto_20260513_114503/manifest.json`.
- Added a unit-to-emu parity ratchet fixture, `unit_lowering_parity.zp64`, for behavior-bearing snippets that previously lived only inside unit tests. It mirrors the fixed-array `for` unit snippet as executable behavior, adds exact-once switch operand proofs for byte and word operands, and keeps switch selector-list/range behavior under host emulation. The audit also corrected the unit snippet's embedded expected sum from 14 to the executable value 18.
- Added another Zig behavior coverage sweep for recent array/for/switch work. `zig_behavior_recent_deeper.zp64` now covers zero-length fixed arrays, zero-iteration fixed-array/range `for`, bool statement `switch` without `else`, const-array reads, early loop breaks, discarded switch side effects, and nested switch-in-for values. Added compile-negative fixtures for const array element mutation, const array compound mutation, and duplicate switch `else`.
- Wrote `AgentWorking/NEXT_FEATURE_PLAN.md` recommending limited scalar enums as the next feature. The plan keeps v1 enums as named byte tags over the static-slot ABI, paired with scalar switch, while deferring enum reflection, payloads, methods, non-`u8` backing types, casts, enum arrays, and full Zig comptime semantics.
- Verification for this coverage/planning pass passed with `zig build test`, `zig build emu-test`, and `git diff --check`. The emu suite reports 38 language pass, 135 language compile-fail, 5 language runtime-fail, and 31 smoke cases.
- Added enum-backed composite storage: top-level `enum(u8)` declarations, enum params/returns/comparisons/switches, enum arrays, and nested flattened structs with field paths such as `game.board.cells[i]`, `game.history[i]`, and `game.move_count`.
- Added pure host-emulated language fixtures `enums.zp64`, `enum_arrays.zp64`, and `composite_structs.zp64`, plus compile-negative coverage for enum backing/tag/type errors and unsupported struct copy/return/field boundaries.
- Added `examples/small/19_enum_struct_game.zp64`, which uses `Cell`, `Board`, and `Game`, PETSCII keyboard input, arrays, `for`, `switch`, enum helpers, and visible game-state output. Host emu injects `1`, `5`, and `9`; the VICE plan injects the same keys and asserts `CELLS 01 02 01`, `HIST 00 04 08`, `MOVES 03`, and `GAME OK`.
- Verification workaround note: the tracked `build.zig` in the worktree is currently an unrelated malformed ZeroPage example, so `zig build ...` cannot run without restoring that file. I used direct `zig build-exe` commands to build `zp64c` and `zeropage_emu_tests`, then verified `zig test src/root.zig`, the direct host emu runner, `scripts/verify_small_demos.sh --skip-build`, and `scripts/verify_small_demos.sh --skip-build --vice`. The direct emu suite reports 41 language pass, 148 language compile-fail, 5 language runtime-fail, and 32 smoke cases. Latest VICE enum/composite smoke manifest is `logs/vice_auto_20260513_123416/manifest.json`.
- Added composite parity coverage for enum ordinals, enum switch/block values, nested struct initialization, repeated instances, field-path `.len`, const-composite reads, array fields, and word-sized nested field reads. The important machine-code catch was that nested word fields need the normal `A`/`X` load path, not just the low-byte field path.
- Added limited struct value ABI support over the flattened static storage model. Exact-type struct copies, const snapshots, struct params, and struct returns now copy every flattened scalar/enum/array/nested field. Different struct names with the same layout, struct comparison, field access on struct-return temporaries, pointers/address-of, arrays of structs, and struct-valued `if`/`switch`/block expressions remain rejected.
- Added pure host-emulated fixtures `zig_behavior_composite_extra.zp64`, `struct_values.zp64`, and `struct_params_returns.zp64`, plus compile-negative fixtures for wrong-type struct assignment/return/param, temporary field access, and struct comparison.
- Added `examples/small/20_struct_value_helpers.zp64`, which uses `Cell`, `Board`, and `Game`, enum arrays, exact-type struct copies, struct-return init helpers, struct-param scoring helpers, `for`, `switch`, and visible C64 output. Host emu and VICE smoke coverage assert `STRUCT VALUES`, `CELLS 01 02 01`, `HIST 00 04 08`, and `STRUCT VALUE OK`.
- Current verification is still using the direct-build workaround because the unrelated dirty `build.zig` blocks `zig build ...`. Direct `zig test src/root.zig` passed. Direct `zeropage_emu_tests` reports 44 language pass, 151 language compile-fail, 5 language runtime-fail, and 33 smoke cases. `scripts/verify_small_demos.sh --skip-build` and `scripts/verify_small_demos.sh --skip-build --vice` passed for all 20 demos; latest VICE struct-value helper manifest is `logs/vice_auto_20260513_131330/manifest.json`.
- Restored normal `build.zig` verification flow in a later cleanup, so feature passes should use the standard `../zeropage-tooling/bin/zig build ...` commands again unless a new unrelated dirty build file blocks them.
- Added limited scalar pointer and volatile MMIO support. ZeroPage now accepts `*T` and `*volatile T` for scalar and `enum(u8)` targets, `&mutable_scalar`, `&array[literal]`, `ptr.*` loads/stores, pointer params/returns, typed `@ptrFromInt`, and `@intFromPtr`. Pointer values use the existing word convention: low byte in `A`, high byte in `X`.
- Kept pointer v1 intentionally narrow: const address-of, struct/array/string pointers, runtime-index address-of, inferred `@ptrFromInt`, pointer arithmetic/comparison, pointer captures, slices, and non-scalar pointer discards are compile-negative boundaries.
- Added pure host-emulated fixtures `pointers_scalars.zp64` and `volatile_mmio.zp64` for local address-of, pointer params/returns, scalar/enum/word dereference loads and stores, literal-index array element addresses, typed integer-to-pointer casts, pointer-to-integer observation, and volatile C64 memory-mapped IO reads/writes.
- Added `examples/small/21_pointer_mmio.zp64`, using volatile pointers for `$d020`, `$d021`, and screen memory, plus ordinary local scalar pointers. Host emu and VICE smoke coverage assert `POINTER MMIO`, `LOCAL 21`, `MMIO!`, `POKE OK`, and border color `5`.
- VICE caught an important target nuance in the pointer demo: reading back `$d020` was not a good portable visual proof even though the host MMIO hook treated it simply. The demo now proves volatile reads through screen RAM while still using `$d020`/`$d021` for volatile writes.
- Verification after scalar pointer support passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `scripts/verify_small_demos.sh --skip-build --vice`, and `git diff --check`. The host emu suite reports 46 language pass, 158 language compile-fail, 5 language runtime-fail, and 34 smoke cases. Latest VICE pointer-MMIO manifest is `logs/vice_auto_20260513_140134/manifest.json`.
- Reorganized broad pure emu parity fixtures under `tests/fixtures/emu/lang/pass/parity/` by theme (`scalars`, `control`, `calls`, `arrays_for_switch`, `composites`, `pointers`, and `unit_lowering`) so new coverage sweeps do not keep accumulating in catchall `zig_behavior_*` files.
- Added scalar pointer parity edges for bool/usize/enum pointers, pointer params/returns, literal-index array element addresses, and `@intFromPtr`; added compile-negative pointer boundaries for field-path address-of, temporary address-of, pointer-to-pointer, pointer comparison, pointer `.len`, and cast-shaped `@ptrFromInt`.
- Tightened lowering diagnostics for field-path address-of and pointer `.len` so unsupported pointer forms fail in ZeroPage before producing unresolved assembly symbols.
- Coverage/reorg verification passed with `zig build test` and `zig build emu-test`. The host emu suite reports 47 language pass, 164 language compile-fail, 5 language runtime-fail, and 34 smoke cases.
- Added limited many-item pointer indexing with `[*]T` and `[*]volatile T` for scalar and `enum(u8)` element types. Indexed loads/stores and supported compound element assignments work for byte, bool, signed-byte, enum, word, and `usize` elements; pointer params/returns and typed `@ptrFromInt`/`@intFromPtr` continue using the word pointer convention.
- The main lowering catch was word-sized pointer indexing: `base + index * 2` must preserve the shifted low byte before moving the shifted high byte through `A`. The host-emulated `word_ptr[1]` assertion caught this immediately.
- Added pure host-emulated fixtures `many_item_pointers.zp64` and `volatile_pointer_indexing.zp64`, plus compile-negative fixtures for slices, sentinel pointers, array decay, pointer-to-aggregate/pointer child types, pointer arithmetic/comparison, and pointer `.len`.
- Added `examples/small/22_pointer_indexing.zp64`, using `[*]volatile u8` for screen/color RAM plus a pointer-indexed local buffer. Host emu and VICE smoke coverage assert `POINTER INDEXING`, `LOCAL 2A 2B`, direct screen text `INDEX! OK`, and `INDEX OK`.
- Wrote the next feature recommendation as limited scalar `@as(T, expr)` casts because Zig behavior tests use `@as` pervasively and it would improve source parity without changing the static-slot ABI.
- Verification after many-item pointer indexing passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `scripts/verify_small_demos.sh --skip-build --vice`, and `git diff --check`. The host emu suite reports 49 language pass, 173 language compile-fail, 5 language runtime-fail, and 35 smoke cases. Latest VICE pointer-indexing manifest is `logs/vice_auto_20260513_143617/manifest.json`.
- Began the limited `@as` pass with a coverage-only reorganization. Remaining top-level language pass fixtures were moved under `tests/fixtures/emu/lang/pass/parity/` by theme (`scalars`, `control`, `calls`, `arrays_for_switch`, `composites`, `strings_asm`, and `modules`) while preserving recursive discovery. Added compile-negative cast builtin boundaries for `@intCast`, `@truncate`, `@bitCast`, `@ptrCast`, `@enumFromInt`, and `@intFromEnum` so the upcoming `@as` work stays narrow.
- Added limited scalar `@as(T, expr)` support. Accepted targets are current scalar types, matching `enum(u8)` values, and exact same pointer types; fitting numeric literals and unsigned widening are allowed, while runtime narrowing, reinterpretation, aggregate/string/slice casts, raw integer-to-enum, enum-to-integer, pointer child/volatile conversions, and other cast builtins remain rejected.
- Added unit coverage for parser/codegen `@as`, pure host-emulated coverage in `tests/fixtures/emu/lang/pass/parity/scalars/as_casts.zp64`, and compile-negative fixtures for out-of-range casts, bool/integer casts, enum/integer casts, pointer volatile mismatch, struct/string/array casts, and unsupported cast builtins.
- Added `examples/small/23_as_casts.zp64`, with host emu and VICE plan coverage for explicit byte/word shaping, exact pointer annotations, volatile screen/color pointers, table indexing, switch results, and visible output (`AS CASTS`, `BYTE 09 WORD 0109`, `AO!`, `AS OK`).
- Verification after limited `@as` passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `scripts/verify_small_demos.sh --skip-build --vice`, and `git diff --check`. The host emu suite reports 51 language pass, 187 language compile-fail, 5 language runtime-fail, and 36 smoke cases. Latest VICE `@as` smoke manifest is `logs/vice_auto_20260513_160629/manifest.json`.
- Began the pre-optimization 64tass backend refactor with a byte-equivalence baseline. Initial dirty files were unrelated `.gitignore` and `examples/text_demo.zig`; both stayed untouched. Baseline verification passed through `zig build test`, `zig build e2e`, `zig build emu-test`, `scripts/verify_sampleapps.sh --skip-build`, `scripts/verify_small_demos.sh --skip-build --vice`, and `scripts/verify_sampleapps.sh --skip-build --vice`, then recorded 275 PRG hashes in `build/refactor-baseline/pre/prg.sha256`.
- Split `src/codegen/tass64.zig` into a facade preserving `emitProgram` plus backend modules under `src/codegen/tass64/`. The first pass extracted binding/reference data shapes, stateless type/layout/switch helpers, runtime routine literal emission, expression operator enums, and inline-asm mnemonic classification while leaving behavior-bearing lowering methods on `Emitter`.
- Post-refactor verification passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `scripts/verify_sampleapps.sh --skip-build`, `scripts/verify_small_demos.sh --skip-build --vice`, `scripts/verify_sampleapps.sh --skip-build --vice`, `git diff --check`, and byte-for-byte PRG manifest comparison. The emu suite remained at 51 language pass, 187 language compile-fail, 5 language runtime-fail, and 36 smoke cases; the 275-entry PRG hash manifest matched exactly.
- Began the second pre-optimization refactor with a fresh round2 byte-equivalence baseline. Initial dirty files were again unrelated `.gitignore` and `examples/text_demo.zig`; both stayed untouched. Baseline verification passed through `zig build test`, `zig build e2e`, `zig build emu-test`, `scripts/verify_sampleapps.sh --skip-build`, `scripts/verify_small_demos.sh --skip-build --vice`, and `scripts/verify_sampleapps.sh --skip-build --vice`, then recorded 275 PRG hashes in `build/refactor-baseline/round2/prg.sha256`.
- Added the internal 64tass backend pipeline seam: the facade still exports `emitProgram`, `pipeline.emitUnoptimizedAssembly` calls the existing direct backend, and `pipeline.finalizeAssembly` is intentionally a no-op until a dedicated optimization pass.
- Continued the conservative backend split by moving backend unit tests, `test6502` hook emission, inline asm operand rewriting/instruction emission, and static storage/constant/slot/copy helpers into focused modules while keeping expression lowering on `Emitter` for the upcoming optimizer work.
- Mid-refactor verification after the storage extraction passed `zig build test` and `zig build emu-test`; the emu suite remains at 51 language pass, 187 language compile-fail, 5 language runtime-fail, and 36 smoke cases.
- Final second-refactor verification passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `scripts/verify_sampleapps.sh --skip-build`, `scripts/verify_small_demos.sh --skip-build --vice`, `scripts/verify_sampleapps.sh --skip-build --vice`, `git diff --check`, and a 275-entry PRG SHA256 manifest comparison against `build/refactor-baseline/round2/prg.sha256`. The post-refactor PRGs matched byte-for-byte.
- Began the third and final pre-optimization refactor with a fresh round3 byte-equivalence baseline. Initial dirty files were again unrelated `.gitignore` and `examples/text_demo.zig`; both stayed untouched. Baseline verification passed through `zig build test`, `zig build e2e`, `zig build emu-test`, `scripts/verify_sampleapps.sh --skip-build`, `scripts/verify_small_demos.sh --skip-build --vice`, and `scripts/verify_sampleapps.sh --skip-build --vice`, then recorded 275 PRG hashes in `build/refactor-baseline/round3/prg.sha256`.
- Added `optimizer.zig` as the no-op finalize module behind `pipeline.finalizeAssembly`, and moved C64-facing builtin emission into `c64_emit.zig`. Statement dispatch and expression lowering remain on `Emitter`; this pass is intentionally only the final low-risk cleanup before optimization.
- Mid-refactor verification passed `zig build test` and `zig build emu-test`; the emu suite remains at 51 language pass, 187 language compile-fail, 5 language runtime-fail, and 36 smoke cases.
- Final third-refactor verification passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `scripts/verify_sampleapps.sh --skip-build`, `scripts/verify_small_demos.sh --skip-build --vice`, `scripts/verify_sampleapps.sh --skip-build --vice`, `git diff --check`, and a 275-entry PRG SHA256 manifest comparison against `build/refactor-baseline/round3/prg.sha256`. The post-refactor PRGs matched byte-for-byte.
- Began the first intentional output-changing optimization pass with a fresh baseline under `build/opt-baseline/round1/`. Initial dirty files were unrelated `.gitignore` and `examples/text_demo.zig`; both stayed untouched. Baseline verification passed through `zig build test`, `zig build e2e`, `zig build emu-test`, `scripts/verify_sampleapps.sh --skip-build`, `scripts/verify_small_demos.sh --skip-build --vice`, and `scripts/verify_sampleapps.sh --skip-build --vice`, then recorded 275 baseline PRGs.
- Added `zig build size-report`, which compiles the current PRG-producing suites and writes `build/size-report/prg-sizes.tsv` plus `build/size-report/summary.md`, comparing against `build/opt-baseline/round1/prg-sizes.tsv` by default or `ZEROPAGE_SIZE_BASELINE` when set.
- Enabled the first conservative optimizer in `optimizer.finalizeAssembly`: local duplicate simple `lda`/`ldx` load removal and adjacent inverse transfer-pair collapse, with boundaries around labels, directives, calls, branches, inline asm, volatile-shaped operands, stack operations, and test hooks.
- Pruned C64/runtime helper emission so `clearScreen`, console hex formatting, hex-nibble conversion, keyboard/string/sleep/math/shift helpers, and related routines are emitted only when referenced by actual source features. Plain console/string programs no longer drag in unrelated hex helpers.
- Added aggregate anchor labels and compact loop copies for larger flattened structs/arrays while keeping tiny aggregate copies inline. This applies to exact-type struct assignment, params, returns, const snapshots, and nested array fields without adding hidden return-slot aliasing or new language semantics.
- Added optimizer-focused unit tests for helper pruning, copy compaction, and peephole safety, plus pure emu fixtures `optimization_struct_copies.zp64` and `optimization_flags_and_branches.zp64` to prove value-shaped struct flow and flag/branch/volatile behavior in generated 6502 code.
- Current round-1 size report shows no existing PRG growth. Notable wins: `sampleapps/tictactoe.prg` shrank from 20205 to 9903 bytes (-10302, -50.99%), `integration/tictactoe_core` shrank from 50811 to 7140 bytes (-43671, -85.95%), and `examples/small/20_struct_value_helpers` shrank from 3116 to 1781 bytes (-1335, -42.84%). The emu suite now reports 53 language pass, 187 language compile-fail, 5 language runtime-fail, and 36 smoke cases.
- Added nonvolatile pointer-to-struct support for supported flattened structs. ZeroPage now accepts `*Game`/`*Board` locals, params, returns, `&mutable_struct`, `&mutable_struct.nested`, and Zig-style auto-deref field paths such as `game.move_count`, `game.board.cells[i]`, and `game.board.cells.len`. Unsupported boundaries remain explicit: `@ptrFromInt(*Struct)`, `*volatile Struct`, `[*]Struct`, pointer-to-array/string/pointer child types, pointer arithmetic/comparison, explicit `ptr.*.field`, temporary address-of, const storage address-of, and struct-valued field copies through pointers.
- Added pure host-emulated fixtures `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointers.zp64` and `struct_pointer_in_place_game.zp64`, plus compile-negative fixtures for volatile struct pointers, explicit deref field syntax, and struct-valued pointer field copies. The `pointer_address_field_path.zp64` negative now specifically proves const field address-of stays rejected while mutable nested struct field address-of is positive-covered.
- Converted Tic Tac Toe hot mutation paths toward in-place helpers (`initGame`, `applyMove`, `applyAiIfNeeded`, `handleKey`, and board read helpers) while preserving by-value struct fixtures and the VICE-visible behavior assertions.
- Important optimization finding: pointer-to-struct is semantically right for in-place helpers, but current pointer-field lowering is still verbose. `sampleapps/tictactoe.prg` is 10984 bytes after this pass versus 9903 after round 1, and `integration/tictactoe_core` is 7411 versus 7140. Both remain much smaller than the original round-1 baseline (`20205` and `50811` respectively). The next optimizer target should be pointer field address materialization/caching rather than more source reshaping.
- Verification after pointer-to-struct mutation passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `scripts/verify_sampleapps.sh --skip-build`, `scripts/verify_small_demos.sh --skip-build --vice`, `scripts/verify_sampleapps.sh --skip-build --vice`, and `zig build size-report`. The host emu suite reports 55 language pass, 190 language compile-fail, 5 language runtime-fail, and 36 smoke cases. Latest small-demo VICE manifests include `logs/vice_auto_20260513_194756/manifest.json`; latest Tic Tac Toe VICE manifest is `logs/vice_auto_20260513_194808/manifest.json`.
- Added narrow optional support for scalar, enum, and exact supported pointer payloads. Scalar/enum optionals use present+payload static storage, optional pointers reserve `$0000` as `null`, and optional payload captures materialize the condition once through `zeropage_optional_tmp` before branching.
- Added optional-aware `test6502` lowering via existing host hooks: `expectNull`, `expectSomeU8`, `expectSomeU16`, `expectSomeBool`, and `expectSomePtr`. Added pure emu fixtures for scalar optionals, call-return optional captures, optional params/returns, optional struct pointers, and in-place mutation through captured `?*Struct` payloads.
- Added scalar switch payload captures. The captured value is a read-only copy of the already-evaluated `zeropage_switch_value`, preserving exact-once switch operand semantics for statement and expression switches. Payload mutation remains compile-negative.
- Added optional switch payload captures in the narrow `null`/`else` shape. Optional switches materialize the optional once in `zeropage_optional_tmp`, switch on the presence byte, and only allow `else => |value|` when a separate `null` prong handles the null case.
- Added narrow `union(enum)` support with tag+fixed-payload static storage. Supported payloads are scalar, `enum(u8)`, and exact supported pointer types; locals, params, returns, assignment/copy, destination-typed literals, and statement/expression union switches with read-only payload captures are covered.
- Added pure emu coverage for tagged unions in `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64`, extended optional scalar/pointer fixtures for optional switches, added compile-negative union boundary fixtures, and added `examples/small/24_optional_union_event.zp64` with host/VICE smoke wiring.
- Fast verification after the union and optional-switch additions passed `zig build test` and `zig build emu-test`; the host emu suite reports 60 language pass, 201 language compile-fail, 5 language runtime-fail, and 37 smoke cases before full final verification.
- Final verification for optional switches and tagged unions passed: `zig build test`, `zig build e2e`, `zig build emu-test`, `scripts/verify_sampleapps.sh --skip-build`, `scripts/verify_small_demos.sh --skip-build --vice`, `scripts/verify_sampleapps.sh --skip-build --vice`, `zig build size-report`, and `git diff --check`. Latest small-demo VICE optional/union manifest is `logs/vice_auto_20260513_214955/manifest.json`; latest Tic Tac Toe VICE manifest is `logs/vice_auto_20260513_215011/manifest.json`.
- Added narrow layout comptime builtins as the first spec-convergence focus area after the state review. `@sizeOf`, `@alignOf`, and `@offsetOf` now lower to immediate scalar values over the current flattened static ABI, and fixed array lengths can use literal/layout arithmetic with `+`, `-`, `*`, and parentheses.
- Added parser and backend unit coverage for layout builtins, nested `@offsetOf` field paths, and arithmetic array lengths. Added pure emu fixture `tests/fixtures/emu/lang/pass/parity/comptime/layout_builtins.zp64` with 30 assertions covering scalar/enum/struct/optional/pointer/union sizes, byte alignment, field offsets, helper returns, bool expressions, and array lengths derived from layout facts.
- Added compile-negative fixtures for unknown `@sizeOf` types, non-struct/unknown `@offsetOf`, runtime-value `@alignOf`, and runtime/local array sizes. The old `array_comptime_len.zp64` negative now tests the remaining unsupported runtime-size boundary instead of newly supported literal arithmetic.
- Verification passed `zig build test`, `zig build emu-test`, `zig build e2e`, `scripts/verify_sampleapps.sh --skip-build`, `scripts/verify_small_demos.sh --skip-build --vice`, and `git diff --check`; the host emu suite reports 61 language pass, 205 language compile-fail, 5 language runtime-fail, and 37 smoke cases. Latest small-demo VICE manifest is `logs/vice_auto_20260513_223515/manifest.json`.
- Added fixed arrays of supported structs as the second state-review focus area. Struct arrays use array-of-records layout over the flattened static ABI, so `items[i].field` lowers as `base + i * @sizeOf(Item) + @offsetOf(Item, "field")` rather than a parallel `items_field[i]` array. Module const and local `var`/`const` arrays of structs are accepted when initialized with explicit struct literals.
- Added parser/codegen unit coverage for `points[i].x` field paths, module const struct-array data, runtime indexed field loads/stores, and word fields. Added pure emu fixture `tests/fixtures/emu/lang/pass/parity/composites/struct_arrays.zp64` with 18 assertions covering module tables, local mutable struct arrays, enum fields, word fields, runtime indexing, mutation, function returns, and indexed `for` mutation.
- Kept struct-array v1 storage-oriented: whole array by-value use remains rejected, `for (items) |item|` struct payload copies remain rejected, const struct-array field writes are rejected, and array params/returns/copies/slices remain out of scope. Added/updated compile-negative fixtures for those boundaries.
- Added `examples/small/25_struct_array_table.zp64`, wired into host emu smoke and small-demo VICE verification. The demo uses a module `[_]Entry` table plus local mutable `[3]Entry` rows with enum, byte, and word fields; host emu now reports 62 language pass, 207 language compile-fail, 5 language runtime-fail, and 38 smoke cases.
- Implemented the banked-module hardening plan. Export sidecars now carry `requires_kernal_rom` and are validated before any `.ram_under_kernal` current-module or dependency placement is accepted. BASIC/KERNAL bank enter/exit code is shared across load, activation, state, and dispatch paths, with KERNAL status saved in runtime data rather than left on the hardware stack.
- Added hardening coverage: backend/unit metadata tests, compile-fail diagnostics, host emu fixture `module_kernal_bank_hardening.zp64`, small demo `92_module_kernal_bank_hardening.zp64`, section-marker assertions, VICE plan assertions, and updated binary sidecar readers for the extra export metadata byte. Verification in progress for the final full suite.
- Added the first KERNAL-bank trampoline surface. Current-module exports assigned to `.ram_under_kernal` may now use literal/string console output through payload-local trampoline helpers while raw KERNAL, keyboard, disk, inline asm, and unsupported console formatting paths stay rejected.
- Extended the same trampoline contract to dependencies. Sidecars now preserve `kernal_trampoline_safe`, dependency activation relocates console helper operands and internal helper branches into the assigned `$e000-$ffff` window, and demo `94` proves a separately compiled dependency can print through the trampoline and return a scalar.
- Added smoke/unit/backend/parser/section-marker/VICE coverage for demos `92`, `93`, and `94`, plus compile-negative fixtures for unsafe KERNAL-bank exports and stack-frame unsafe runtime calls. Final verification is pending after the docs pass so the full VICE suite runs once for the completed three-slice batch.

- 2026-11-09: shifted the next-work priority to optimization research and measured
  passes at the user's request. Inspected pinned Oscar64, Prog8, and LLVM-MOS
  primary sources; recorded export-safe DCE roots, current reachability gaps,
  and ordered work in `OPTIMIZATION_ROADMAP.md`.
- Round 3 selects immediate integer add/sub and adds immutable per-case compiler,
  source/import, and PRG hashes plus stepped CPU/instruction counts. Peddle's
  host now advances its cycle clock. Across 239 unchanged-source artifacts,
  51 shrink by 2,392 bytes total; Tic Tac Toe saves 160 bytes. The arithmetic
  fixture saves 11,910 stepped cycles. Full host/assembler/unit/section tests
  pass; the initial VICE attempt timed out in monitor readiness. The established
  sibling-project bridge fix resolves that launch path; see the follow-up below.
  See
  `OPTIMIZATION_FINDINGS.md` and `optimization/round3-comparison.md`.
- VICE follow-up: the user correctly challenged the launch diagnosis. Matched
  the working comparison projects' isolated pinned monitor bridge, removing its
  macOS listener-enumeration readiness check and retaining retry backoff. Default
  VICE scripts now prepare that bridge without modifying sibling/installed tools.
  Replaced border-only plans' fixed one-second/key-injection settling with bounded
  retries on the actual expected MMIO value. `zig build vice-test` now passes all
  97 plans (95 small demos, two Tic Tac Toe variants), zero degraded steps. All 239
  optimization benchmark PRG hashes are unchanged. Durable evidence is in
  `optimization/round3-vice.jsonl`; the old launch/pending interpretation is
  corrected in `OPTIMIZATION_FINDINGS.md`.
- Optimization rounds 4 and 5 complete: shared exhaustive function reachability
  now prunes unreachable private code/frames/helper dependencies while retaining
  public roots and all diagnostics. The constant multiplication pass adds bounded
  byte shift/add chains and selected full-width power-of-two sequences. Each
  round passed full host/assembler/section gates and all 97 VICE plans.
- Round 4 saves 71 bytes on the existing corpus plus 152 in its new proof;
  round 5 saves 708 bytes on prior-round cases plus 482 in its new differential
  fixtures. Existing multiplication and for-loop coverage use 54.14% and 25.70%
  fewer stepped cycles. Main Tic Tac Toe is unchanged by these two passes.
- Hardened measurement snapshots to require every successful case's metric row
  after detecting a truncated parallel build log. Final round-5 measurements
  use a clean dedicated stream with all 242 artifacts. Saved a matching Peddle
  analysis profile of the Tic Tac Toe core; winner's condition-heavy scan uses
  36.90% of its stepped cycles. Direct condition branching is the next pass.


- R161 optimization checkpoint (2026-12-08, main thread only): completed private
  fixed-arena byte-bound induction, compiler SHA
  `6b2aa345ecc9e56b7ba6a740bd9d31ed5bbb5002f57729573bcc7df6ad12f8aa`.
  Original stack leaf is 304 bytes / 1,694,385 cycles; expression stack is 288 /
  1,426,385. Full host, 1,109 units, 74 sections, 1,114,112 native pairs and one
  focused VICE plan pass. Report recording replays identically. See
  `MIXED_INDUCTION_R161.md`, `optimization/round161-*` and
  `build/opt-after/round161/`. Next implement fixed-private-arena available-value
  forwarding in original nested stack output; unknown/indirect effects still
  flush facts. Existing metadata refactor is preserved. No commit or remote
  operation performed; substantial preexisting migration/refactor edits remain.


- R162 optimization checkpoint (2026-12-08, main thread only): completed private
  arena available-value forwarding and the opt-in canonical overflow-packet
  image proof, compiler SHA
  `d033bc8fae640d7d39a0c1aa9814395d8d2b39975bd9a8c9f7d4c7fa71d5cfaa`.
  Original stack branch/leaf/nested: 353/295/534 bytes, 1,696,613/1,692,135/
  5,405,775 cycles. All data and stack footprints remain. Final 1,116 units,
  full host/sections, 4,530,176 raw-callee/source-role pairs, twelve overflow
  pairs and one focused VICE plan pass. Two +3-cycle branch-page regressions
  are explained, not hidden. See STACK_REGISTER_VALUES_R162.md and frozen
  optimization/round162-*; raw runs are build/opt-after/round162. Next prove
  SP/FP packets for the original nested word-counter optimization. No commit,
  remote operation or subagent was used; unrelated migration/refactor edits
  remain intact. Goal remains active.


- R163 optimization checkpoint (2026-12-08, main thread only): completed finite
  emitted SP/FP/link proof and nested byte-bound induction, compiler SHA
  `9b638b9652dd2768b935dc3b60b84c3313d1f50ee3b282174e74316aac8e1282`.
  Original nested stack is 512 bytes / 5,125,671 cycles; other thirteen profiles
  retain R162 costs. All data, frame, arena, ZP and hardware peaks match. Final
  1,123 units, full host/74 sections, 4,808,704 native pairs, twelve boundary
  pairs and focused VICE pass. Original 321-source cumulative change is
  -3,022 bytes / -51,046 cycles. See STACK_POINTER_INDUCTION_R163.md,
  optimization/round163-* and raw build/opt-after/round163. Next remove only
  proved-safe runtime capacity guards, preserving demanded CPU outputs and
  overflow/public/observer protections. No subagent, commit or remote operation
  was used; unrelated refactor/migration edits remain. Goal stays active.


- R164 optimization checkpoint (2026-12-08, main thread only): completed private
  capacity-guard elision with aggregate actual SP bounds and dead-output proof,
  compiler SHA `7372b74cb04cd74d8f3525d08d71a885907dc029fd940944a252d15f5ed42e5c`.
  Original nested stack is 489 bytes / 4,922,295 cycles; other thirteen profiles
  and all data, arena, ZP and stack peaks match. Both limit forms and spare,
  exact-fit/overflow/mixed callers pass. Final 1,130 units, full host/74 sections,
  4,947,968 native pairs, twelve boundary pairs and focused VICE pass. Ten corpus
  images save 444 bytes / 1,787 cycles. Original 321-source cumulative change:
  -3,266 bytes / -52,183 cycles. See STACK_GUARD_ELISION_R164.md,
  optimization/round164-* and build/opt-after/round164. Next specialize exact
  indirect argument/link accesses with dead Y/N/Z proof and per-block size
  bounds. Earlier page-aligned-only compiler and coverage failure are retained
  under draft-page-aligned-limit. No subagent, commit or remote operation was
  used; unrelated refactor/migration edits remain. Goal stays active.


## R165: exact private indirect accesses and Y demand

Fixed SP/FP indirect-Y accesses now specialize only when immutable emitted-byte
facts agree on one effective address in every reached context. Every store and
frame remains. Absolute operands grow one byte each, so a block must pay for
them with proved dead LDY/INY/DEY setup. Restore demanded setup in reverse order
to a fixed point: INY/DEY read Y, and restoring one can expose earlier demand.
Rejecting a growing successor restores indirect Y reads, requiring fresh CFG
proofs in predecessor blocks. Never reuse raw-line certificates across rewrites.
Original stack branch/nested improve 2.14%/6.96%, save 1/4 bytes; static and leaf
controls match. Of 344 corpus pairs, nine shrink fifty total bytes and twelve
change timing, net -2,142 cycles. A 23-byte smaller word comparison is +129 cycles:
independent stepping shows -126 instruction/indexed cycles plus +255 branch-page
penalties. Keep that tradeoff visible. RAM/arena/ZP/stack footprints match.
1,137 units, fourteen report tests, full host, 74 sections, 4,947,968 native pairs,
twelve boundary pairs and focused two-step VICE pass. Public/module 103 PRGs /
818 sidecars match. Compile-time overhead on affected small inputs is 12–17%;
static/large controls mostly match. Full scope, raw logs, immutable reports and
next pointer-arithmetic target: [STACK_FIXED_ACCESS_R165.md](STACK_FIXED_ACCESS_R165.md).


## R166: constant private SP/FP updates

The late emitted-byte proof now records FP bounds separately from SP bounds.
Match only the exact seven-instruction low/high ADC/SBC SP-update packet with
consistent carry setup, source pointer and stores. Require one incoming value
across all actual contexts and a nonwrapping result inside the arena, including
its one-past end. Replace with immediate loads while keeping both pointer stores.
Preserve A/high N/Z and demanded C/V explicitly; live true V retains arithmetic.
Private source/image/physical/public/module audits and the D-clear ABI remain.
Original nested stack saves thirteen bytes / 214,080 cycles (4.67%) over R165;
other original static/stack profiles and all memory/stack footprints match.
Fourteen of 344 corpus pairs shrink/run faster, net -486 bytes / -2,213 cycles.
The R165 word-comparison regression recovers 288 cycles: independent stepping
shows -32 instruction and -256 branch-page cycles. Keep its earlier +129 record.
Eight focused units cover flags, low carry and actual low-byte subtraction
borrow, exact fit, malformed/unknown/mixed/observer fallbacks. Full gates and
source-role native proof scope are in
[STACK_POINTER_CONSTANTS_R166.md](STACK_POINTER_CONSTANTS_R166.md).
Next target constant SP/FP byte reloads in remaining save/copy/restore packets,
with exact A/X/Y/NZ and every store retained. Low-byte agreement needs a singleton
word bound; equal min/max low bytes alone do not prove agreement across pages.
High-byte agreement can follow from minimum and maximum lying in one page.
Never reuse certificates after changed assembly. Unused canonical trap pruning
is a separate size target once source/interface/reference checks justify it.


## R167: agreed pointer bytes and caller-context proof

One immutable late-stage certificate now plans pointer packets and SP/FP byte
loads together. Singleton bounds prove both bytes; min/max in one page prove
high only. Equal low endpoints across pages are insufficient. Keep exact
register/NZ outputs, all stores, frame/map/label addresses and instruction widths.
Stack branch/leaf/nested improve 1.46%/1.27%/1.47%; expression stack 1.51%; static
controls match. 28/344 corpus pairs save 1,716 cycles with unchanged sizes and
instruction counts. Leaf/expression timed ZP coverage falls six → four bytes;
all six lifecycle fields and reservations remain, with unchanged other memory.
An initial native failure injected a private root at uncreated prefix seven.
Original source main/relay creates zero/four, independently derived from frame
plus saved link and observed in eight real-main pairs. Preserve the failed log,
keep unchanged private sources at actual contexts, and retain all arbitrary
zero/seven/127/193 public cases in separate byte-identical exported variants.
No public caller case was dropped. Interprocedural specialization makes native
entry reachability part of the test contract. Do not weaken a real source or
exported ABI failure to fit an optimizer. The strengthened suite passes
5,218,304 native pairs, eight original-main pairs, twelve boundary pairs comparing
all terminal registers/non-code bytes, 1,151 units, full host/74 sections and VICE.
Nested host cost stays near baseline through proof sharing; branch/leaf/expression
host builds cost about 8–9% more. Full evidence and the next word reload/self-add
packet targets: [STACK_POINTER_LOADS_R167.md](STACK_POINTER_LOADS_R167.md).


## R168: word additions, shifts and actual timing

Commute the complete stored-word/other-word/add packet to retain A/X, preserving
both stores and exact final registers/C/V/low-NZ. Validate ordinary owned static
RAM, private arena adjacency or literal source words; unknown/indexed/MMIO/ROM
operands decline. Self-add can use ASL/ROL only with final V dead. Mark all
candidate ADC V definitions removed first, then restore rejected packets in
reverse order; retained later ADCs can kill earlier V without circular proofs.
Static/stack nested improve 9.89%/6.96% and lose 22 bytes; leaf 6.29%/5.13% and
lose six. Four corpus pairs save forty bytes / 1,871 cycles. All stores, source
frames, allocated/reserved/written RAM/ZP and hardware peaks match. Loaded code
is smaller. Stack nested now adds one exit-branch page cycle per call versus
28 saved per iteration; zero-count cases are +1. Retain the initial strict
native-minimum failure and six/eighteen independent benchmark/placement traces.
7,577,600 paired Peddle checks pass: 5,218,304 real compiler/source-role pairs
plus 2,359,296 raw instruction pairs with independent result/C/V/low-NZ oracles.
1,159 units, full host/74 sections, eight main/twelve boundaries and VICE pass.
Whole-program comparisons normalize moved image/data addresses by sections and
only actual JSR return-byte cells by call event; PHA/PHP overwrites restore exact
data comparison. No scalar is guessed to be a code pointer. Module 103 PRGs /
818 sidecars match. Raw logs, immutable evidence, host costs and next constant-
private-byte target: [WORD_ADD_PACKETS_R168.md](WORD_ADD_PACKETS_R168.md).
When forwarding a known high byte, preserve eligibility of mixed literal/RAM
source words in this matcher. Later private-local DSE needs source-use/alias
proof and verification exceptions tied specifically to proved dead stores.


## R169: private byte values and meaningful runtime probes

Optional per-load byte agreement in the existing interpreter forwards private
arena absolute/certified indirect loads. Unknown values poison facts, all actual
contexts agree, Y setup/stores/flags/layout remain, and public/observer fallbacks
stay. Mixed immediate/ordinary word halves preserve R168 commutation; indexed
halves are unsafe because the old LDX can change the old low load's address.
Nested stack saves five bytes / 107,040 cycles (2.67%); other original profiles
match. Corpus 24/344 saves 287 bytes / 1,391 cycles; original 321 cumulative
R137–169 saves 3,716 bytes / 59,228 cycles. Memory/stack reservations match.
1,166 units, full host/74 sections, 11,915,264 source-plus-primitive Peddle pairs,
sixteen original-main/twelve boundaries, six timing traces and VICE pass.
Private fixed source arguments may specialize: keep original sources/main tests,
add separate runtime-input variants for exhaustive private data probes, and keep
all original arbitrary-prefix exported controls byte-identical. Two zero-count
boundary variants add exactly one branch-page cycle, independently traced;
keep failed timing logs. See [ARENA_LOAD_VALUES_R169.md](ARENA_LOAD_VALUES_R169.md).
Next apply the value engine to ordinary managed static cells without an arena.


## R170: managed values without a fictional software stack

The existing unknown-main-entry byte engine now handles managed static cells
with optional arena/SP/FP. Numeric accesses into conservative symbolic frame
bounds decline. Narrow known-index absolute external RAM reads can be traversed
without folding/removing them; unknown indices, ZP/address wrap, MMIO and forced
byte syntax decline. Public/module/source/image/physical guards remain. Every
store, source frame, reservation and register/status output stays exact.
Static nested saves two bytes / 42,816 cycles (1.57%); stack driver controls
save 4–6 bytes and 8–12 cycles/call. 45/344 corpus images save 525 bytes / 1,439
cycles; original 321 R137–170 cumulative saves 4,196 bytes / 60,562 cycles.
1,172 units, full host/74 sections, 11,915,264 source-plus-word Peddle pairs,
sixteen original-main/twelve boundaries/twelve timing traces and VICE pass.
No measured timing/size growth; 103 module PRGs/818 sidecars match. Host static
compile medians cost roughly 5–6% more; retain raw samples and uncertainty.
Earlier backend tests keep direct pass/label proofs and update only later phase
composition or exact known-byte expectations. All original benchmark sources,
runtime-input probes and arbitrary exported prefixes remain. See
[MANAGED_LOAD_VALUES_R170.md](MANAGED_LOAD_VALUES_R170.md).
Next target dead private local stores with ownership/read/alias certificates and
logical source-state proof, keeping parameters/links/public slots and allocations.


## R171: write-only locals need logical value proof

Remove only plain writes to complete unread typed private static locals. Keep
all producers, CPU outputs/flags, allocations, parameters/links/returns and
public/module/observer/coalesced-alias fallbacks. General numeric effective-
address bounds do not grant private arena membership. AST plans plus real owned
storage prove identity; one alias label is enough to retain the object.
Primary static nested improves 15.93%, losing thirty bytes; leaf 6.72%, losing
six. Default static nested gets only six bytes / 3.12%; stack/expression images
match. Corpus28/344 saves 372 bytes / 876 cycles; original321 R137–171 cumulative
saves 4,568 bytes / 61,438 cycles. Working RAM/arena/ZP/stack reservations match;
primary leaf/nested timed resident write coverage falls 24→22 / 34→28 bytes.
Compare actual old stores with actual new register values using zero-byte test
labels, exact source assignments and logical values at JSR/RTS. Keep all other
RAM exact. Marker PCs can alias following branch labels: use source target
order to skip bypassed events. Mutations must fail even when result/CPU/I/O match.
1,179 units, full host/74 sections, 12,263,424 positive paired executions
(including explicitly overlapping stronger replays), sixteen main/twelve
boundaries/fifteen timing traces and VICE pass. No new timing/size regression;
103 module PRGs / 818 sidecars match. Host compile cost rises; raw samples stay.
The history SHA audit caught owner/function names overwriting case filenames;
keep case ids independent and rerun affected proofs, not just their reports.
See [PRIVATE_LOCAL_STORES_R171.md](PRIVATE_LOCAL_STORES_R171.md). Next apply the
proof to private arena locals using exact FP/active ownership and retain
parameters, saved links, scratch and allocations. Architectural reads and 6502
dummy RAM bus reads must be distinguished when extending dynamic read checks.


## R172: private arena stores need active ownership and precise last writers

Fixed numeric addresses alone do not establish a source local. Use actual
source FrameLayout, scalar width/offset, code owner, singleton entry/per-store
FP, full entry SP allocation and global retained read/write exclusion. Unknown
or mixed contexts, public/module/placement/physical observers and foreign
writers retain stores. Keep all producers, parameters, links, scratch and
allocations. Main entry FP is unknown before boot initialization.
Primary stack leaf loses six bytes / 5.42% cycles; nested thirty / 11.00%.
Written high-water falls 6→4 / 19→17; allocated 7/20 and reserved 256 remain.
Static/default-expression controls match; default stack gains match primary.
Corpus four/344 saves sixty bytes / 2,464 cycles without regressions. Original
321-program R137–172 cumulative saves 4,616 bytes / 63,886 cycles.
The symmetric verifier accepts existing virtual static assignments in both
phases. Independently planned typed locals bind each new arena event to the
actual active activation/FP/slot. Ordered source assignments, initialized locals,
returns and every raw JSR/RTS state agree. Check architectural effective reads,
not wrong-page or store dummy bus reads. An allowed final arena difference
requires the specific old physical last selected write and equal new logical
assignment including activation. Virtual events never count as physical writes;
every unselected inactive arena byte stays exact. Full-main/overflow traces
preserve that rule and normalize only actual JSR return cells. Corruption must
fail even when result/register/call/I/O checks pass; a wrong frame binding must
fail ownership. The current pass pays roughly 5–8% host wall-time on small stack
examples in local alternating samples; retain those costs alongside target gains.
See PRIVATE_ARENA_STORES_R172.md. Next distinguish elided logical source cells
from allocations before reclaiming dead static storage. Removing producers
later requires deliberate marker/value semantics, not stale register snapshots.


## R173: logical cells and allocations are different facts

Reclaim only an exact canonical byte/word declaration after re-proving the entire
unread-private-local ownership, footprint and observer certificate. Preserve all
source computations/assignments, parameters, returns, scratch and arena frames.
Delete the assembler symbol as well as the bytes; a virtual local must not alias
the next live object. Validate old source inventory, unique object extent and
canonical data; new symbol absence, all retained declarations and every compacted
label address are independent gates. Compare each retained resident byte through
exact relocation spans. Old allocated write-only cells remain canaries; logical
source values remain independently compared. Keep all ordinary/arena checks.
Primary static leaf loses two bytes / working RAM 25→23, nested six / 35→29;
default static nested loses two / 29→27. Benchmark cycles and stack/expression
profiles match. Corpus28/344 saves98 bytes across75 allocations; one favorable
branch page saves a cycle, independently accounted for through all eleven
intercepted hook JSR/RTS pairs. Original321 R137–173 totals -4,714B/-63,887cy.
Seven new units bring the total to1,193 plus14 report tests. An old boolean
pipeline-composition test needed the new storage stage; keep the unconditional
label check on the boolean pass and permit final removal only of real recorded
scalar declarations, preserving control/helper labels. Five assignment/geometry
corruptions detect false proof even with unchanged results. Do not edit a
running verifier and claim its later source hash; discard/rerun affected work.
This round repeats whole-compiler source/ABI checks, without claiming unchanged
raw arithmetic proofs as fresh execution. Host compile wall times are roughly
flat in the small benchmark controls under the retained alternating protocol.
Next try known-zero-high word shift specialization with C/NZ liveness, exact
A/X/Y/source assignments and independent scratch label namespace. See
PRIVATE_STATIC_STORAGE_R173.md and NEXT_FEATURE_PLAN.md.

R173 reports replay byte-identically after all fresh proofs pass. Next turn can
start R174 from compiler 76cc37e1b03143c6e83ae51b4872780f39beb5e74225632040020adef03df6e7.
The raw widened-byte shift prototype is independently assembled and verified at
1,048,576 pairs including flags/decimal/page cases, with nonzero-X and live-flags
negative witnesses. It remains outside production; eligibility and CFG liveness
are the next implementation. No R173 raw arithmetic primitive replay is claimed.


## R174: zero high facts need flag demand and exact source events

Specialize only ASL/TAY/TXA/ROL/TAX/TYA with a surviving local LDX #0 fact and
C/N/Z dead through every CFG continuation. ASL/TAY/BCC/INX keeps A/X/Y, V/D/I/SP
and all memory/assignment events. Invalidate X at labels/calls/writes/unknown
boundaries. Reject interior source/debug events and entries. Mark disappearing
flag definitions before proving overlapping candidates; retain all raw outputs
at calls/returns. Independent reaching-definition/CFG/instruction audits and
source assignments detect false proof, including equal-result/raw-ABI mutations.
Nested static316B/2,208,565cy and stack410B/3,413,488cy each save1B/51,488cy;
default nested has the same cycle gain, all other profiles and RAM costs match.
Gain per source count is4*count+min(count,128), independently classified into
removed operations and new BCC/INX. Corpus2/344 saves4B/255cy, no regressions;
original321 R137–174 cumulative -4,718B/-64,142cy. 1,202 units +14 report tests,
full host/74 sections, VICE and raw/source/main/boundary proofs pass.
Fresh source pairs557,056; exact-image transfer domains5,840,896 (not new runs).
Require image, assembly, symbols, planner and entry/input protocol identity plus
archived SHA checks before inheriting a prior integer oracle. Raw production
packet tests add41,943,040 fresh pairs incl20,971,520 D-set shifts; source ABI
remains D-clear. Public actual-source control adds65,536 fresh pairs and stays
unchanged because it uses PHA/PLA. Do not claim the Y packet optimizes that form.
Next keep PHA/PLA and specialize only the high-register bridge: same6B geometry,
all actual temporary stack memory/SP effects exact, possible2–3cy gain and only
C liveness required because PLA restores NZ. Later low-A facts may remove even
more while keeping flags exact. No inactive-stack mask is needed for this first
extension. Preserving memory events can be both simpler and broader than asking
for a larger deletion before the ownership proof exists.
Transfer-helper follow-up: an R175 reference log may already have binary_oracles0
with reused_binary_oracles set. Preserve that inherited count and provenance;
do not pretend it was freshly executed. Current R174 transfers all refer to
fresh R173 rows. See ZERO_HIGH_SHIFTS_R174.md and NEXT_FEATURE_PLAN.md.


R175 completed and frozen: stack-preserving zero-high shifts, eight new tests,
two durable public static/stack-bridge benchmark sources. All gates pass, including
focused VICE and42,475,520 fresh Peddle pairs; transferred domains separately
counted. Source SHA fa74e60d508b46db6c83152b63afc46e2b5999adc5114aa5a481cda020690196.
No commits/remotes touched; preexisting migration/refactor tree preserved. Main
thread only. Next target: owned scratch STX/LDX forwarding with dead-NZ proof.
See STACK_PRESERVING_SHIFTS_R175.md and immutable optimization/round175-* evidence.

R176 next-pass prototype is staged, unconnected to production. Eight focused
tests and131,072 fresh direct-kernel Peddle pairs pass (49.5→45.5cy;3B smaller).
Installed compiler/pipeline/root remain R175. Continue with exact typed-stream
reload deletion audit and actual-JSR return-byte identity for moved callers,
then production enrollment/full gates. See SCRATCH_RELOADS_R176_PROTOTYPE.md.


R176 completed: scratch_reloads.zig enrolled after zero-high shifts, eight new
unit tests imported,1218 total plus14 report tests; full host/74 sections/VICE
and2,629,632 fresh pairs pass. Both public calling-convention examples are3B
smaller/four cycles faster per call. Whole-main and exact-fit/overflow pass;
original14 profiles unchanged. Frozen compilerf693b98d549c87cc88033c29c7ed3423c72408db0368fbe57c8448e601b983e8.
Preserve dirty migration tree; no commits/remotes touched, main thread only.
Continue with bounded low-A shifts preserving live flags and PHA/PLA memory.
See SCRATCH_RELOADS_R176.md and immutable optimization/round176-* evidence.


R177 completed and frozen: bounded low-byte shift specialization,13 new tests
(1231 total), two new bounded_shift_static/stack source examples; all gates and
8,921,088 fresh Peddle pairs pass. Seven corpus cases save45B/76cy, new masked
helper12% faster/3B smaller, stack bridge2.06% faster/3B smaller; old14 profiles
unchanged. Compiler9e5a4c5b733d5a75a68baaf371ab3397819a1494f60bf8bc12b918a89994f69b.
No commits/remotes touched; preserve preexisting refactor tree, main thread only.
Next: redundant high-byte mask arithmetic after R177, and stronger output-X0
inference for unknown-input high-clearing bridges. See BOUNDED_SHIFTS_R177.md.


R178 completed/frozen: late high-mask cleanup and unknown-word output-X0 facts,
six new unit tests (1237 total), two new word parameter static/stack examples.
All gates and9,453,568 fresh paired checks pass. Original14/344 corpus unchanged;
byte/word helpers6cy faster and4/3B smaller; allocations unchanged. Compiler
b2c2e7a5a0cc418a90bd47c3eabaea2ba7caaedbaa4f0123cc33c379ba7af7d2.
Twelve exact primary PC profiles and twenty complete source copies are frozen.
Next: late pruning of unread private inlined parameter publications, with real
AST kind/owner and caller-side logical source events; then entry reload facts.
No commits/remotes touched, preserve the dirty refactor tree, main thread only.
See ZERO_HIGH_MASKS_R178.md and NEXT_FEATURE_PLAN.md for requirements.


R179 completed/frozen: seven new tests (1244 Zig+14 report), private fully inlined
parameter DSE and whole-object reclaim. Static leaf is7.20% fewer cycles/8B PRG
smaller/2B RAM smaller; default leaf/nested also improve. Corpus8/344 saves
68B/444cy/17B RAM. All host/sections/VICE/native/negative gates pass;208896 unique
fresh pairs have a second full-HW-byte/bus replay, identity transfers separate.
Compiler5210996e7b33cab20be9795f9a983de4693271bf066f46fd88152f27d9d62bc0.
Twenty complete measured sources and immutable round179 evidence saved. Next:
proved private callee entry loads from actual all-caller facts/dead-NZ, preserving
parameter writes, raw call states and physical stack. No commits/remotes touched;
main thread only and preserve the user's first-class syntax refactor/dirty tree.


R180 staged only: private_entry_loads.zig, nine focused tests (ten with shim),
unconnected prototype on exact R179 assembly. Original14/3278 output cases pass;
static branch329→326B/3.184% fewer cycles, nested316→314B/0.969% fewer, default
counterparts also improve; other10/stack profiles and RAM unchanged. No pipeline
or root import; CLI stays R179. Next add independent edit/all-caller proofs and
strong native source/ABI/physical-stack checks before enrolling. See
PRIVATE_ENTRY_LOADS_R180_PROTOTYPE.md. Temporary test shim archived then removed.


R180 completed/frozen and enabled after final layout. Nine tests added;1253 Zig
plus14 report tests, full host,74 sections, focused VICE and strong native gates
pass. Original static branch3.184% fewer cycles/3B smaller, nested0.969%/2B;
default counterparts also improve, all stack/public profiles unchanged. Corpus
36/344 saves283B/4091cy, no RAM growth. Compiler
8ff1d84156f1933d40fe880e0e1296db514e23e61cba2d7cf609f49d7c71cbb8.
Complete protocol identity replaces header-only transfer checks. Source observer
fallback checks actual PRG extents, not entire declared capacity. Native proofs
rerun after final audit changes;278528 unique fresh pairs plus strong replays
are distinct from7716864 transferred domains. Immutable round180 records and20
source copies saved. Next use actual branch-arm X/high-parameter facts through
complete private CFG paths; one remaining reload costs4cy/call. Preserve main
thread only, dirty migration tree and first-class refactor. No commits/remotes
touched. See PRIVATE_ENTRY_LOADS_R180.md and NEXT_FEATURE_PLAN.md.


R181 complete: private caller byte facts cross complete acyclic internal CFGs.
Main thread only; dirty migration/refactor and first-class memory/callconv
examples preserved. Primary static branch5.741% fewer cycles/12B smaller;
default-entry branch2.521%/3B. Other originals/all stack/public controls equal.
Corpus17/344 saves78B/406cy, no storage growth. External-call fallthrough
regression observed red then fixed; unscoped test hooks indexed in independent
CFG audit. Full native/source/strong hardware, host,1265 Zig+14 report tests,
74 sections and focused VICE pass. 139264 unique fresh pairs and same stronger
reruns are separate from7856128 transferred domains. Source/generator drivers
use unique temp modules for safe process parallelism; no delegated agents.
Compiler ea912099d655ecd081117a3ad99167342cddb6308f26822e70e4a2db9a04782f.
Immutable round181 records,20 source copies, byte-width and branch-page proofs
saved; NEXT targets high-byte LDA→TXA from preserved caller X, with exact flags.
Goal remains active; no commits/remotes touched. See PRIVATE_CFG_LOADS_R181.md.


R182 complete: caller-proved load→TAX/TAY/TXA/TYA, retaining live NZ and every
source/storage/call/stack contract. Main thread only; dirty migration/refactor and
first-class memory/callconv examples preserved. Default-entry branch1.734% fewer
cycles/6B smaller; other13 originals/all public/stack controls equal. Corpus
3/344 saves11B/8cy, no working storage growth. All fast/host/assembler/VICE gates
pass;1274 Zig+14 report tests. 69632 fresh source pairs plus same stronger replays,
524288 separate instruction/status pairs,7925760 unchanged protocol transfers.
Verifier prior filename corrected and whole suite rerun; no comparisons weakened.
Compiler60c46f1f15bcd52586ee3ff5f992367aa6ceace8afd877106e2ee35e4adb922c.
Immutable round182 history/20 source copies/byte and page proofs saved. NEXT
targets actual STACK branch second sample LDA (FP),Y after first LDA $C802;
retain LDY #2 because Y is live, prove actual arena address and local CFG byte
availability. Potential45105 instruction cycles, unlanded; measure page effects.
Goal active; no commits/remotes touched. See PRIVATE_TRANSFERS_R182.md.


R183 complete: local all-path byte availability removes private-arena indirect
LDA, preserving Y setup, source storage/protocols and real stack events. Shared
CFG includes unsectioned incoming controls; all old caller optimizations remain
neutral over full corpus. Original primary/default stack branch2.762% fewer
cycles/2 B smaller. Other12 originals/all public sources equal. Working RAM,
reservations/peaks unchanged; timed ZP6→4, total distinct use6 retained. Corpus
1/344 saves2 B/295cy.1284 Zig+14 report tests, full host/74 sections/VICE pass.
139264 unique fresh pairs plus same stronger hardware reruns;7856128 complete
protocol transfers.48 false certificates rejected. Independent address/value
proof uses unknown main and actual callee instructions/equates, no production
pointer certificate. Calibration selects phases by SHA; indirect timing and
shrinking timed-ZP ranges handled explicitly. Compiler:
12cb19d0e68e81bb1b236a34847d123ac09f3d10c1d4caa8e06ad626eb1529e3.
Round183 records/20 sources/byte/page proofs saved. NEXT targets idempotent
STY SP+1 (oldC8/Y C8):2 B/36300 instruction cycles opportunity, unlanded. Keep
LDY and cross-page restore stores; reuse pointer proof to limit host overhead.
Main thread only; preserve dirty migration/refactor/first-class artifacts. Goal
active, no commits/remotes touched. See STACK_AVAILABLE_LOADS_R183.md.


R184 complete/frozen. Direct private SP/FP byte stores disappear only after
known old/register equality in every context; producers, flags, source roles,
real initialization/cross-page restores and stack events stay. All seven
original stack profiles improve2.15–5.65% cycles,2/2/12 B for branch/leaf/nested;
static/public sources identical. Corpus24/344:-410 B/-2808cy. Working RAM,
reservations/peaks unchanged; timed ZP4→3 or6→4, totaldistinct6.1296 Zig+14 report,
full host229/571/9/109,74 sections/VICE green.1,101,824 unique fresh pairs plus
same stronger hardware executions;6,893,568 complete protocol transfers.
Independent verifier now explicitly proves unreachable fixed-zero helper stores
from closed main; source-public/foreign roots reject that proof.205 corpus/17
benchmark stores decoded, all bytes accounted. Net corpus page effect0 with
individual losses retained. Common321 R137–184:-5481 B/-71247cy. Audit2566 hashes,
20 source copies, byte-identical report replay. Compiler:
3a730fd8795bc70f1770cfefa61a60e41dfe0e1e9274b7e4748711ffd841df2e.
Current next work refreshes pinned like-for-like Oscar64/Prog8 comparisons in
round185 after this material stack gain, then uses measured output for late
producer/liveness work. Main thread only; dirty migration/refactor and first-class
memory/callconv artifacts preserved. Goal active, no commits/remotes touched.
See [R184](IDEMPOTENT_POINTER_STORES_R184.md).


R185 complete: no compiler change; pinned Oscar64/Prog8 refresh on original
static/stack branch/leaf/nested sources.4242 fresh calls/18 images green; all12
counterpart PRGs and every case/footprint reproduce R151. Both ZeroPage leaf
variants beat Prog8; static nested also beats it; branch and stack nested trail.
Oscar remains substantially ahead. Default-entry controls1414 cases retained
from frozenR184, originalsourceSHA checked.54 second-bridge profiles reproduce
exact cycles/instructions after actual startup/teardown; static leaf inlining
already removes inner calls, leaving transfer/data traffic as major costs.
Oscar carries derived affine terms through loops. NEXT: certify idempotent
register transfers/producer liveness, then larger loop strength reduction and
eligible hot storage within explicit ZP policy. Original compatibility examples
stay unchanged.21 source copies/audit319 hashes/byte-identical replay frozen.
See [R185](CALLING_COMPARISON_R185.md). Main thread only, goal active.


R186 complete/frozen. New late transfer-only API in register_values tracks NZ
byte provenance and uses simultaneous flag demand for identical-register copies.
Pipeline/manual word-zero finish enroll it after R184 stack stores; existing
load rewrite unchanged. Nine added unit tests;1305 Zig+14 report/full host229/
571/9/109,74 sections and2-step static leaf VICE pass. Original primary/default
static leaf saves1 B/21440cy; other12 originals/six public sources equal. Corpus
5/344 saves13 B/24cy, including +2 retained branch-page cycles. Allocations,
source assignments, RAM/ZP/stack footprints unchanged.139264 fresh source pairs
plus same full hardware replays;1769472 all-status-byte instruction pairs;
7856128 exact image/protocol oracle transfers.28 false certs plus protocol/HW
negatives pass. Initial new observer test failed: static transfer shrink lacked
hardware observer protection. Production guard strengthened; rejected compiler
c717a49f... and failure log retained; provisional host run terminated and final
images/checks rebuilt. Final compiler:
0fe42a19eca823dd6ba4309949bd2b298096ef40aa37eb0a83a9a9ad858d12f2.
Audit2218 hashes/20 sources/byte-identical replay. Common321 R137–186 remains
-5481 B/-71247cy; five changed fixtures are newer than that cohort.
NEXT targets source-aware dead transfer outputs (real TXA/TYA round trip in
primary static leaf), then fresh R186 byte analysis and larger affine induction.
Do not use maximal-removal reasoning for register reads; add marker consumers
and preserve raw returns. Main thread only, dirty refactor preserved, goal active.
See [R186](REDUNDANT_TRANSFERS_R186.md).


R187 complete/frozen. Opt-in CFG source consumers; reverse retained-graph dead
copy deletion then fresh source-aware byte/NZ cleanup. Legacy queries/load
passes unchanged. Pipeline/manual finish enroll rewriteDeadTransfers.1317 Zig+
14 report/full host229/571/9/109,74 sections and focused2-step VICE green.
Six original profiles improve0.665–3.955%; eight originals/six public examples
unchanged. Corpus3/344:-5 B/-108cy; all memory/ZP/stack allocations/peaks equal.
696320 distinct fresh source pairs and same strong hardware reruns;4128768
instruction pairs include ordered source observations and every status byte;
7299072 exact-protocol oracle transfers.17 false certs rejected/two source X/Y
controls accepted; all protocol/HW checks pass. Independent model accumulator
spelling omission fixed (production already correct); whitespace tests added,
affected suites rerun. Old model/failure log retained. Memory assertion trace
hooks now independently check source words across pages. Audit2598 evidence
hashes/20 sources/four primitive inputs/byte-identical replay. Compiler:
48f62451cfff88f6571212ade242e854beec2762d0731b030b4f610f3751a55a.
Common321 R137–187:-5486 B/-71355cy. NEXT targets larger readonly parameter-copy
coalescing: two actual absolute stores into inlined workload_step_state cost
8cy/iteration; potential85760 instruction cycles/6 code+2 data B, unimplemented.
Extend existing leaf_coalescing for pure two-param/const bodies or verified late
inline spans, preserving source-role values and stable caller-word proof. Keep
caller loads/raw ABI, readonly aliases/escapes/private roots and full guards.
Main thread only; original first-class examples and dirty refactor preserved;
no commit/remote actions. [R187](SOURCE_AWARE_DEAD_COPIES_R187.md).

R188 complete in the regular dirty repository, main thread only; goal remains
active. Compilered58f08ea4943971175111c60ed6b562b516a4d6b7f34453ab048e82f87f23fc
and all before/after artifacts are frozen under build/opt-after/round188 and
AgentWorking/optimization/round188-*. Primary static leaf saves8.24% CPU,
8 PRG bytes and2 working-RAM bytes; default/expression counterparts improve too.
All other originals/public controls/corpus345 remain identical.1325 units+14
reports/fullhost229+571+9+109/74sections/VICE pass;208896 fresh pairs plus same
strong hardware replays. Original first-class examples/refactor preserved;
no agent, commit, worktree or remote actions. New XOR regression is an unchanged
PHA/PLA guard control and defines the next bounded extension in NEXT_FEATURE_PLAN.

R189 complete, main thread only, regular dirty repo preserved. Compiler
c37189e5674500165ce23afbf432eb440397fddbdd46b4254679cc6c188430cc freezes balanced
readonly parameter windows. Corpus2/345:-16 B/-5696cy with4 data bytes reclaimed;
new same-source static API profiles improve5.38–6.51% and save8 B/2 RAM each;
matched stack sample and original14/public6 stay identical.1328 units+14 reports,
fullhost230/571/9/109,74 sections,278528 fresh full-hardware source pairs and four
VICE steps pass. New benchmark scripts/examples retain source-owned memory and
callconv artifacts. Snapshot/read/stack-link negative tests reject bad premises.
Next measured target: original nested actual-publication/formal-copy pairs,
then larger affine data flow; NEXT_FEATURE_PLAN records precise proofs/limits.
No subagent, commit, worktree, reset or remote action. Goal remains active.

R190 verified, main thread only; dirty migration/refactor preserved. Compiler
f8d1773cbaf53d15aa02f8b77ef78aacb346fa4dc98d5b9c32c3373592e4a607 recognizes
complete retained caller STA/STX before redundant readonly formal stores.
Primary nested304 B/2058709cy/RAM27; default293 B/2392237cy/RAM23, each-8 B/
-85632cy/-2 RAM. Other12 original/six public/four parameter rows identical.
Corpus1/345:-8 B/-384cy; common321 R137–190:-5502 B/-72251cy.1331+14/fullhost/
74sections/two VICE steps green.139264 fresh core pairs repeat in strong HW
engine;8134656 identity transfers remain separate. Next: certify unread sample
parameter at real private workload_charge JSR, then per-byte salt aliases and
affine data flow. Preserve full source/logical snapshot/raw CPU/hardware proof.
[Evidence](FORWARDED_PARAMETER_ALIAS_R190.md).

R191 verified, main thread only; refactored first-class examples preserved.
Compiler 767f08277dbc51315e4d4255047b94093f32f7c81094375411cc634257e9b3f0.
Unread byte formals at unique real private JSRs are removed after entry
forwarding. Primary branch 310 B / 1,338,769 cycles / RAM 26; default 252 B /
1,322,835 / RAM 18. Each -4 B / -48,400 cycles / -1 RAM. Other 12 original,
six public and four parameter profiles are identical. Eight corpus pairs:
-36 B / -356 cycles (nine data bytes; 352 store + four page cycles). Common
321 R137–191: -5,538 B / -72,607 cycles. 1,335+14/full host/74 sections/two VICE
steps green. Fresh 139,264 core pairs repeat in unchanged strong HW engine;
8,134,656 identity transfers are separate. Ten changed programs / 11 byte
formals have independent full address/JSR closure. Next: precise low-byte read
mask for nested salt, retaining the full logical word snapshot, then affine
loop strength reduction. [Evidence](UNREAD_REAL_PARAMETERS_R191.md).

R192 verified, main thread only; first-class memory/callconv sources preserved.
Compiler 526d774ac314b0498c62ec7926fb1e52b93b92cd84149cf380766bf2378a00dc.
Low-read word formals retain their complete logical A/X snapshot while borrowing
only caller low storage. Original primary static nested 296 B / 1,973,077 cycles /
RAM 25 (-8 B / -85,632 cycles / -2 RAM). New masked static 309→301 B /
1,853,385→1,767,625 / RAM 28→26; stack 336 / 2,010,215 / RAM 24 unchanged.
Other 13 original, six public, four retained profiles and all 345 corpus images
are identical. Common 321 R137 totals remain -5,538 B / -72,607 cycles. 1,340+14,
full host, 74 sections and four VICE steps pass. Fresh 208,896 domains each repeat
with full hardware checks; 8,204,288 protocol transfers remain separate. Full
high-byte snapshot corruption rejects despite absent high reads. Next: fold
constant high-mask computation and dead ordinary high loads while retaining
physical PHA/PLA, then tackle costed affine data flow. Both masked conventions
are permanent examples with a shared independent leaf integer oracle.
[Evidence](BYTE_READ_PARAMETERS_R192.md).

## Round193: byte constants and dead producers

The late backend pass folds NMOS `AND #0` / `ORA #255`, specializes the exact
literal/copy/PLA packet, then recomputes source-aware liveness before removing
unused transfers and symbolic ordinary-RAM loads. Every source publication,
store, allocation and physical PHA/PLA stays. Full logical u16 parameter
snapshots remain mandatory even where only the low byte is physically read.
Literal high producer folding changes spelling, not the logical word value.
Numeric, indexed, indirect, MMIO/ROM and ZP reads remain; public/module/placement,
image and hardware observers retain their gates.

Matched masked static: 301→292 B, 1,767,625→1,617,545 measured cycles (8.490%).
Matched masked stack: 336→327 B, 2,010,215→1,860,135 cycles (7.466%).
Both save 14 cycles per call; resident working RAM stays26/24 B respectively.
Original/default nested stack:397→389 B, 3,199,183→3,113,551 cycles (2.677%).
Retained XOR stack:399→393 B, 2,699,637→2,634,171 cycles (2.425%).
Twelve other original profiles, six public sources and three other retained
parameter profiles are identical. Keep all20 private benchmark profiles.

Of345 corpus sources,27 improve: -295 code bytes, -4,128 cycles, zero data
reclamation. Actual traces attribute4,122 cycles to instruction edits and6 to
branch-page movement. No RAM/frame/ZP reservation or peak shrinks this round.
Common321 exact-input R137–193 totals: -5,765 B / -76,598 cycles. Wider totals
are not interchangeable with this common-baseline subset.

Verification:1,346 Zig +14 report tests; full host230 language passes/571
compile failures/9 runtime failures/109 smoke;74 section checks;6 VICE steps
across both masked conventions and original nested stack. Changed source domains
962,560 fresh pairs;892,928 additional full-hardware repeats;7,450,624 separate
identity transfers. Logical primitive proof covers2,547,712 paired cases over
all256 statuses and four rotating SP contexts, including wrap (not the full
Cartesian product).60 benchmark and27 complete corpus instruction traces.
Negative controls:30 constant premises,6 runtime source/read corruptions,
27 stack-window premises,12 protocol mutations, plus hardware mutation coverage.
ReadPoint tables are unique-PC lookup tables: row order may differ; PCs, logical
cells, widths, addresses and cardinality remain exact. Reversal is confirmed by
69,632 additional unchanged-domain strong replays; duplicate PCs reject.

Debug host compilation medians increased about6–10% on small call examples;
the larger spreadsheet control was effectively flat (-0.46%). Alternating
samples ran alongside native proof work, so these are indicative local costs.
Record this tradeoff; cache/reuse CFG analyses or cheaply skip inactive passes
when profiling justifies it. Target CPU gains are independent of host timings.
The final rebuild after test assertion changes has a distinct Debug executable
hash; bind it separately by exact assembly equality to the measured checkpoint.
Do not relabel the old measured executable or fabricate new timing runs.
See [round report](BYTE_CONSTANT_MASKS_R193.md).

## Round194: dead hardware temporaries

Same-source masked static292→282 B /1,617,545→1,328,105 cycles (17.894%
fewer); stack327→317 B /1,860,135→1,570,695 (15.560%). Both save27 cycles
per call and10 bytes. Original14/default/expression rows and retained4 XOR
profiles stay identical. Six of345 corpus programs save24B/147cy, including
three Oscar64-derived odd-constant multiplication configurations. No allocation,
resident working RAM (masked26/24B), stack reservation or measured peak changes.
Common321 exact-input R137–194 totals:-5,789B/-76,745cy.

The late pass removes exact closed balanced PHA/PLA packets with A-preserving
register-only bodies, plus neutral X/Y round trips. No labels, calls, branches,
memory access or logical source event may intervene. If PLA's live NZ is not
already A-derived, retain ORA#0: same bytes as the pair,5 cycles faster. Close
ALL removed flag kills before reverse queries. Consecutive pops otherwise can
incorrectly use each other's removed NZ definitions; regression and all-status
family cover this explicitly. Source/store/allocation/public/module/placement
and observer contracts remain unchanged. This is the existing ABI's explicit
permission to omit private temporaries, not a newly weakened hardware ABI.

1,351 Zig+14 report tests; full host230/571/9/109;74 section checks; four VICE
steps across both calling conventions.139,264 fresh source/oracle pairs and
139,264 additional full-hardware lifetime repeats;2,621,440 primitive pairs
cover every byte/status in all four SP contexts (0/7f/f7/ff).23 independent
certificate negatives/10 actual positive families;9 runtime lifetime negatives,
including extra real PHP/PLP preserving raw CPU.60 benchmark+6 complete corpus
traces explain all instruction/page changes, with no page gains this round.

The stronger source engine now accepts only independently assembled exact old
push/pop PCs and new logical-end PCs. It checks actual saved A/SP/address and
matching lifetime. Every other event, active byte, source snapshot, raw ABI,
return identity, port and ordinary RAM stays exact. Only the certified free
cell after its pop may differ; actual writes clear it, real stale reads reject.
JSR/RTS/PLP have known dummy reads of current free SP; normalize only their
unused value, retaining the event/address. Pinned Peddle exposes RTS/JSR/PLP
idle reads, but PLA_2 increments SP without an idle-read callback: record this
coverage gap instead of claiming every physical bus cycle was checked. No
Peddle vendored code was changed. Full source/flags/pop semantics are checked.

Initial measured compiler28e91d6d80e5bfb490c59723c0c2a55726ac6394be4a8560386363533ce8a2a6
remains frozen. Final compiler after the consecutive-kill fix is
d6a18aa4a52c025de23ba31653b3556c4823fe97575ef6a602031417c9b489d2;
365 actual saved target assemblies are identical. The new synthetic regression
is separately executed on final production code; samples are not relabeled.
See [round report](DEAD_HARDWARE_TEMPORARIES_R194.md).

## Round195: short Y-register loans

The late backend replaces exact PHA/high-byte/TAX/PLA saves with TAY/body/TYA
where source-aware Y liveness proves the original Y unused. Each saves3 cycles
and one temporary hardware byte, with zero PRG growth. Read-free cycles can
close liveness; all exits/readers/unknown boundaries remain checked. A least
fixed point checks every actual caller for private return Y liveness. Explicit
frame policies remain retention/ABI roots; they do not make Y a source return
value. Source/module/placement/export/image/hardware observer guards remain.

Same-source measured changes versus R194:
- masked static:282B stays;1,328,105→1,263,785cy (4.843%), HW peak7→6;
- retained stack XOR:393B stays;2,634,171→2,601,438cy (1.243%), HW11→10;
- direct static XOR:269B stays;1,252,635→1,154,436cy (7.839%), HW7→6;
- addition static:281B stays;1,381,705→1,285,225cy (6.983%), HW7→6.
Masked stack stays317B/1,570,695cy/HW8; original14 and other retained static XOR
also stay identical. Keep all20 private profiles and both conventions. Resident
working RAM, ZP and software-stack reservations/high-water stay equal. Across345
corpus programs only mixed stack-to-static bridge changes:0B/-6cy. Common321
R137–195 exact-input totals:-5,789B/-76,751cy. No new code/data size saving.

1,358 Zig+14 report tests;183 targeted tests; full host230/571/9/109;74 sections;
4 VICE steps across changed static and stack sources. All six retained/masked
source domains execute freshly:417,792 pairs, including278,528 changed and
139,264 unchanged pairs. Exact full source words/read points, raw A/X/P/SP,
entry Y, root/final Y, frames, ports and hardware lifetimes remain checked.
Only Y at individually bound private RTS sites proved dead at ALL callers is
normalized. Corrupt even an unread full-word high snapshot and the engine fails.
No whole-register or hardware-page masking is used.16 static negative controls,
5 positive graph/source controls,4 runtime negatives.11,755,520 primitive pairs:
20 families ×587,776 nonduplicate grids, all byte pairs at8 flag edges and
256 samples for each other status, with four rotating SP contexts including
wrap. All statuses are represented; this is not the full Cartesian product.
60 benchmark+1 complete corpus opcode/page traces explain every timing delta.

Also retain NZ refresh after decimal-capable ADC/SBC: NMOS decimal flags may
refer to an intermediate A, so PLA's result NZ cannot be inferred directly.
A live flag consumer requires ORA#0; a genuine later NZ kill still permits
removal. Source arithmetic domains remain D-clear; all-status backend grids
include the new synthetic ADC/SBC refresh regressions. No saved source image
grows. The pinned Peddle PLA dummy-read omission remains outside callback proof.

Debug host compile medians: roughly0.3–0.5% higher for small static examples,
2.1–3.5% higher for stack examples; spreadsheet effectively flat (-0.06%). Raw
samples and executed driver remain archived. A copied R193 setup-description
sentence was corrected; uncontrolled background load is not a Peddle load claim.
Measured/installed compiler1b969792ceeb7bf97f1c767807ce6865fa886dfeb4c84ff494e7fed5bada8aa8;
exact measured R194 baseline28e91d6d80e5bfb490c59723c0c2a55726ac6394be4a8560386363533ce8a2a6.
[R195](REGISTER_TEMPORARIES_R195.md).


## R196 optimization continuation

Implemented late known A/X/Y constants and neutral ORA/EOR/AND→LDA identities,
then reverse source-aware pure A-producer removal. No language/config artifact
changes. Exact before1b969792…/after8ba54e4f… compiler snapshots retained.
Both masked static/stack save2B and21,440 aggregate cycles each; seven corpus
programs save17B/58cy; all memory usage metrics remain equal. Full tests,
independent source/primitive/read-side-effect proofs, traces and targeted VICE
pass. Archive and replay audit accompany KNOWN_BYTE_VALUES_R196.md. Next inspect
actual nested/loop output and existing shift/affine passes for a larger gain;
use measured candidates and preserve logical virtual source values.


## R197 optimization continuation

Added late stable owned reload removal using existing byte value numbers and
source-aware simultaneous NZ proof. Effective first-class frame policies remain
part of arena guards; no language changes. Original nested static now293B/
1,930,261cy; retained static XOR282B/1,492,677cy, addition static278B/1,242,345cy,
masked static277B/1,199,465cy. Other16 profiles unchanged. Full host/unit,
487,424 fresh source pairs,720,896 primitive pairs,16 static/six runtime
negatives,62 traces and four VICE steps pass. New actual CPU register read points
preserve logical reads/full words without shadow-supplied values or register/
hardware masking. Before8ba54e4f…/afterea3386c6… and all evidence archived in
OWNED_RELOADS_R197.md. Pure-result probe is diagnostic only; investigate its
closed-image candidates next, preserving source observations and all flags.


## R198 optimization continuation

Implemented final pure CPU dead-result removal with source-aware full write
masks, own/later kill closure and unchanged public/module/image/stack guards.
No memory/stack operation or source observation disappears.12 corpus programs
save26B/821cy; all20 private calling profiles unchanged.1,376 Zig+14 reports,
160 targeted, full measured/final host suites,1,900,544 primitive pairs,32 static
negatives,72 traces,74 sections and two literal-IO VICE steps pass. R197 source
proof transfers487,424 exact pairs; no fresh source-domain count is claimed.
Test-only assembly expectations and observable arithmetic-selection results
caused a Debug rebuild; all365 final emissions and full final host execution
certify installed169e24fc… against measured d03f1a30…. Beforeea3386c6… retained.
Next address the conservative image/alias proof gates behind broader candidates,
or measured loop/induction costs; keep scope concrete and source values exact.


## R199 comparison/research increment

Production remains R198169e24fc…; no new pass or ABI change. Refreshed original
six ZeroPage and12 pinned Oscar/Prog8 configurations:4,242 fresh protocol calls.
Oscar native remains the primary cycle target; Prog8 loses leaf/nested size/time
but wins branch time. Separate lifecycle/timed ZP and hardware counts. Early
inliner repeat does not inline nested update because pre-cleanup growth exceeds
caller short-branch budget. Late body fits but has internal shift branch. A
separate closed-CFG/no-hardware-body probe produces293→289B,1,930,261→1,801,813cy,
6→4B hardware peak; all225 cases pass and each saves12cy per iteration. It is
not shipped: logical call/source-word/erased-return-frame proofs are next.
R199 record, source snapshots and design requirements retained. All temporary
src shims removed; main thread only, no commits/worktree/remote actions.


## R200 optimization continuation

Implemented late private single-call inlining for closed internal branch/loop
bodies after final CPU cleanup. Early behavior stays separate; explicit policy,
public/module/DLL/placement/image/native/hardware guards remain. No source/ABI
setting changed. Compiler 9436dbae… replaces verified R198 final 169e24fc….
Seven of20 profiles shrink4B and lower lifecycle hardware peaks2B; nested static
now289B/1,801,813cy (−6.654%). Other13 profiles, including all stack counterparts,
remain exact. Working/static RAM, ZP and SW written/reserved usage stay equal.
Across345 inputs,21 shrink164B/20,114cy net:22,452 removed call cycles minus2,338
branch-page cost. Integration/zero-page tic-tac-toe regress638/376cy, disclosed.

1,381 Zig+14 reports,173 targeted, full host,74 sections,487,424 fresh strong
source pairs,196,608 all-status backend pairs,23 static/four runtime negatives,
21 complete golden/opcode/cycle replays and ten source cases/four VICE steps
pass. Every erased physical return frame is individually bound; actual source
registers/full words remain checked. A stricter optional broad corpus raw
bisimulator is incomplete for relocated pointer bits/unused speculative fetches,
not counted as accepted proof. No checks were relaxed to make it pass.

Record/replay freezes3,088 hashes/92 source archives. Installed exact candidate
without a later Debug rebuild; source refactor preserved, no commits/remotes or
subagents. Common321 R137–200:−5,995B/−97,744cy. Next measure dead-result/reload
cleanup exposed by the late moved body, then larger alias/carried-state work.
[LATE_CLOSED_INLINE_R200.md](LATE_CLOSED_INLINE_R200.md). Overall goal stays active.


## R201 optimization continuation

Installed2406a7d7… against R2009436dbae…. After a successful late inline, run
one existing dead-CPU pass then one existing owned reload pass. No fixed-point
loop:20 profiles/21 affected corpus inputs show no further assembly changes
from four more cleanup probes. Nested static now285B/1,737,589cy, another4B/
64,224cy (3.564%) saving. Other19 profiles remain exact. Memory/ZP/software/
hardware metrics all remain equal. Nine corpus inputs save19B/374cy net:340
instruction plus34 fewer branch-page cycles. No new regression; prior R200
tic-tac-toe regressions stay in the baseline. Common321 R137–201:−6,014B/−98,118cy.

1,385 Zig+14 reports,197 targeted, full host,74 sections,139,264 fresh nested/
affine source pairs,10 static/five runtime negatives, nine complete golden/
opcode/page replays and ten source cases/four VICE steps pass. Two unchanged
production algorithms retain prior all-status evidence;0 fresh backend primitive
pairs claimed. Source proof merges logical word snapshots and actual publications
in raw-line order when they share a PC, preserves raw physical/root CPU and all
hardware events, and checks587,776 actual register read replacements. Retained
typed RMW reads stay physical. An initial affine assembly expectation was updated
for a genuinely dead Y=1 after inlining; its actual source separately passes69,632
full word/count oracle cases. Initial failure log retained.

Exact replay freezes3,104 hashes/93 source archives. No later compiler rebuild,
subagents, commits or remote actions; first-class sources preserved. Next design
readonly parameter coalescing across closed branching/nested inline contexts,
including full formal words, caller lifetimes and independently proved high bytes.
[POST_INLINE_CLEANUP_R201.md](POST_INLINE_CLEANUP_R201.md). Overall goal active.


## R202 resumed optimization: closed inline parameter coalescing

Installed72a865a2 against2406a7d7. Nested static285→269B,1,737,589→1,566,325cy,working25→21B; three other static profiles each−8B/−1,800cy/−2 workingB. Sixteen profiles/all345 corpus exact; every stack counterpart retained. Source-owned examples/refactor unchanged. Full1,394Zig/14report/191target/host/74section gates,278,528 fresh source pairs,14static/6runtime negatives,36 opcode/page traces and10 VICE oracle cases/4steps pass. Archive5,060 hashes/93 source snapshots; prototype33579 target proofs bind final72a through365 exact emissions. Common321 sinceR137−6,014B/−98,118cy unchanged. Detailed limits and next byte-parameter target: CLOSED_PARAMETER_ALIAS_R202.md and NEXT_FEATURE_PLAN.md. No commit or subagents.


## R203: byte parameter coalescing and first-class byte benchmark pairs

Installedcfa7b445 against72a865a2. Matching u8/i8/bool ordinary byte parameters extend closed mode; early/word eligibility preserved. New byte branch/nested static each−4B/−49,100cy/−1 workingB; stack pairs exact. All original20 profiles exact,24 total;1,028 native calls/compiler fresh and4,628 transfer via exact images. One corpus fixture−24B/−6,144cy/−6 workingB,344 exact; common321 sinceR137−6,038B/−104,262cy. 208,896 source pairs include actual u8/bool/i8 formals;17 static/6 runtime negatives,19 opcode/page replays,1,399Zig/14report/4protocol/196target/fullhost/74sections/20VICE cases8steps pass. 369 target bindings and5,144 hashes/98 unchanged-or-new source archives. New runner derives reserved frame bounds from source-emitted maps; written usage stays separate. Detailed caveats and next no-read snapshot target: BYTE_PARAMETER_ALIAS_R203.md / NEXT_FEATURE_PLAN.md. No commit/subagents.


## R204: late unread private parameter storage

Installed72789fda againstcfa7b445. Existing DSE proof now has a bounded late-parameter mode, logical nested callers and closed windows; early/general/real modes retained. Static addition266→258B,1,237,845→1,152,085cy (−6.928%),working24→22B. Other23 profiles exact; three corpus fixtures−24B/−24cy/−6 dataB. Common321 sinceR137−6,062B/−104,286cy. 69,632 source pairs,131,072 separate production backend pairs,19 static/6 source-runtime/2 backend controls,1,404Zig/14report/4protocol/208target/fullhost/74sections/12traces/10VICE4steps green.369 prototype/final bindings,5,216 hashes,98 unchanged source archives. Native after225 changed cases fresh; before/all other timings transfer by exact bytes. VICE stack control shares the recurrence but has a different root layout; no nonexistent addition-stack profile claimed. Next commutative operand reuse from actual available A/AX facts. No commit/subagents.

## R205 complete: commutative operand selection

Verified compiler7d924bd3… replaces72789fda… after final record audit. Source refactor preserved:98 prior archives exact, no example edits. Main thread only. Six of24 profiles save3–6B/3.580–8.431% cycles;18 exact including every stack counterpart; RAM/ZP/software/hardware footprints equal. Seven of345 corpus programs save63B/826cy (824 removed instruction cycles plus2 favorable branch-page cycles). Common321 sinceR137:−6,125B/−105,112cy. Full record: AgentWorking/optimization/round205-commutative-operands.json; explanation COMMUTATIVE_OPERANDS_R205.md; next bounded follow-on cleanup in NEXT_FEATURE_PLAN.md. No commit/reset/worktree/remote/push, overall goal remains active.

## R206 complete: unread parameters after operand reuse

Verified compiler33e02b3b… replaces7d924bd3… after final audit. One conditional existing cleanup after successful commutation, no algorithm/type/ABI/policy widening. New pipeline source test was red and is green for private parameter elision and public parameter retention. Expression static228→220B,931,385→845,625 protocol cycles (−9.208%),working21→19B. Other23 profiles/all345 corpus programs exact. All98 source/refactor archives preserved; no commit/reset/worktree/remote/push. Fresh source69,632 pairs,19static/6runtime negatives,1410Zig/14report/4protocol,74sections/fullhost,10VICEcases/4steps,369bindings; backend131,072 inherited through4 regenerated exact kernels,0 fresh backend pairs. Record: optimization/round206-post-commute-parameters.json. Next pointer census70 slots/21profiles retained as hypothesis and NEXT_FEATURE_PLAN.md prioritizes its typed proof. Main thread only; overall goal active.

## R207: const-pointer storage cleanup verified

Main thread only, first-class sources/refactor preserved. Compiler f2995958… replaces R20633e02b3b… after complete record replay.21/24 profiles improve24–32B/6–8 ordinary workingB; each benchmark invocation saves24/32cycles. Three default-static controls/all345 corpus images exact. All24 static/stack profiles retained;4949 changed after calls fresh,707 unchanged transferred.1,462,272 fresh source pairs,196,608 fresh backend pairs,17static/fourruntime/threebackend adverse controls,224opcode traces,1415Zig/14report/4protocol/74section fixtures/full host green. VICE20cases/eightsteps,369 exact final bindings,103modulePRGs/818sidecars equal,98 source archives/6740 hashes frozen. Original321 remains−6125B/−105112cy sinceR137. Next: census bounded private inline argument TAX/TYA/TXA cancellation; restore exact group-exit raw CPU and preserve full typed actual source values. Goal active; no commits/remotes.

## R208: private inline word transfers verified

Main thread only; first-class source/refactor inputs preserved. R2088ad608ff… againstR207f2995958…: primary staticleaf202→199B/947425→883105cy,defaultstatic197→194B/1029585→965265cy,each−64320cy/6cy per iteration;all memory/ZP/stack equal. Other22 profiles/all345 corpus exact.139264 fresh source pairs/8912896 backend pairs,17static/fourruntime/eightbackend adverse controls,22opcode/page traces,1420Zig/14report/fourprotocol/74sections/fullhost pass. VICE15cases/sixsteps,369 prototype-production bindings,103modulePRGs/818sidecars exact,98 source archives retained. Next actualcensus: five full readonly-alias argument snapshots followed by register kills; nominal6B/eightcycles perhit requires explicit complete actual-RAM source carrier and bounded producer proof. Zero immediate-LDX/TYA matches. Goal active; no commits/remotes.

## R209: complete RAM argument producer cleanup verified

Main thread only; R20914d4fa25… againstR2088ad608ff…. Five profiles each−6B/eightcycles periteration;primary staticleaf199→193B/883105→797345cy (−9.711%),nested245→239B/1560925→1475293cy (−5.486%),expression196→190B/840225→754465cy (−10.207%),directXOR233→227B/1144536→1057248cy (−7.626%),addition228→222B/1060925→975165cy (−8.084%). All allocations/ZP/stack equal;other19 profiles/all345 corpus exact.1125 changed after calls fresh/4531 exact transferred.348160 source pairs/4456448 backend pairs,18static/fiveruntime/eightbackend negatives,54traces,1425Zig/14report/fourprotocol/74sections/fullhost and35VICEcases/14steps green.369 production bindings/103modulePRGs/818sidecars exact,98 source archives/6516 hashes frozen. Original321 sinceR137 remains−6125B/−105112cy. Next: extra callee TAY variant of R208 in static addition (nominal4B/eightcycles), then explicit full-word carry publication/fusion in measured static leaf packets. RAM carriers are point-in-time actual values, fail-closed for register-only consumers. Goal active; no commits/remotes.

## R210: extra inline low-save coalescing verified

Main thread only. R2108c5819fb… againstR20914d4fa25…; staticaddition222→218B/975165→889405cy (−8.794%)/16workingB equal.23 profiles/all345corpus exact; all24 static/stack profiles retained.225 changed aftercalls fresh/5431 exact transferred,5656beforecases viaexactR209.69632 freshsourcepairs/17825792 freshbackendpairs acrossold/newshapes,20static/fiveruntime/16backend controls,11traces,1428Zig/14report/fourprotocol/74sections/fullhost green. VICE10cases/foursteps;stack correctness control shares recurrence but protected root differs.369bindings include24freshR210profiles/345cachedR209prototypecorpusemissions explicitly exact current before/after;no freshR210prototypecorpus claim.103modulePRGs/818sidecars exact,98sourcearchives/6549hashes frozen. Original321 sinceR137 remains−6125B/−105112cy. Nextbundle: three actualcarryfusions; cross-X highoperandselection threecandidates(defaultleaf/nested), then typed unread const scalar cells if exposed. Keep RAM producer cleanup final and RAM-dependency proofs/barriers. Goal active;no commits/remotes.

## R211: resumed with first-class source artifacts preserved

Main thread only. Integrated high-byte cross-X commutation, late typed const/mutable scalar-local storage cleanup with complete actual assignment publications/sealed real private bodies, and actual carry-byte widening fusion after readonly argument cleanup. Original type/mutability/public/module/stack policies and all98 source/refactor archives remain unchanged. R21145a186ea… versusR2108c5819fb…; five static profiles save4/13/32/12/8PRG bytes and6/14/36/14/8cycles per iteration; working0/−2/−4/−2/−2B, ZP/software/HW equal. Full24profile static/stack/source-policy matrix retained;19exact. Defaultnested287→255B/2306605→1921261cy/23→19workingB. All five gains total69B/835584protocolcycles across separate images. One additional corpus fixture−2B/−16cy, consisting14instruction/2indexed-page cycles. Original321 sinceR137−6127B/−105128cy; don't combine that corpus total with calling profiles.

348160freshsource/32309248freshbackend pairs,26certificate/11runtime adverse controls incl equal-valued wrong identities and real extra PHA/PLA equal CPU;56opcode/page traces/all1125changedprotocol-case deltas.1439Zig/14report/fourprotocol/74sections/fullfresh prototype+production host;35VICEcases/14steps normalIRQ, fivechanged sourcefamilies+real leaf/nested stackcontrols.369fresh exact emission bindings,103modulePRGs/818sidecarsexact,98unchangedsourcearchives/7243hashes frozen. Backend status/invalidBCD domain separatefromD-clear source domain; derivedremainingregisters/fourSPs notall-state theorem, PeddlePLAcallbacklimit retained. Nextplan targets broader measured loops/recurrences and stack work; no subagents/commits/remotes. Overall goal remains active.

## R212: structural word recurrence, static/stack/scalar evidence

Main thread only, first-class refactor preserved. Installed `aa1ed075…` after final audit against R211 `45a186ea…`. Source-proved pure private u16 recurrence plus target-specific byte arithmetic, bounded native/alias/effect/entry audit and typed orphan helper CODE/FRAME cleanup. Original AST/types/mutability/source conventions stay intact; intermediate private values explicitly unavailable, final actual state/index and raw return ABI preserved. Primary nested239→263B/1475293→74211cy/15→13workingB;default255→249B/1921261→70611cy/19→13workingB;HW4→4/6→4,ZP/software budgets equal. All22 other profiles exact.16 primary count1 cases regress12cy, count0 exact. New repeated-RAM static fixture987→947B/77919→2817cy; matching legal stack/scalar controls exact. Original345 corpus exact; original321 sinceR137−6127B/−105128cy remains separate.

348160 direct native source/ABI pairs;1,644,167,168 algebra cases;37 independent original-AST/typed-allocation/whole-edit certificates;630 family/54 new-fixture assertions;13 independent adverse mutations;26 opcode/page/region traces/all450per-case deltas.1456Zig/14report/4protocol/74sections/full prototype+production host233/571/9/109;21 normal-IRQ VICE cases/6steps.407 exact prototype/production emissions plus348 fresh final-binary corpus bindings after test-only/debug-line changes;98 unchanged source/refactor archives;103modulePRGs/818sidecars exact. D-clear source domain; no arbitrary decimal equivalence. Actual operand/return/stack events audited including explicit NMOS branch-page/RTS prefetch and Peddle PLA callback limitation. Nextplan targets resolved stack argument/frame-state packets with overflow/mixed/recursive/public controls. No commits/remotes/subagents. Overall goal active.


## R213: installed stack register packets and widened-byte bias

Main thread only; first-class source/refactor artifacts preserved. Installed `247e2f93…` against R212 `aa1ed075…` after5846-hash audit,372 prototype/production emissions and348 fresh final-compiler corpus bindings. Six of24 static/stack profiles improve with18 exact controls: nested stack365→359B/3108151→2936951cy (about5.5%); leaf253→254B/1459815→1416967cy; XOR369→370B/2596038→2552428cy; byte nested355→353B/2801693→2715768cy. Default-stack leaf/nested share those gains. One-byte growth remains explicit. All working/ZP/software-stack/HW budgets equal.1382 fresh changed-profile calls have no regression. Nine of348 corpus programs total−32B/−4906cy; original321 sinceR137−6142B/−106181cy remains separate.

Dead X/Y materializes literal frame/pointer stores without spilling actual returned A; INY/STX stages high X when changed A is dead; widened-byte high0..8 uses actual low carry with required Y/C/V/NZ restoration. Full source types/word frames/capacity/link/overflow/real calls remain.1468Zig/14report/4protocol/74sections/full prototype+production host;15,597,568 bounded backend pairs/479232 source pairs/19 adverse cases/78 opcode-page traces/56 normal-IRQ VICE cases16steps pass. Source D-clear and backend arbitrary-status domains remain distinct; exact spill/free-slot idle-event exceptions are documented.103 module/placement PRGs/818 sidecars/98 original archives exact. [Detailed evidence](STACK_REGISTER_PACKETS_DESIGN_R213.md). Next: measured public/module body cleanup and additional matched real-call static/stack examples, preserving exports/ordinals/frames/state/relocation contracts. No commits/remotes/subagents; goal active.


## R214: explicit real-call coverage and module census (compiler unchanged)

Added three ordinary `.zp64` pairs for branch, word leaf and nested arithmetic with explicit static/stack helpers; original24 profiles/98 source artifacts remain exact. The installed compiler stays R213247e2f93…; the six new baselines compare fresh R212/R2131,414 timed cases each,24 actual native traces/160 typed helper entries each, with no per-case regression. Complete parameter RAM, full AX results and physical return/SP/source stack pointers are checked; six executable missing-call mutants reject. New four runner tests are integrated into optimization-report-test alongside14report/4byte tests. All six current images pass42 normal-IRQ VICE oracle cases/12steps via exact original native bodies. Stack leaf253→254B/1459815→1416967cy; nested365→359B/3108151→2936951cy, reproduced R213 gains, not additional savings. Explicit static profiles stay310/258/379B and1765929/1700525/3667806cy. Complete code/RAM/ZP/software/HW accounting retained. All30 profiles are inventoried at build/opt-after/round214/profile-builds.json.

Read-only100-module census:8 transfer bytes but7PRG bytes (one alignment fill absorbs deletion);12 driver literal candidates70B outside payloads. All assemble with unchanged relocation notes/anchor operand text. No production pass/guard changed; public/relocated semantic proof still required. Optional root census shim archived under temporary/. [Results, limits and next work](REAL_CALL_BENCHMARK_BASELINE_R214.md). Main thread only, no commits/remotes; overall goal active.


## R215 installed: static byte bias and retained word packets

Installed16986594cebfcc6943e1d9a6d2e2c1d4d1f2f0ea966cbe7ee792c5e4a3585d31 againstR213247e2f93… after16964-hash audit/380 final emissions/106 source archives and six installed smoke compiles. First-class refactor/104 prior sources preserved; main thread only, no commits/remotes. Four of30 profiles improve: explicit static nested379→332B/3667806→2973917cy/27→23workingB (18.918%); leaf258→250B/1700525→1604077cy/19→17B (5.672%); static XOR−1B/65432cy; direct XOR−3B/76343cy.26 exact including every stack counterpart; ZP/SW/HW equal. All7070 before/after cases fresh, no regression. Separate348 retained corpus−24B/4420cy; new static fixture+3B/−43cy with stack exact. Original321 R137 history−6156B/106917cy.

Shared static/arena carry recipe admits90 BCD-stable high constants; native PHA/PLA word patterns expose operand selection and existing typed private scalar cleanup. Actual three reclaimed u16 locals keep original declarations/mutability and AX assignment publications; full parameters/calls/raw ABI stay.1475Zig/14report/4byte/4real-call/74sections/fullhost235/571/9/109;8,377,088 native pairs/278528 source pairs/5,955,584 physical boundaries/2,938,880 local assignments; three adverse cases including real balanced spill with equal logical/root endpoint;900 opcode/cycle traces and74 normal-IRQ VICE cases16steps pass.103module/placement PRGs/818sidecars exact. Detailed domains/limitations, component matrices and history in BYTE_BIAS_WORD_PACKETS_R215.md and optimization/round215-byte-bias-word-packets.json. New complete30-profile final inventory at build/opt-after/round215/profile-builds.json. Next audit actual return/caller demand and documented ABI before more aggressive register use; do not globally declare outputs dead or weaken root contracts. Goal active.

## R216: return-demand foundation and measured loop target

Main-thread-only analysis increment; ordinary emission/installed R215 unchanged. Added test/QA native return-demand fixed point with actual caller/callee effects, protected roots/source events and mutation invalidation. Eleven focused tests; full1486/14report/4byte/4real-call pass. Actual CLI-loaded350 corpus+30 profile census:178 image-guard admissions, zero extra return-only pure removals, zero ordinary static Y bridges. Existing coinductive source-aware CFG reasoning exposes four remaining LDX0 loop candidates (two byte-bound fixture, static byte branch/nested one each); not yet selected/timed. R215 exact16964-hash/380-emission/106-archive audit preserved. See RETURN_DEMAND_CENSUS_R216.md and round216 evidence. Next late pure-value cleanup should use unread-cycle proof with own/retained removals visible; no return-mask relaxation. Keep CLV/zero-trip V semantics and all static/stack controls. No commits/subagents/new language flags.

## R217 installed: source-aware unread-cycle pure values

Installed normal compiler2b079e0b… against R21516986594…. New final pure-value cleanup uses existing opt-in coinductive CFG liveness, own/all accepted removals visible, source events/unknowns/full call+return CPU protected. No ABI/parameter/storage/hardware changes or new compiler flags. Static byte branch/nested each−2B/−25064protocol cy (2.16%/1.97%); other28 profiles exact, all30/7070cases per compiler fresh and no regression. All memory footprints equal. Retained byte-bound fixture−4B/−2058cy/13working B unchanged; original321 history stays−6156B/−106917cy.1491/14report/4byte/4real-call, full235/571/9/109 host,74 sections,786432 primitive+294912 source pairs,917504 physical boundaries/41041920 source publications/436335232 data events,514 opcode traces,4 adverse checks,56 normal-IRQ VICE cases/10steps pass.103 module PRGs/818 sidecars/106 sources unchanged.380 exact normal CLI emissions and six installed smokes;4420 frozen hashes. Initial strengthened QA guard compile failure/stale-binary run caught/stopped, source/binary build binding added, final full source/trace/adverse checks rerun green. See UNREAD_CYCLE_VALUES_R217.md. Next larger target: actual private branch-selected u8 delta promotion into proven dead X with complete source assignment/alias/type/physical ABI proof; not implemented. Main only, no commits/remotes.


## R218 installed: actual private byte selection in X

Normal960e189a… replacesR2172b079e0b… after7981-hash audit and six exact installed compiles. Static byte branch242→230B/1135288→1030798cy (9.20%)/17→16workingB;29 other fresh profiles exact incl all stack and six real-call cases. All7070 cases per compiler fresh, no regression. All350 retained corpus images exact; new literal static fixture−12B/7090cy/oneworkingB with stack exact.108 source archives/103modulePRGs/818sidecars preserved.1497Zig/fullhost/74sections,12648448 primitive+163840 complete-source pairs, raw ABI/full parameters/retained RAM/hardware journals, actual selected assignment edge oracle, four adverse checks/257opcode traces/46normalIRQ VICE cases pass. Complete382 emissions use the installed normal compiler. Original321 history unchanged−6156B/−106917cy. Actual X source publication cannot occur when a branch bypasses the defining instruction at a same-PC join marker. Next general CFG ordinary-RAM reload availability, with full path/register/alias/NZ proof. No commits/remotes/subagents; goal active. Details SELECTED_BYTE_REGISTER_DESIGN_R218.md.


## R219 installed: general all-path ordinary RAM reload availability

Installed02b2a19d46fdbdad78b8949ffbea6526dfa01373cc1ec11c564df8fe594554c9 againstR218960e189a… after4559-hash audit/382 normal emissions/108 unchanged sources/six exact installed compiles. General retained same-register/same-owned-byte A/X/Y reaching definitions over all acyclic actual CFG predecessors; own/all removals absent in source-aware NZ proof. No assumed callee register preservation or raw ABI relaxation. Five of30 profiles improve/no per-case protocol regression,7070cases percompilerfresh: staticnested−3B/900cy,defaultnested−3B/900cy,maskedleaf−3B/42880cy (4.21%),bytebranch−6B/85712cy (8.32%),explicitrealcallstaticbranch−3B/36084cy (2.04%). Other25exact,allworking/ZP/software/hardwarebudgets equal. CombinedR218/R219 bytebranch242→224B/1135288→945086cy/17→16workingB; oneRAMbytegainsolelyR218. Full352corpus37changed−354B/10601cy;two explicit branch-page regressions spreadsheet_numbers+36cy andbyte_bound_induction+204cy, independently explained as−16+52 and−52+256base/pagecycles. Original321history−6495B/111862cy.103modulePRGs/818sidecarsexact.1506Zig/fullhost237/571/9/109/74sections,25167360 nativepairs/491520 fullsourcepairs,21667840 physicalboundaries/114201600 actualpublications/643617792 retaineddataevents/52311040certifiedremovedreads,5faults/1189opcodetraces/74normalIRQVICEcases16steps pass. Actual branchsample QA trace argument corrected to preserve allfour inputs; runner rebuilt/bound/fullproofrerungreen. Details RAM_RELOAD_AVAILABILITY_R219.md/optimization/round219-ram-reload-availability.json. Next branch-page-aware private function/loop placement, guided by both regressions. Main only,no commits/remotes;goalactive.


## User priority steering after R219 (2026-12-09)

After the bounded current branch-page work, prioritize broader recurrence/loop transformations, reduced software-stack overhead, and making existing optimizations safely applicable within complete applications. The user's assessment treats remaining application gaps as substantial work, not evidence to stop after successful microbenchmarks. Updated NEXT_FEATURE_PLAN.md with an application hot-cost/guard-decline census and candidate matrix, and OPTIMIZATION_ROADMAP.md with the standing priority policy. Rank dynamic savings and reusable application coverage against implementation plus proof/maintenance effort; allow an enabling application-coverage proof to move ahead when its value is higher. Preserve full source/ABI/public DLL/IO/IRQ/stack contracts, first-class artifacts and static/stack analyses. Peddle first; batch broad checks/VICE at meaningful increments. No new performance claim or compiler change from this planning update. Main thread only; goal remains active.


## R220–R221: highest-impact priority and closed linear recurrences

R220 read-only 384-source/artifact census measured current private-proof coverage and real complete tic-tac-toe/spreadsheet baselines. Eight source recurrence summaries include four unsummarized linear profiles. Bounded exact-assembler padding trials explain old page penalties but are not production gains; defer layout machinery. Twenty-seven saved-frame-link packets remain hypotheses with unresolved readers/indirect consumers. Full application asm/image/stack effect proofs remain conservative. See APPLICATION_OPPORTUNITY_CENSUS_R220.md.

R221 normal compiler f2656629… is accepted for source-proved s'=s+i+b: parity-factor BEFORE modular reduction, at most eight product steps, original full types/params/zero-trip/raw ABI and protected roots. Four leaf profiles save 646919/732679/668359/646919 cycles with +50/+44/+49/+50 PRG bytes; 26 exact profiles include all stack and six explicit real-call controls. Sixteen count1 cases per changed profile regress 30/22/28/30 cycles. Contrary to provisional notes, count0 saves four cycles from the independently certified late header reload removal, not an exact cycle count. Original 352 corpus images and both full applications are exact. New literal static fixture −79819 cycles/+43 PRG bytes, working15→13 and host hardware stack3→2; stack counterpart exact.

1510 Zig/14report/4byte/4realcall; full239/571/9/109 host;74 sections;1633280 native recipe pairs;16777216 bias/count algebra cases;371200 actual enclosing-physical-entry source pairs;17 adverse checks;900 exact opcode traces;74 normal-IRQ VICE cases/16steps pass. Private fixture spill removal explicitly certifies exact old sites/SP/payload/LIFO and only released-slot RTS idle value differences; no general hardware mask. Original caller prefixes establish full word aliases and count inputs. QA ZP-equate/indexed operand/entry setup fixed and whole proof rerun. Full normal compiler source binding and final terminal host snapshot required; rejected premature snapshots retained as diagnostics. 103 module/placement PRGs/818sidecars and108 previous source archives unchanged; two new fixtures archived separately. Original321 history unchanged −6495B/−111862cy. Frozen evidence and six identical installed compiles gate installation; see LINEAR_WORD_RECURRENCE_DESIGN_R221.md and round221 record/installation. No commits/remotes/subagents; optimization goal active. Next saved-link proof versus reusable application-region coverage, selected by measured value/proof effort, then broader induction/reduction work.


## R222: unread saved-frame links, next application coverage

Normal compiler71a18ae0353f7867400c74742fea0a2e9754fcafb6e50c7d9b10499c5d305492 replaces R221f2656629… only after4650-hash frozen audit and six exact fresh installed emissions. Source original complete caller/callee frame/known-offset/call identity plus actual FP/SP and global full two-byte reader/alias proof removes obsolete saved-FP stores and existing source-aware cleanup removes their dead loads. Real parameter objects/frame/link capacity/traps/calls and full raw ABI stay; public/module/image/arena/ZP/HW observers decline.

Fresh30profiles/7070calls per compiler: natural/default/explicit-realcall stack nested359→349B/2936951→2808503cy each (−128448cy,4.37%); byte nested353→343B/2715768→2568468cy (−147300,5.42%). Other26exact; no per-case regression, allworking/ZP/reserved/allocated/written high-water/HW peaks equal. Timed-written coverage loses exactlytwo link bytes. Four of354 retained corpus inputs−120B/732cy,350exact; original321history−6615B/112594cy.103modulePRGs/818sidecars/110sourcearchives and fresh complete apps7677B/35058B all exact; no app speedup claimed.

1513Zig/14report/4byte/4real-call; full239/571/9/109host;74sections; eight independent complete original AST/whole-edit certificates;372224 actual native profile pairs with25873408 actual physical source entries/52726272 full parameter bytes/729754112 ordered actual events per phase; four full-main corpus traces/377real boundary events/15literal assertions;14adverse checks;932exact opcode traces;54normalIRQ VICE cases/12steps green. No CPU/source substitution or hardware idle exemption; source-certified two old link cells/writes only. QA setup failures and harmless negative mutation correction documented in SAVED_FRAME_LINKS_DESIGN_R222.md. Frozen before/after snapshots, implementation patch/code/design/next-plan archives and report round222-saved-frame-links.json retain history. No commits/remotes/subagents. Next actual app effect/alias/layout admission and broader loops; goal active.


## R223: verified application scalar range foundation

Installed R22271a18ae… unchanged. Internal original-AST unsigned scalar range query, ten new tests, no production optimizer integration. Actual full tic-tac-toe cellOffset214..542 and pixelOffset(cell result, full byte pixel)≤624; broad pixel full word stays full. Existing static/stack char discrepancy enclosed with16 native controls, no behavior change.1184000 physical complete-app helper executions,4124304 independent operator ring checks, four negative certificates;1523 Zig/report and full239/571/9/109 host green.354corpus+30profiles+twoapps exact,7070fresh profile calls;103modulePRGs/818sidecars/110sourcearchives retained.3218-hash frozen audit green. Original321 history remains−6615B/112594cy, all prior gains. See APPLICATION_RANGE_DESIGN_R223.md and optimization/round223-source-integer-ranges.json. No new speed/size/memory gain, candidate not installed, no new VICE invocation for byte-identical code. Next readonly per-access source origins with original bindings, unchecked-history invariant and native asm/runtime contract blockers explicit. Goal active, main thread only, no commits/remotes.


## R224: conditional source access ranges and measured original renderer baseline

Installed R22271a18ae… retained; no production consumer/promotion or target speed/size/memory gain. Shared original-expression query + immutable typed literal origins, exact original call-edge forwarding and full-width half-open access spans. Five new core tests/full1528Zig/report green. Actual original drawBoard→drawCell four volatile sites split screen[0400,0671)/color[D800,DA71); Board/all-context/alias/image safety explicitly unresolved.4608 physical board calls,41472cell/373248pixel calls,746496ordered writes/373248color bus reads/2668032parameter bytes; all original calls/stack/owned-frame/scratch/HW/visible journals validated. Four false span/full-word carriers reject. Source-bound final QA corrects initial6-byte peak assumption to actual7 from pixelOffset PHA/PLA. Per-case body cycles40683..49557/sum197529301 saved (12external cycles excluded); kernel baseline only, no full-main timing or comparison. Eight fresh natural/explicit static/stack/default/byte/app compiles exact, all named normal host sections exact, installed unchanged. No repeated broad host/354corpus/VICE for unused analysis, historical R223386/fullhost and R222behavior proofs retained. Original321 prior gains−6615B/112594cy unchanged. Details APPLICATION_ACCESS_DESIGN_R224.md; next context/origin evidence for selected loop/address consumer or broader measured loop transform if full-app proof cost is disproportionate. Main only, no commits/remotes, goal active.

## R225: measured closed affine sums (2026-12-10)

Parity factor before word modular reduction; reconstruct final source index and raw binary flags/last hardware spill, not only arithmetic result. Reuse complete existing admission, cap growth against compact running-term fallback, then reprove aggregate image visibility/separation/declared limit because a previously shrinking pass can now grow. Full source/native/actual call certificates cover both changed inputs;3563520 recipe pairs/107008 whole-program pairs and74VICE cases pass,1535Zig/fullhost/74sections green. One old fixture+90B/−9369cy; new runtime static3sum+260B/−3484032cy (84.16%), working/HW/ZP unchanged. Retain64 count0..3 regressions.30 matched ABI profiles and both complete apps unchanged; original321 history−6525B/−121963cy. No whole-app or competitor percentage.

Saved compiler already rejects full-word stack-loop benchmark additions with distant conditional branches; archived experimental source/asm/diagnostic is a correctness/enabling follow-up, not a valid stack performance result. Keep multiplication unsupported. Existing matched stack/static/explicit-call examples remain measured. No source narrowing or refactor rollback. Final compiler bb8ed76c…; frozen round225 record and installation.json bind promotion. Main thread only, overall optimization goal remains active.

## R226: stack condition range and canonical branch opportunity (2026-12-10)

Stack fallback conditions/for guards must use adjacent predicates and absolute distant edges, regardless of source body size or optimizer admission. Existing word-boolean removal consumes this canonical form: six prior fixtures net−132B/−3389cy; four wins and two retained short-for regressions (+6/+3B,+11/+5cy).30 matched profiles/both apps exact; original321 history−6526B/−121991cy.1537Zig/fullhost240pass/74sections, actual original source/native/VICE evidence green; source-bound normal ba53179f…. Saved R225 stack sums genuinely failed assembly; no fabricated old timing.

First-class full-word additions static/stack pair differs ONLY by ABI/arena:920/1214B and15644288/28914688cy over256cases. Static loaded918 includes27workingB; stack loaded1212 includes2workingB PLUS256B arena reserve/11B observed write high-water. ZP2/6B, additionalHW4/6B. Real six helper calls/full countbyte+seedword checked; no input/CPU substitution. Keep prior111 source archives unchanged and add three (114total). Preserve R225 multiplication-form sample. Next choose broader word-loop/stack traffic or a concrete regional application consumer from measured native output; no application speedup claim, no unsupported multiplication relaxation, main thread only/goal active/no commits. Frozen R226 record/install evidence controls promotion.

## R227: typed byte extension in real word comparisons (2026-12-10)

Consume `u8` as a virtual zero high byte, preserving the actual word high comparison and both operand orders. Shared selected frame planning/emission removes only now-unused compiler math scratch, with an EXTRA hardware-observer guard: general mixed staging/return addresses can be visible on HW page. Initial unit caught that omission; fix code, not test. Legacy mixed-always-two-scratch test now asserts stable mixed0/frame3 and effectful2. A test-only change altered normal binary identity, so final169eeaf6… ordinary evidence was refreshed; earlier2d7b… trials remain separate. Full source types/calls/public/module/ABI and rejection of unsupported stack exports/operators stay.

R226 additions stack−36B/−1569792cy over256cases (5.43%); new mixed mask stack−145B/−113440cy (29.12%), static controls exact. Mask arena256B reserved stays, observed write high-water6→4B; word2/byte1/bits1 source fields unchanged, compiler scratch2 removed. No case regressions. Prior355 corpus one−25B/−18816cy,354 exact; added recursive/value fixture−315B/−26393cy.30prior profiles/full apps/modules/sidecars/114 sources exact;117 archived source files after additions. Original321 history−6526B/−121991cy unchanged.1541Zig/fullhost241pass/74sections/133VICEcases32steps,536576 whole-native pairs/2146304 actual calls and12877824 parameter bytes perphase plus real sum/fixture witnesses and12 native/source adverse cases green. No HW-bus-journal/raw cross-ABI flag equality/QA-distribution or application speedup claim.

Prioritize actual complete-app consumer next. Tic-tac-toe's two asm blocks are only own-byte loads and fixed border/color stores; inspect bounded effect/layout summaries and exact native CFG/trap blockers for a SELECTED transform using4608 renderer baseline. Do not bless arbitrary asm/BRK, treat conditional Board spans as all-context proof or keep adding analysis without target output changes. Public/module/frame observers retain code; first-class ABI/arena examples stay, no source narrowing or flags. Goal active/main thread only/no commits; frozen R227 record and installation.json control promotion.


## R228: application leaf coverage (2026-12-10)

Reuse existing all-predecessor RAM availability/NZ-death and exact word packets with a concrete closed leaf admission. Literal bounds alone missed possible observations through application-owned Game/Board objects: close EVERY native immediate/indexed origin over its full containing frame, source index scaling and dummy-read page, and bind intervals to actual64tass addresses. Unknown origins/control/ASM/IRQ/HW/public/module/configuration decline. Bounded source ASM owns only byte loads and fixed border/color stores; its native preservation prologue stays. Keep fixed leaf extent with padding after RTS so source frames, entries, caller return bytes and policy artifacts remain exact. Do not generalize this to calls or whole-app movement without another proof.

Actual unchanged idiomatic Tic board renderer−5.315%cy over4608cases, startup/first-render−4.022%; original by-value Board startup−4.015%. Sizes7677/7518B and named working storage unchanged;48/84instruction bytes become equal padding. Two existing corpus images change at fixed size,354images/all350hostmetrics exact.30profiles7070freshcases and both static/stack benchmark pairs2048pairedcases exact;117sources/103modules/818sidecars retained.1547Zig/fullhost/74sections,7511046 source/native pairs,6source fallback controls+native fault rejection and four full interactive normal-IRQ VICE runs92steps green. Original321 history remains−6526B/−121991cy; no competitor/full-interactive speedup claim. See APPLICATION_LEAF_REGIONS_DESIGN_R228.md/frozen record/installation.

Provisional word-packet trial270cy/board grew to a5.3% gain by using the existing RAM pass. Owned-origin/IRQ guards were strengthened before promotion; QA fixture syntax/closing-line, runtime span and second-app census issues were corrected with logs retained. Preserve both full Board ABIs in future proofs. Next prioritize drawCell's repeated full-word offset loop, safe private explicit-static/stack recurrence coverage, and measured stack staging; no analysis-only round or unrelated features. Goal active/main thread only; no commits requested.

## R229: recurrence coverage in declared static roots (2026-12-10)

Original repeated-index AST chains2..16 now reach the existing exact affine native matcher/closed recipe. Explicit static policies remain retained roots with complete full-width cells/real calls; every policy/default must be static. New admissions exclude source CPU/HW observers because later passes can change caller-clobbered Y. Preserve other return bits/full final CPU and ALL actual hardware events after independently verifying own return bytes; do not call raw Y equal. Shared whole-image/layout/growth/fallback checks stay.

Same static additions920→1037B/15644288→6228096cycles (60.189% fewer) over256cases, working27B/HW4/ZP2 unchanged; loaded+117B. Keep16 count-one regressions+40cycles each. Stack1178B/27344896cycles and both comparison siblings exact; cross-ABI gap includes different loop lowering.356corpus images/350hostmetrics,30profiles7070freshcases,103modules/818sidecars/117sourcearchives and both complete Tic apps/Spreadsheet exact. Original321 cumulative−6526B/−121991cycles unchanged; R228 app gains remain prior history.

1550Zig/fullhost/74sections,74240 actual full-source native program pairs/445440real helper calls and2672640full physical parameter bytes perphase; five exact fallback controls and native arithmetic-fault rejection; four normal-IRQ VICE runs43cases/eightsteps green. Final normal source-bound compiler c91da60a…; provisional138ad2… and strict raw-Y trial retained. See DECLARED_STATIC_AFFINE_DESIGN_R229.md/frozen record/installation. Next: original remaining sum256 temporary/eight self-doublings, declared-stack loop/frame costs, then measured complete-app offset/address consumer. No new flags/syntax/source rewrites, no subagents or commits; broad goal active.

## R230: exact self-doubling source chains (2026-12-10)

Broaden the existing affine source/native matcher rather than inventing a multiplication AST: full loop-local word initialized from index,1..15 exact self-add assignments, accumulation/literal, unit step and immediate function return. Resolve the complete temporary and disjoint full source cells. Preserve observer/static-root/public/module/placement/image/growth proofs; original word temporary lifetime ends inside the loop.

Original static additions1037→1049B/6228096→685056cycles (89.0006% fewer), no256-case regressions. Loaded+12B/working27→29B: the unused full temporary declaration stays, whereas old downstream forwarding reclaimed it. Keep this memory regression visible. HW4/ZP2 and stack1178B/27344896cycles unchanged; both comparison siblings exact. Separate original additions baseline920B/15644288cycles now95.62% fewer with+129B/+2workingB, not a pure ABI overhead score.356corpus images/350hostmetrics,30profiles7070freshcases,103modules/818sidecars/117sourcearchives and complete apps exact. Original321 history−6526B/−121991cycles stays.

1552Zig/fullhost/74sections,296960 full native pairs (original8 and QA1/3/15doublings),1781760actual calls and10690560physical parameter bytes perphase. Changed third-helper returnY caller-clobbered; first two fullreturnCPU/allentries/fullprogramCPU/allorderedhardware events and raw remaining bits match after actual return-byte validation. Seven source fallbacks+new ADC255→254 fault rejection,43normal-IRQ VICE cases/eightsteps pass. Initial inventory name_owned/elision-comment QA failures retained; no production workaround. Normal32870d84…/frozen record/installation bind promotion; see SELF_DOUBLING_AFFINE_DESIGN_R230.md. Next: actual stack word RHS pushes/staging throughC900, shared typed direct operands; then stack recurrence/full app offset loops. Main thread only/no commits, goal active.

## R231: shared direct stack word operands (2026-12-10)

Reuse numericSlot RHS selection and the existing direct-word result emitter for compound-LHS word add/sub and word +=. Preserve original evaluation order, relative FP and all frame/arena reserve/capacity/trap/full-type/call contracts. New routes use the existing complete stack/image/HW observer guard; module/public/placement/frame/ZP/CPU/code observers retain exact old output. Keep scratch reserve because children/relative accesses need it and context proofs depend on full frame sizes.

Original stack additions1178→998B/27344896→17687296cycles (35.3177% fewer), no256-case regressions. Loaded−180B/working2B stays; arena256B/frame9,9,11 stays, observed write high-water11→7B/HW6→4B/ZP6 stays. Existing arena forwarding now keeps full word term in AX, not stale RAM;16699392independent source word publications checked. Static1049B/685056cycles and both comparison siblings exact. One356input fixture−16B/−30cycles,355PRGs/349otherhostmetrics exact.30profiles7070freshcases/103modules/818sidecars/117sourcearchives/fullapps exact. Original321 history−6526B/−121991cycles unchanged.

1555Zig/fullhost/74sections,369152full native pairs/1920000actual calls and17418240full parameter bytes perphase; ALL actual entries/returns/fullprogram rawCPU exact, full source FP/frame/capacity and logical word values checked. No raw private HW/frame equality claim: traffic intentionally differs; all actual JSR/RTS/PHA/PLA payloads/caller stack validated. Additional relative recursion uses changingFP/full15Bframe/source5Bparams and checks each parent link; static root link already elided by prior compiler, do not assume all roots have a two-byte link. Six exact fallback source controls/four native rejection controls,52normal-IRQ VICE cases/10steps pass.

Final6578212a… refreshed after legacy word-push assertion changed; test now also preserves compound RHS/byte staging and full scratch sizes. Provisional5d806591…/logs remain. QA compact out.*= rejected by existing lowering; formatter-style out.* = accepted by both. Keep parser gap separate; no syntax relaxed. Normal versus VICE label-format QA binding corrected. See STACK_WORD_OPERANDS_DESIGN_R231.md/frozen record/installation. Next: closed recurrences in declared stack loops, then measured full-application offset/address consumer. Main thread only/no commits; goal active.

## R232: shared closed affine stack sums (2026-12-10)

Reuse original sourceShape/closed arithmetic with a native stack packet certificate and stack-specific exit. Source all-context FP AND actual native FP/SP must agree; full frames/params/capacity/traps/calls/roots stay. Only exact canonical word latch permits Y=count/C1/V0 restoration; zero-trip V/Y remains. Intermediate values unavailable, no old term snapshots invented. Global zero-byte aliases keep shared symbolic +1 operands parseable; equates inside code made byte costs unknown, so fix placement rather than parser proof. Numeric VICE label mode is needed to independently bind equate values. Unknown/joined/recursive FP/public/module/placement/ASM/IRQ/HW/code/frame/ZP observers retain prior code. Aggregate growth repeats image/limit/separation/pointer checks.

Same stack additions998→1063B/17687296→714912cycles (95.9580% fewer),+65loadedB; working2B/arena256B/frames9,9,11/highwater7/HW4/ZP6 stay. No grid/per-helper sampled count0..255 regressions; saved full body curves show0/1/2/3 improvements too. Static1049B/685056cycles and both comparison siblings exact; shared math but distinct exits/caller lowering, no pure-call-overhead claim. All356corpus images/350hostmetrics,30profiles7070freshcases,103modules/818sidecars/117sources/fullapps exact. Original321−6526B/−121991cycles unchanged. Keep every old baseline/regression separately.

1559Zig/fullhost/74sections,74240fresh source/native pairs/445440real calls and2672640full parameter bytes perphase; full program/ALL raw entry-return CPU exact.16699392saved term AX publications checked; current closed loops have none, not fake RAM. Every actual call/stack payload/caller stack/source outputs/FP/capacity bounds checked. Eight exact source fallbacks/four native rejects,52normal-IRQ VICE cases/10steps pass. Relative QA source/image exact R231; historical294912pair witness not recounted fresh. Normal94a79105…/frozen record/installation, see STACK_AFFINE_DESIGN_R232.md. Next choose concrete full-app pixelOffset/word/address consumer using existing range/access/leaf-origin facts and renderer witnesses, then relative recurrence proof. No new features/flags/subagents/commits; broad goal active.

## R233: application selector word additions (2026-12-10)

Selected the concrete remaining renderer offset consumer after R232, following user's recurrence/loop, software-stack and safe full-app coverage priority ranked by benefit/effort. Actual pixelOffset is two threshold +40 word updates plus membership +1/+2, not multiply-by40. New generic late source/native-packet matched lookup reuses R228 original full-app owned-origin/dummy-page certificate without relaxing any shared guard. Full source byte/word formals, all raw AXYP/SP, fullHWpage/ordered source+HW writes and real return slots/following frame/data/code addresses stay.51 live instructions bytes become9 readonly/42 padding; original30 padding stays. Interior anchor names coalesce, no source label IDs consumed; honest code/rodata metadata changes.

Original idiomatic renderer4608cases187030001→182799857cycles (2.261746% fewer), each−918/no renderer regression/HW7 stays. Complete main to first GETIN47148→46230 idiomatic and47235→46245 originalbyvalue, excludes externalJSR6cycles. Keep selector1 isolated leaf+4/+3cycle regressions and full256selector curves. PRGs7677/7518, loaded7675/7516, named mutable248/260, sourceZP/arenas/HWwrites unchanged. Spreadsheet35058B exact. Both original static/stack benchmark pairs/2048freshpairedcases and30profiles7070freshcases exact R232 controls;103modulePRGs/818sidecars/117sourcearchives stay. Two356-input corpus full Tic images change at same size,354PRGs/all350hosttimings exact; original321−6526B/−121991cycles unchanged. No wholeinteractive/competitor parity or new RAM saving claim.

1562Zig/fullhost241pass/571compile-fail/9runtime-fail/109smoke/74sections;2752576native pairs across both original app images (additional isolated fullword leaf plus64actualcomplete startup runs), independent4608renderer cases,7fullapp exactfallbacks/3native faults/8native unitrejects and2current normalIRQ fullinteractiveVICE apps46steps pass. Native leaf injection explicitly isolated; original main/renderer/VICE supply actual source callers. Full readonly bus journals differ. Final normal compiler c5998553… source-bound after test-only newline comparison/ASMclosing fixture fixes; provisional e348903d… evidence not accepted, stale hash gate rejected early benchmark run. Final compiler-bound controls refreshed; all diagnostic logs retained.

See SELECTOR_WORD_ADD_DESIGN_R233.md/frozen record/installation. Next measure remaining row/address work; full lookup/induction requires explicit intermediate flags/write/observer/caller proof. Broader recurrences/loops and relative-stack/context work compete by measured reusable benefit versus proof cost. No new language/flags/source narrowing/subagents/commits; overall goal active.

## R234: existing wide-address recipes in original complete renderer (2026-12-10)

Reused R47/R48 pointer direct-base/captured-AX matcher and emitter in a late original-source/native-origin consumer before R233 table introduction. Existing whole-image ASM guard stays. Complete ordinary source base/index/V words/Ppair, original whole-frame source-index/dummy margin, explicit source/native controls, private/defaultstatic/public/module/ABI/stack/observer guards stay. All realJSRs must precede all edits; exact physical call/return bytes and following code/data/frames/maps remain via52tailfill. Internal symbolic branch targets keep widths/names but encoded operands relocate. Only two exact privatePbase-preloads/setup disappear; all source/HW/remainingP/Vwrites, rawcutAXYP/SP/fullwords/pendingPHA/fullHWpage match.

Original idiomatic4608renderercases182799857→169362929cycles (7.350623% fewer/everycase−2916/no regression/HW7), complete mainfirstGETIN46230→43314cy (6.307592%). Same7677PRG/7675loaded/248mutable/ZP/arena.324transientwrites fewer/board, no freedbytes. By-value7518/260mutable and Spreadsheet35058B exact, existingcopy/index enclosure still blocks by-value; do not guessarray9bound. HistoricalpreR228renderer197529301→169362929=14.259339%fewer. Keep R233 selector1 regressions/originalsizes separate. Both original matched ABI pairs2048freshcases and30profiles7070freshcases exact R233 controls;103modulePRGs/818sidecars/117sources stay. One356inputfullapp same-sizechange,355PRGs/all350hosttimings exact; original321−6526B/−121991cy stays.

1564Zig/fullhost/74sections,2424832additional isolatednativepacketpairs+4608actualoriginaldrawBoard/32complete main=2429472pairs,6353024matchedmappedcutendpoints, independent4608rendereroracle,5fullappexactfallbacks/3nativefaults/7unitnativecontrols andone changedapp fullinteractive normalIRQVICE23steps pass. Isolation scopes explicitly named; no accumulatedQAcycle/application percentage or fullbusjournal claim. Initial register-onlyfallback/prefix-byte unit/QA expectations corrected, no guard weakened; QAcleanup missing-list diagnostic fixed/regenerated. Normal4478f60f…/frozenrecord/installation. See REGIONAL_POINTER_FORWARDING_R234.md. Next prioritize measured softwareframe enter/leave/guard traffic with existing all-context source/nativeFP+SP, then per-origin application index/copy proof and broader recurrences/relative stack ranked by payoff/proofcost. Main only/no newfeatures/flags/commits/remotes; goal active.

## R235: invariant software-frame reservation around closed loops

Final normal compiler dcce3238… versus saved4478f60f… moves repeated known SPstores outside loops; existing source-aware cleanup retains raw CPU/full real parameters/frames/capacity/traps. Actual source/native all-context FP/SP, closed controls, independent ordinary addresses, no SPreader/physical observer, dead scratch/NZ and final branch/image/pointer proofs required. Both static/stackcaller labels work; strict declarative width-note schema enables stackedcaller without weakening unknown-note barriers. No source feature/flag/ABI narrowing.

Thirty profiles7070cases percompiler:14improve3.731–8.138%,16exact; masked291→293B, othersame.255short-regressions explicit(239zero+10cy,16maskedone+2cy). Loadedmutable/fullframes/256Barena/high-water/ZP/HW unchanged. Four original matched ABI benchmarks2048cases exact; three fullapps7677/7518/35058B exact. Six of356corpusfixtures net+2B/−12848cy; original321−6526B/−123881cy.117sources/103modulePRGs/818sidecars exact.

1569unit/report/fullhost241pass571compilefail9runtimefail109smoke/74sections;97860actualnormalnativepairs/6859200sourceboundaries/23806760fullstackparameterbytes/3429600realJSRs perphase,7sourcefallbacks/3nativefaults/eightpacketcontrols; final6image54case12stepnormalIRQVICE green. Saved diagnostics include exportedstackunsupported/race/const/unitassumptions; no temporarysrc. Frozen record/15installed emissions bind finalcompiler. NEXT_FEATURE_PLAN ranks remaining repeated frame traffic, broader recurrences/address loops and by-value appcopy/index admission by measured benefit/effort; mainonly/no commits, goal active.

## R236: existing pointer recipe reaches original by-value application

Final normal30e8e539… versus savedR235dcce3238… adds following-native-indexed data proof only to regional pointer consumer. Original complete source/immediate enclosure stays. Full X/Y byte domain, real source-order frame anchor after complete edited code, nonnegative offsets/legalNMOSmode/nonwrap/ordinaryRAM prove actual data disjoint; ignored wrong-page reads may differ only in ordinaryRAM under existing observer guards. No assumedBoard9bounds/new emitter/source flag/ABI narrowing.

Unchanged original by-value Tic7518PRG/7516loaded/260mutable:4608renderer cases181835329→168398401cycles (7.389613%,−2916each/no regressions/HW7), actualmainfirstGETIN46245→43329 (6.305547%).52code→52tailpadding;324transientPpreloads fewer/board, noPRG/RAMsaving. Historicaloriginal startup49211→43329 now11.952612%fewer. Idiomatic7677/Spreadsheet35058 exact.356corpusone same-sizeappchange/all350timings exact; original321−6526B/−123881cycles.30profiles7070freshcases percompiler/fourmatchedABIexamples2048freshcases/103modules/818sidecars/117sourcearchives exact, retaining allR235tradeoffs.

1571unit/fullhost/74sections,37408nativepairs (4640actualrenderer/main+32768actualindexedmode),1763616observedsourceboundaries/5439360completephysicalparams perphase;31instrumented13observed;6400explicitignoredordinarydummyvalue differences with allrealdata/CPU/readaddresses/writes equal.6full-sourcefallbacks/3faults,onefullinteractiveoriginalappnormalIRQVICE23steps green; frozenrecord/15installed outputs. Initial filter/planner diagnostics retained, no temp source. NEXT_FEATURE_PLAN selects broader recurrence/row/address loops versus nested frame overhead by measured benefit/effort; goalactive/mainonly/no commits.


R237 verification checkpoint: final4220881e…; R23630e8e539… saved. Shared branch inversion/fallthrough-jump removal applies13/14complete-app functions/62/73JMPs;186/219live bytes become padding. Original renderer168398401→164434502; idiomatic169362929→165383022; startup43329→42530/43314→42513.1492518nativepairs,1575units/fullhost/74sections/46normalIRQVICE; all31source functions observed per app. Static/stack four-pair/30profile/module/archive controls unchanged; frozen record/install evidence authoritative. Goal active/main-thread only/no git mutations. Next bounded selection prioritizes broader recurrences/loops, software-stack overhead and reusable application effect proofs. Diagnostics and final development-to-settled byte-binding provenance retained in design.


R238 verified checkpoint: c39482c2… final normal CLI,210source files; R2374220881e… saved. Shared regional proof feeds actual private native call may-writes into existing RAM register availability.4/5functions,18/24live bytes→padding; actual source calls/labels/types/stores/frame entries stay. Original renderer164434502→161282630 and idiomatic165383022→162231150 (4608cases each), startup42530→41846/42513→41829, no sampled regression.1580units/fullhost/74sections/1492518nativepairs/46normalIRQVICE.30profiles/four original matched ABI sources exact;117archives103modules818sidecars exact; original321 history−6526B/−123881cycles. Frozen record/installation authoritative. Goal active/main thread only/no git mutation; next bounded selection prioritizes larger loop/address recurrences or residual software-frame FP/link traffic.


R239 verified checkpoint: final8c6a67ef…/development231cab7d…;212source files. Four nested stack profiles−4B/1.98–2.51%cycles; original affine/compare stack pairs−40/24B and1.79/2.78%, static exact.25corpus fixtures−222B/−2073hostcy; original321 history−6654B/−124290hostcy,35additive separate. Fullapps/103modules/818sidecars/117archives exactR238.1584units/fullhost/74sections/75408nativepairs/45normalIRQVICEcases. Final390target byte/label/map re-emissions bind test-only source changes; preserve dev hashes. Frozen record/install authoritative; goal active/main thread only/no git mutation. Next bounded choice: reusable pure recurrence prefix across real stack helper, retaining last actual complete call/latch and original full formal/frame/capacity/raw CPU state.


## R240 retained real-stack-call prefix

Shared linear wrapping-word arithmetic can summarize the first n−1 pure iterations while leaving the original full last call and latch. Current final guarded candidate907cb874… gives89.62–89.95% fewer sampled leaf-stack protocol cycles with130B growth; working/arena/high-water/HW/ZP unchanged. Four source profiles change, not the complete apps or original matched example pairs. Preserve192 sampled9-cycle short-count regressions, decimal30-cycle gate costs and all older regressions. Native200208 whole-source pairs map ONLY the retained private call to its last logical original call; full raw CPU/FP/SP/formals, own return bytes and final data/HW/arena compare. Never claim identical dynamic call counts/intermediate journals or a per-call ABI gain. Pure native read/formal/all-path definition proofs, decimal fallback and final entry/RTS FP/SP reproof remain mandatory. Final guard changes production admission compared with prototype;34 target byte bindings retain honest provenance. The old all-n verifier's expected rejection is preserved and shared verifier unchanged. See STACK_RECURRENCE_PREFIX_R240.md and frozen record for completed gates and installation. Next select a measured safe application loop/induction consumer versus broader nested-prefix frame reconstruction by benefit/proof effort; goal active/main thread only.


## R241 shared regional value/control consumer

Existing boolean retest folding alone can regress actual layouts: idiomatic4608draws+35008cycles/3560cases max+72, preserved and not promoted. Sharing source-aware dead pure values and bounded local JMP-chain bypass resolves it. Final measured original/idiomatic renderers161282630→159762506 and162231150→160380830 (0.94/1.14% fewer), no sampled regressions. PRG/working/HW/ZP unchanged;34/80B net new padding is not loaded-size saving. Original full source/types/frame/call interfaces stay.1,492,518 fresh actual native pairs/all31functions, full raw boundaries/formals/source writes/own returns and independent Boards pass. Fresh34unchanged original profile/static-stack controls reuse R240 timings by exact image/asm/label/map identity. See REGIONAL_VALUE_CONTROL_R241.md/frozen record for final gates/installation. Keep source/unknown notes live, reject cycles/range on jump threading, and never let deleted producers supply kill witnesses. Next prefer measured loop/address induction versus broader shared control facts by benefit/proof effort; main thread only/goal active.


## R242 full-word loop-formal invariants

Actual original/idiomatic renderers159762506→153707594 and160380830→154325918 over4608boards:1314cycles/board,3.79/3.78% fewer, no sampled regression. Startup41846/41826→40532/40512. Full private u16 formal copied once before positive range, actual13-instruction word/byte packet and all source/typed interfaces/real calls retained. Selected private stores162→18 per Board; native split journals retain every119752value-changing transition, full actual call formals/raw CPU and all other source/HW writes.217source-bound final candidate2af10bf…;1597units/fullhost/74sections/1492518fresh native pairs/46interactiveVICEsteps and controls in frozen record. PRG/working/HW/ZP unchanged;1livebyte becomes padding, whose reported code allocation stays fixed. All34static/stack profile/pair controls fresh byte-exact, accepted timings reused honestly. Write invariance must distinguish ordinary readonly/dummy reads from value-changing indexed writes; same-segment following unsigned indexed writes cannot write backwards, but symbolic origins/unknown/earlier writes remain guarded. A separate linear-prefix proof excludes any early read of the hoisted formal. Next byte-formal hoisting crosses a real prefix helper, so must prove read+write disjointness with guarded table bounds; the write-only invariant query is insufficient. See LOOP_FORMAL_INVARIANTS_R242.md. Goal active/main thread only.


## R243 loop byte-formal publication

Candidate dad99cbf6e1e1576bf693b95ed8cebc91632a0690db0363a774a08b56efe2914 extends actual loop-invariant formal motion to two bytes across a real prefix helper, preserving all source types/frames/realcalls. Original/idiomatic4608renderer cycles153707594→146906186 and154325918→147524510,1476/board/no regression; startup39056/39036. Full proof/build/install gates in optimization/round243-loop-formal-bytes.json and build/opt-after/round243. PRGs7518/7677,working260/248,reserves/HW unchanged;fills420/469,3livebytes become padding. All original/prior/additive/ABI/source archives retained. Read+write prefix proof includes guarded-table NMOS dummy-read disjointness; actual earlier-target reorder falls back. Next plan covers safe configured-static application admission and residual scratch/stack/loop traffic. No git mutations/subagents. Goal stays active.


## R244 source-bound parity membership

Candidate42992d05b8562527c699749e2708d9975d167ce32a11dc085428f8fb5a5ff050: original/idiomatic4608renderer146906186→146308554 and147524510→146932214 (0.407/0.401%). Labeled54valid-game samples1735902→1699614 and1745136→1709172 (2.090/2.061%,36improve/18exact); no regression. Startup39056/39036 unchanged. Every source/type/call/rawCPU/formal/write/finalRAM/HW remains exact; zero projections, physicalJSRpc/RTS and zero-fastpath fixed.45old decision bytes→interior unreachable NOP padding, noPRG/RAM/HW saving.1604units/fullhost/74sections/1492518native/46VICEsteps; source/module/static-stack controls and frozen/install gates in optimization/round244-parity-membership.json. Next capture-high-zero hoist by existing counter/entry/alias proofs, then pure-helper store coalescing versus regional leaf-inliner/stack work by measured value/proof effort. Main thread only/no git mutations; goal active.


## R245 full-word capture high-zero / checked host profiles

Final ReleaseSafe a01548584cbd5461c8bf2396c66d076233f4aa831d61035d2c7f46918119a8ad; same-sourceDebug2f99bbb86b35332c1bb56cc7c1aae8c1969be57ca6b8c27b715aa133cd927a9c. Both actual renderers save450cy/Board:146308554→144234954 /146932214→144858614, no regression; startup38606/38586. Fullusizeword/calls/frames lowwrites stay, one high journal/all other fulltypedCPU/formals/writes/finalRAM/ownreturns retained.18432nonzero-frame robustness pairs/3faults separate from normaltimings. PRG7518/7677,working260/248,HWBudgets unchanged;fill422/471. Parser assertion errorcleanup fixesDebug-reproduced leakedExpr, syntaxstillrejected.1610Safeunits/Debugtargeted/fullhost350metricsequal/74sections/1492518native/46VICE plus42same-sourcemodeoutputs/fivediagnostics in optimization/round245-loop-capture-high.json. Hostcompiles~8x app/11–13x pairs faster; checkedPeddle hostrunner147.25→22.58s; unitRSS5G vsprior1G tradeoff kept. No projectdefaults/sourceflags/git/subagents changed. Next private X/high-store coalescing with true read/observation/lifetime proof, then broaderstack/recurrence/regionalinliner. Goal active.


## R246 private local high-store coalescing

The source/native forward-CFG proof sinks three exact private u16-high STXs to one merge, preserving full words, real calls and all other instructions/labels. Actual original/idiomatic complete renderers save324cycles/Board (1.0351/1.0307%), startup38606→38282 /38586→38262, no current1492518case regressions. PRGs7518/7677 and working260/248B/HW/ZP/arena unchanged;6B becomes equal tail padding. Non-idempotent private transitions legitimately disappear: require a production no-read/escape/callback proof AND separately bound ordered actual-native read journal, not equal high value-change writes. All1417358reads match; a real premature read in both stress images is rejected even with exact rawCPU/fullformals/calls/otherwrites/HW/finalRAM. Selected cell is a private LOCAL, no actual formal projection. All31sourcefunctions/completefulltypedparameters remain checked.1613units/sixDebugtests/fullhost/74sections/46normalIRQVICE;34static/stack benchmark emissions byteexact with prior timings reused honestly,117sources103modules818sidecars exact. Original321history−6654B/−124290hostcycles and35additive retained. See [design/evidence](PRIVATE_HIGH_STORES_R246.md). Next select larger loop/recurrence, stack and reusable app coverage by measured gain/proof effort; main thread only/goal active.


## R247 retained nested stack recurrence

The original acyclic full-word nested helper algebra now shares the retained-prefix doubling recipe. New native closure must-definitions require every read fresh and EVERY possibly written arena byte freshly defined at EVERY return; otherwise skipped iterations could leak stale final locals. Exact full source frames, full last actual top/descendant call tree and final software protocol remain. Three original nested stack profiles345→499B/2650193→151484cycles (94.284% fewer), with48nine-cycle short regressions each and decimal gate costs retained. No RAM/reserve/highwater/HW/ZP reduction.183948fullsource native pairs compare the retained LAST complete tree rawCPU/fullformals/FP/SP/ownreturns/finalarena; no identical dynamic calls/intermediate-journal claim.27otherprofiles/fourfirstclass static-stack pairs/all356corpus/fullapps/modules/source archives exact; fresh7070profile cases percompiler/2048paired total. Measured549441bf… and final3f71768c… differ only an old test isolation fix; all34finalnormaloutputs bind exact. See [design/evidence](NESTED_STACK_PREFIX_R247.md). Next measured target: configured-static retained-call closures versus broader application recurrence; main thread only/goal active.


## R248 configured-static retained prefixes

Shared fresh-call-tree CFG analysis now serves actual stack domains and actual static source/scratch identities independently. Static leaf additionally proves incoming Y dead before any read/call; otherwise body/tree must preserve Y. Forward must-call/fresh-byte/final-write/spill-depth meets prevent skipped calls, inherited data and partial final locals. Complete last real call tree/full u16 formals/interfaces remain. Original configured-static leaf1604077→130663cycles/+128B; nested2973917→151029/+152B (91.85/94.92%fewer);96nine-cycle short regressions and decimal30cycle costs retained. No working/arena/HW/ZP savings.302856nativepairs compare5273352retained boundaries raw CPU/fullparameters/ownreturns/finaldata; static software FP/SP absent, metadata0 denotes absence only.1618units/fullhost/74sections/72normalIRQVICE;28otherprofiles including R247stack images/cycles exact, four matched first-class ABI sources exact;356corpus/117archives/103modules/818sidecars exact. Old all-n checker rejection retained, dedicated prefix routing required; static observer controls must target actual owned storage, not nonexistent software-stack controls. See [design/evidence](STATIC_RETAINED_PREFIX_R248.md). Main thread only/goal active; next actual application pure-helper loop costs versus padding reclamation by measured gain/proof effort.


## R249 regional compiler argument scratch DSE

Actual complete original/idiomatic renderers improve3.1378/3.0763% versusR248, removing two unused scratch STAs and one source-bound ordinary argument LDA per pixel; source/frame/calls/typedformals/screens stay. All-path retained overwrite-before-read/exit, transitive no-read/no-write callee effects, full X/Y+dummy-read bounds, protected alias frames and sequential witness reproof are mandatory. Owned RAM alone is insufficient for deleting a load: original identifier argument/native first-call packet plus source-consumer A/NZ death prove this one; other expressions keep reads. Selected compiler scratch read journal407554events exact, all actual formals unprojected, all other writes/rawCPU/finalRAM exact; real returnPCs shift−9 and own payloads checked.972cy/Board original; idiomatic891..963duebranch layout (R250 corrects the copied summary maximum; original R249 native curves already record963), no current regression. PRG/working/HW/ZP unchanged,9B live code→padding is NOT size saving.1622units/fullhost/74sections/1492518nativepairs/46normalIRQVICE;34static-stack outputs byteexact with accepted timings reused honestly,117sources103modules818sidecars exact. See [design/evidence](REGIONAL_DEAD_SCRATCH_R249.md). Next app invariant scratch/helper costs versus safe loaded-size compaction, by measured gain/proof effort; main thread only/goal active.


## R250 bounded private return tails

A reusable late private-region consumer duplicates only literal LDA/LDX/LDY and SEC/CLC suffixes ending RTS within the original JMP3bytes, with unreachable NOP padding. Complete original source/native/control/origin/lookup/HW/public/module guards stay; memory/calls/modes/cycles/oversized tails/source notes/function-entry aliases decline. All labels, actual call PCs, frames and every other loaded byte exact by independent whole-PRG reconstruction. Original/idiomatic renderer0.21105/0.209999%fewer cycles, legal subset0.38347/0.38071%,24..267cy/board; no measured regression. Modest cleanup, noPRG/RAMsaving; do not extend this whitelist ahead of higher-impact helper/loop work. Empty selected RAM set/full typed formals/rawCPU/all writes/finalRAM/actual rawHW exact in1492518pairs. Final41751af4… source guard leaves all executed images byteexact to provisionalca9c59a9…; native run reused once, final host/unit/source gates rebound.1627units/eight Debug/fullhost/74sections and one settled46-step interactive normalIRQ/KERNAL VICEbatch pass;34fresh exact static-stack emissions bind prior7070/2048timings explicitly. Original/prior/additive/module/source histories unchanged. Native carry fault rejects at real RTS despite equal finalCPU/writes/data; initial unreachable fault correctly had no effect and is retained. See [design/results](REGIONAL_RETURN_TAILS_R250.md). Next reusable application pure-helper inlining/loop-address transformations by measured gain versus proof effort; main thread only, goal active.


## R251 private native inlining in complete application loops

Shared original one-call census plus full original regional source/native/origin/observer proof admits read-only forward non-SP leaf CFGs into existing caller tail padding. One glyphJSR becomes61B reachable clone consuming58B of79B slack; original callable helper/full frame remain, every following source frame/function/remaining actual callPC fixed. Other memory/stack/mode/call/root/source-note/unknown/indexed/forced-width/escape cases decline. Independent actual-byte CFG and caller control relocation reconstruct ENTIRE final PRG. Complete original/idiomatic renderer3.3071/2.8484%fewer cycles with no current regression; noPRG/RAM/arena/ZP/HWpeak saving.1492518fresh final normal-CLI pairs compare raw AXYP/full typed formals/actual reads/all other writes/finalRAM;874638actual inline entry/join cuts use explicit actual pre-callCPU/SP equality and originalcallSP=callerSP-2 versus inlineSP=callerSP, never invented physical entries. Exactly1749276old validated return writes elided; all remaining raw HW events stay, comparison-only shadow never drivesCPU reads, final rawdifferences require exact removed last-writer provenance. Flags/read/roguePHA faults fail despite equal other/final state.1631units/seven Debug/fullhost/74sections/46normalIRQ-KERNALVICE pass;34fresh static-stack outputs exact with accepted7070/2048timings reused explicitly, all original/prior/additive/module/source histories unchanged. Final422350ee… source237files; provisional42a1ab94…/seven historical call-count test failures and decoder/HW-final assertion corrections archived, no production guard relaxed. See [design/results](REGIONAL_LEAF_INLINE_R251.md). Both current drawCell ASMs already have52B pointer recipe; old by-value gap must not drive planning without fresh evidence. Next compare substantial inlined-loop/liveness/address transforms with real late private-symbol loaded-size reclamation (unreferenced glyph201B), by measured gain and total proof effort. Main thread only, goal active.


## R252 planning/checkpoint, 2026-12-11

User renewed highest-impact-for-effort priority: broaden recurrences/loops, reduce residual software-stack overhead, safely apply more existing optimizer to full applications. NEXT_FEATURE_PLAN and OPTIMIZATION_ROADMAP now explicitly include implementation+verification+maintenance effort, current concrete consumer evidence, paired static/stack size/cycle/memory analysis, and an effort gate against another small padding campaign. Main thread only; unlimited goal stays active.

R252 native byte range/layout infrastructure has11reported targeted Debug tests passing (eight substantive); actual guard proofs cover11table loads/app. No compiler consumer yet, no accepted new target gain. Corrected assembly-only probe reclaims16loaded bytes per app,7518→7502/7677→7661, all original non-table labels fixed. Initial assertion checked reservation anchor alignment rather than guard alignment; failed and corrected evidence retained. InstalledCLI and savedR252before both independently rehash to acceptedR251422350ee… . Hash-matched R251 storage/layout baselines saved; live source untouched during this planning update. Shared negative-displacement admission may affect prior optimizer passes and must be audited before acceptance. See NATIVE_RANGES_R252_CHECKPOINT.md and development-checkpoint.json; no broad/Peddle/VICE/benchmark refresh or promotion claimed.


## R252 native spills verified candidate

Candidateb7da5bcc… source-bound checkedReleaseSafe. Current native range/layout audit found original app exact but idiomatic handleKey additionally51Blive→padding;16Bpacking probe remained only explicitassembly. Parked complete experiment source and restored production storage/layout to hash-exact R251 before selecting shared private native spill forwarding. Native range library/five tests remain, no claimed target gain alone.

Three pixelOffset packets/app move exact existing STA to PHA and remove PLA/oldSTA, with complete private source/native/observer/ordinary/disjoint-read/A-NZ-death proof. Validated immutable selector note projection unlocks third pair without ignoring arbitrary source notes; initial2vs3count diagnostic retained. Independent actualbyte decoder/wholePRG reconstruction/fullmaps prove only those packets and6Btailfill change; every source frame/function/remainingJSR PC fixed. Renderer945cy/board (3.2641/3.2325%fewer),hardwarepeak7→6/startup11→10/helper3→2/key16same,zeroPRG/RAM/reservation/softwarestack/ZPsaving.

1492518fresh normal native pairs,3286594actual old PHA/PLA pairs removed. Both sides already inlineglyph: fullrawAXYP/SP/formals/actualprecuts, allotherrawwrites/actualtyped-localreads/finalRAM/ownreturns compare. RemovedactualHWwrites use comparison-only shadow, nevermachineCPUreads; finalrawdifferences exactlastproducer. Wrongdestination/livecarry/roguePHA faults reject.1640units/12Debug/fullhost350exactmetrics/74sections/46normalIRQVICE pass,34fresh exactstatic-stack controls reuseaccepted7070/2048timings.356exactinputs354PRGs/117archives/103modules818sidecarsexact. See NATIVE_SPILLS_R252.md; freeze/sourceaudit/promotion evidence recorded separately. Goalactive/mainonly/nogitmutation.


## R253 software-stack register values

Checkedcandidatec8bed47e… vsacceptedR252b7da5bcc… . Shared private arena availability now uses real loads/stores and A/X/Y, refreshes liveNZwithORA0/transfers, preserves all actual calls/fullformals/FP/SP/capacity/decimal. One final consumer after frame/loop lowering exposes5B/6cycles per nested handoff; three original contexts499→494B/151484→149942cy,1.0179%fewer, no sampled regression. Working13B/reserve256B/writtenhigh17B/HW8B/ZP6 unchanged in profile scope. All30profiles7070cases/compiler plus2048paired freshly measured;27otherprofiles/fourpairs/fullapps exact.

183948normal actual native pairs compareALL6934520boundaries/24427016fullparambytes perphase, equal3467260actualJSRs/ownPC+2/SP returns, rawCPU/FP/SP/allorderedwrites/finalmappedobjects/rawarena-ZP-freeRAM. Bothphaseprefixes alreadyaccepted; no boundaryprojection.458752actualopcodepairs/allbyte64status4SP/page crossings,28Debug/1644fullunits/fullhost350metrics/74sections/36sourcecase normalIRQVICEbatch pass. Wrongregister and livecarry faults reject; carryfault retainsouterCPU/output/data/orderedwrites but failsactualsourceRTSflag.

356corpus3changed,14B/2756hostcy saved; original321history−6662B/−124590hostcy (round−8B/−300cy), additive35round−6B/−2456cy separate.117archives/103modules/818sidecarsexact. Testfilter3wrapper-only diagnostic, two old exact-output expectations, early2Bplacement trial, static-prefix oldalln checker rejection and opcode fixture/buildpath diagnostics retained. No production guard weakened. See STACK_REGISTER_VALUES_R253.md and frozen/source/install evidence. Next substantial loop-predicate/mask or per-origin application proof consumer; goalactive/mainonly/nogitmutation.


## R254 finite predicate masks in complete applications

Pure private finite predicates can be partially evaluated over bounded induction into invariant decision trees of masks. Keep every physical byte value for enum/bool inputs; verify actual old native truth and generated setup over the full invariant domain. Setup's incoming A=0 must be native-proved; old predicate incoming flags stay unknown. A loop mask moves bool from A to C only at an explicitly private inline cut; full physical helper ABI remains untouched, and caller source-aware liveness must kill old A/NZ/C on BOTH successors. X/Y/SP/V/D/I remain exact. Reject forced-byte counter/capture operands even if effect parsing normalizes the symbol.

LSR high/ROR low has FOUR actual NMOS writes, including old-value dummy writes, and12cycles. Exhaustive actual Peddle33554432cases cover all16mask bits/status/SP/page states. New private cells require whole-source/origin/IRQ proof, every-entry initialization and exact final drain, not merely available tail fill. Conservatively price every physical invariant input and branch/page displacement; decline a cheap predicate. Keep original function/parameter/capture stores, normal helper bodies and independent source snapshots before any lowering. Renamed/counted variants demonstrate reusable shape, not renamed benchmark claims.

R254 full1492518native pairs preserve7104448actual source cuts/21219456fullparameterbytes/2683620realcalls/5367240ownreturnbytes perphase. Physical/rawCPU/formal cuts and private inline ENTRY cuts are exact; only oldA!=0 versusnewC at certified private exits changes representation. All other ordered writes and final actual RAM/CPU agree. Own JSR PCs move with the preheader: independently bind actual sites, validate each ownPC+2/SP/RTS using actual memory, normalize only comparison payload roles. Bind unmarked runtime GETIN sites as well; a function-only census correctly failed startup until those two byte-bound sites were included. No comparison shadow feedsCPU reads.

Renderer3.4870/3.4355%fewer cycles, startup/key smaller gains, kernels unchanged; no sampled regressions. Executable caller+2B, oldpadding−4B, newmutablemask+2B, loadedPRGs unchanged. Working260→262/248→250; hardware/software/ZP/reservations unchanged. Record0.10–0.12s median additional host compilation separately. All34static/stack controls/350hostmetrics byteexactR253; retain accepted measurements by image identity. Fullhost/1653units/74sections/46stepinteractiveVICEbatch pass; original/additive/module/archive histories stay intact. See LOOP_PREDICATE_MASKS_R254.md. Next target broader address induction/recurrences or residual stack traffic, with measured impact-to-proof cost.


## R255 finite word recurrences across actual calls

Shared selector source projection now derives bounded word offsets/byte strides, certified against every actual instruction of the current native helper. A final consumer proves counter/trip/capture/mandatory call, invariant full base/private cache/D, source-derived indirect stores and transitive effects; source/public/module/ABI/stack/ZP/physical observers retain fallback. Reject forced-byte operands globally where effect normalization could hide a truncated pointer base. Price whole-loop binary worst case (40 seed+53/step, including page crossings) against old minimum; cheap32trip family declines, renamed8/12trip families pass. No compiler-side exhaustive base simulation.

One real JSR target points to53B callable code+9B readonly strides inside72B old fill. Original body/entry/full u16/u8 formals/storage addresses stay, cache uses existing word,10fill bytes remain. Actual returnAX/Y/NZ/SP/DI exact; C/V only caller-dead until actual kills. Both phases already use R254 masks: never reuse old boolA/newC relation. Private cache intermediate writes differ only in two licensed cells during selected actual invocations; all other ordered writes/finalRAM and ownPC+2/SP/RTS checked. Generic source-call gates still reject generated fallbackJMP; run this consumer last and require proper private-entry/continuation facts before any later consumer. Native range tests directly analyze actual FINAL storage/layout, not weakened production topology admission.

Complete renderer13.0189/13.1452% fewer cycles, startup9.9323/10.1189%, keys9.6601/9.8425%, kernels exact; PRGs7518/7677, working262/250, HW6/10/16/2/softwarearena/newZP unchanged. Cumulative renderer sinceR25118.7921/18.8402%. No sampled normal regression, but267776focused pairs explicitly retain133888decimal regressions:126cycles/ninecalls,14/call in these layouts (possible15 at crossing elsewhere). Host compile medians1.0213→1.0865s /1.2531→1.3320s, separate noisy cost.

1660units/15targeted/fullhost/74sections/1492518full-source native pairs/267776focused pairs/46VICEsteps pass. Perphase7104448actual cuts/21219456fullparameterbytes/2683620JSRs/5367240ownreturnbytes;874638selected calls in97182groups, cachewrites3790098→1749276. Whole-image independent binding/source snapshots and actual opcode/stride/HW fault rejection retained. All34static-stack controls byteexact with prior timings transferred by identity;356corpus/117archives/103modules/818sidecars and original321/additive35history retained. See [design/results](LOOP_WORD_RECURRENCE_R255.md). Next compare substantial residual stack staging/address costs with broader paired-pointer/address loops from actual current output, by benefit versus total proof effort. Goal active/mainthread only/no git mutation.


## R256 delayed store-value loads

A canonical literal or private ordinary LDA immediately saved byPHA may move to its matchingPLA only when every crossed actual instruction kills incomingA/NZ before reading them, has noSP/mode/control/source-event effects, reads ordinary owned memory or canonical pointer scratch, and writes only that disjoint scratch. DelayedLDA exactly restoresA/NZ; otherrawCPU/SP and decimal arithmetic stay. Complete source/native/IRQ/origin/scratch policy certificates and calls-before-edits plus exacttailfill preserve source/fullformals/realcallPCs. Pure actualLDA is now accepted by shared source-derived indirect-write proof at value restoration, with every address op still required; markeralone never licenses alias projection. R255 recurrence remains active.

Renderer4.8233/4.7794% fewer cycles, startup3.5536/3.5552%, keys3.4458/3.4475%, kernels exact; cumulative sinceR25122.7090/22.7191%. PRGs7518/7677,working262/250,HWpeaks6/10/16/2/softwarearena/ZP unchanged.8executablebytes become8fill;1749276actualpush/pop pairs disappear, not globalpeak.1492518normalpairs restoreFULL raw flag and orderedcachewrite comparisons (both sidesalreadyR255);4actualpacketpre/postCPU/SP/valuecuts, oldPHA/PLA andnewLDA validated; onlyselectedoldpushes filteredincomparisonHWshadow. FinalrawHWdifferences requireexactlastwriter; noCPUreadsubstitution.786432focused actualpacketpairs/fullbyte/status/SP/everybase/bothD pass at exactly7cycles saved, no decimalregression.1663units/6targeted/fullhost/74sections/46VICEsteps; original/prior/additive/static-stack/module/source histories preserved. R255decimalfallbackcost remains historical. See [R256 design/results](STORE_VALUE_SCHEDULING_R256.md).

A healthy verifier diagnostic at a shared branch join was an unexecuted packet-end anchor, not a production failure: closeonlytheactualactivepacket. Defaultassemblerlabelsyntax and differing statementIDs also belong in binder diagnostics, not source-specific rules. Next compare substantial residualsoftwarestack/address-loop costs by dynamicbenefit versus totalproof effort; no more tinyspill/tail campaign. Goal active/main thread only/no git mutation.


## R257 scoped loop scratch publication

Shared finite_loop_control now supplies R255/R257 with original source-bound positive counted-loop initialization/guard/latch/entry proof and canonical relative-branch extent checks. Consumers still prove effects, aliases and mandatory work. R257 delays unread V-word staging until a final loop exit: mandatory actual u16 call→STA/STX sourceword, stable full word and X-high relation, canonical pairs, disjoint critical words/pointers, all-path CFG must-publication and conservative whole-loop cost.24B removed/16B exact word+guard-state restore added/8Bfill. All full source/types/formals/realcall PCs/targets/flags/SP/IO/finalRAM preserved; no arithmetic/decimal reassociation. Source-derived indirect proof now accepts absent unused V stores while requiring every address input/op, never trusting a note.

A global protected-origin query correctly fails on render_board indexed accesses near final scratch. Keep it unchanged. Retain global source/immediate-pointer origins, then prove EVERY actual indexed access/read/write and closed callee DURING the delayed interval avoids V; outside work sees its restored full word. Initial whole-function call checks also overconstrained pre-loop readonly table work. Source/IRQ/bank/code observers and forced-byte hints still decline globally. Final loop directly returns, all entry paths execute it; cheap/empty/missing publication, clobbers, alternate entries, unknown effects and expanded conditional branches decline.8/12trip renamed families pass.

Renderer4.9873/4.9396%fewer, startup3.6261/3.6277%, keys3.5122/3.5139%, kernels exact; cumulative sinceacceptedR25126.5638/26.5365%. Initial11%estimate double-counted word stores; actual1116cycles/board=9*(9*16-20). Privatebytewrites3498552→194364/36→2percell(94.444%), not allmemorytraffic/RAMsaving. PRGs7518/7677,working262/250,HW6/10/16/2/softwarearena/ZP/allmappedsections unchanged. Mapping code span includes padding; only live instruction/branch/RTS PCs shift, not mapped end.1667units/7Debug/fullhost/74sections/1492518normalpairs/163840focusedfullfunctionpairs/46VICEsteps. FullrawCPU/flags/typedformals/otherwrites/IO/finalRAM/HW checked; only actual2privatecells differ intermediate writes. Old8/new2writerPC/opcode/order/value and no-read sequential interval/finalword validated. No CPU/source substitution or memory shadow.

Focused directdrawCell has no Board argument: decimal colour addressing can legitimately write unused harness4000page. Remove only that unrelated Board immutability assertion in the separate checker; retain ALL actual writes/final bytes, normal source Board invariants and all other state checks. Explicit inputs are set only before a real JSR. Mode/SP/status/cell/index grid163840pairs saves124cy each, no regression. Physical SEC→CLC sameboolA, wronghigh publication and unlicensed privatewrite faults reject. Original/prior/additive/static-stack/module/source histories remain exact; prior timings transfer by explicit byteidentity, R255decimalcost stayshistorical. See [R257 results](LOOP_SCRATCH_SINKING_R257.md). Next broader multiword/pointer call invariants, substantial residual stack staging or concrete spreadsheet proof unlock; avoid more tinyspill/tail work. Goal active/mainthread only/no git mutation.


## R258 continuation checkpoint

Main thread only; no git mutations. Candidate035c21da… has three-consumer pure source admission, four substantive tests and complete checks; promotion/final audit live in build/opt-after/round258. Full corpus12changedimages/10fasterinputs/171cycles saved-input sum, allsizes/reservations unchanged;34ABIprofiles/3fullapps exactR257.4217008focusednativepairs/25declaredfunctions, rawCPU/flags/writes/realreturns,2actualfaults;1656root+15runner/7Debug/fullhost/74sections/8VICEsteps. Broad prototype host-cost regression retained and scope narrowed; rejected mutable-test-inventory build discarded. NEXT_FEATURE_PLAN selects actual residual loop/address, broader call-formal or substantial software-stack work; no further scope census. Goal active. [R258 results](PURE_APPLICATION_REGIONS_R258.md).


## R259 closed literal pointer-formal reads

Installed source-bound checked ReleaseSafe R259 follows R258 without source/ABI/domain narrowing. Renderer reductions3.047853/3.017200%, startup2.184687/2.185719%, keys2.113561/2.114627%; helper kernels exact. No sampled regression, loaded/working/softwarearena/ZP/HWpeak saving. Root1663+runner15,10Debug(7substantive), fullhost350exactmetrics,74sections,1656358nativepairs,2actualfaults,46VICEsteps. Final host-only precheck/test build emits exact measured images. All34static-stack controls exact;7070/2048prior timings explicit identity transfer. Original321history−6662B/−124761cy; additive35zero round delta, all117archives/103modules/818sidecars exact. See LITERAL_FORMAL_VALUES_R259.md and frozen record for raw proof/provenance/host cost and retained diagnostic failures. Main thread only; goal active; no git mutation. Next cohesive loop payload/address or meaningful stack work; no repeated census.


## R260 pointer store component reuse

Checked ReleaseSafe67c78735… implements real source/native address-pair reuse after the full R255 certificate, before private entry redirection. Both renderers improve3.536626/3.499950%, startup2.512667/2.513880%, keyboard2.429097/2.430348%; kernels exact.14B instructions becomefill; no loaded/RAM/arena/ZP/HWpeak saving.1667root+15runner,7Debug(4substantive),350exacthostmetrics/74sections,1656358actualnativepairs,3opcodefaults,46fullappVICEsteps. Full rawCPU/flags/sourceparams/writes/IO/realJSR/RTS ownreturns; only old proven equal P-low writes have per-site actual-memory audit before comparison exclusion. Initial conservative16-vs-actual14 byte check correctly declined, then fixed with explicit extents. Wrong unit option metadata was corrected and the obsolete known-failing suite stopped/replaced, retained as diagnostic.34static-stack controls fresh/exact;7070/2048prior measurement/resource identity transfer. All original/prior/additive/archive/module histories retained. See POINTER_STORE_REUSE_R260.md/frozen record. Goal active/mainthread/no git mutation; next larger application/stack or cohesive loop payload work, plus loaded-size opportunities.


## R261 in progress: measured word-funnel arithmetic

Actual spreadsheet divide/mean `(a<<1)|(b>>15)` packet has a profitable exact-state carry-chain recipe:32cycles/iteration saved,11.9257/11.0753%fewer targeted function cycles across7343pairs,6589independent result oracles. Full source params/raw flags/ordinary writes/final RAM/packet scratch and allHWbytes match, realcalls/ownreturns validated. Fixed56Bextent keeps all old labels/callPCs/frames/otherbytes; no size/RAM saving or full-app timing claim. Two actual lost-seed/C-only faults reject. ExtraD1 original count0x10 loop executes10rounds, not16; retain the initially wrong harness diagnostic and require correct actual mode count, without widening source D-clear ABI. Existing complete-source/native gates genuinely decline configured spreadsheet intervals (code observation plus unbounded/banked layout). Do not relax them based on a good recipe or sampled output; implement precise region/ownership/control/observer proof and original source/native binding. Temporary CLI diagnostic was restored byte-for-byte. No production compiler pass installed yet; R260 remains accepted. Details in FUNNEL_SHIFT_R261.md; goal active/mainthread.


## R262 native analysis prerequisites

Candidatee6822e82… addschecked numeric absolute-index widths, correct numeric low/high data extraction and conditional owned-scalar pointer views; source grammar/effect parser/old optimizer gates unchanged.1673root+15runner,9Debug(6substantive), fullhost350exactmetrics/74sections,8actual64tasspairs,495named-object/121frame/128sourcecode interval audit pass.356images/ASM/labels/maps,3apps/34ABIcontrols/117archives/103modules/818sidecars exactR260: zero target improvement or allocation delta, explicit identity transfer of prior native/VICE/7070profile/2048paired evidence, no new target run. Temporary CLI/instrumentation restored. Specific original bounds failures are$c000-1,x then<$0400 numeric tables; broad source pointer/ASM observation checks remain. R261funnel prototype is still not integrated. Nextgeneric source/native recipe with rigorous admission and static/stack analyses; no source/configuration stripping or favorable-only benchmarks. Goal active/mainthread/no git mutation.

## R263 word-funnel optimizer and paired division benchmarks

Installed normal source/native funnel selection with24exact packet forms and separate Y/HW obligations; full original types/calls/labels retained. New first-class static/stack-parameter division controls share the unchanged static Spreadsheet engine.5879Peddle pairs/oracles per ABI:6.322834/6.165380%cycle reductions,504/568loaded bytes and29/23working bytes unchanged; softwarearena0/256/highwater0/8,HW8,ZP2/6unchanged. Four real opcode faults reject; normal-IRQ four-image36-case8-stepVICEbatch passes.1679root+15runner/9Debug/fullhost/74sectionsgreen. Prior356round0B/−1441cycles over6timingrows/7images; original321history−6662B/−126202cycles. Old34ABIcontrols/public modules/3fullapps exact; no overallappgain. Next measured private stack-to-static bridge guards/overhead, broader recurrence and original complete-app source/native observation proof. No agents/gitmutation; goalactive. Detailed record:WORD_FUNNEL_R263.md and optimization/round263-word-funnel.json.

## R264 literal stack guards

Normal default selector now preserves live AXYP/SP while replacing exact known-safe literal capacity prefixes, retaining old labels/callPCs/trap bytes and complete output enclosures.6361whole-programPeddlepairs+384isolatedpacketpairs/6actualopcodefaults; stackXOR2.676924%,byte-nested3.085575%,stackdivision0.383278%fewercycles; no loaded/working/arena/HW/ZP change. Staticdivision/oldaffine/mixedcontrols retained. Prior356round0B/−8170cycles(original−180/additive−7990),9changedtimings; original321history−6662B/−126382cycles.1682+15units/11Debug/fullhost/74sections andsiximage54case12stepnormalIRQVICEpass. All3fullapps/117archives/103modulePRGs/818sidecars exact.32of34oldprofilesexact,twofresh482casespercompiler. Next concrete loadedsize application increment201Bnormalglyphbody/357or406Bfill with complete roots/observers/relocation/actualreturnbyte attribution; broader stack bridge/loop/appcoverage remains. Goalactive/mainthread/noagents/gitmutation. Details LITERAL_STACK_GUARDS_R264.md and optimization/round264-literal-stack-guards.json.


## R265: real compaction experiment, no installed optimization

Two original Tic assemblies each remove201B of unused normal glyphFilled code while retaining the live3Bframe.1,230,374actual Peddlepairs and46prototype VICEsteps pass; originalrenderer+6966cycles/4608cases andkeyboard+1518/272 regress fromalignment, idiomaticrenderer−334188 andkeyboard−60700 improve; allrows retained. Working262/250B unchanged. Every altered raw HWbyte attributed to own actual JSRpayload; equal-value wrongread/write opcode faults and separate last-producer metadata fault reject. General encoded-code observers/unchecked indices still lack a universal relocation certificate, so R264 stays installed and new installed gains arezero. Existing byte_ranges is reused; removed duplicate/lookup-isolation diagnostics are separate failed history. Next measure stable-layout symbolic pointer facts and actual loop hot paths by benefit/proofeffort. [Evidence](RELOCATION_SIZE_PROTOTYPE_R265.md), optimization/round265-relocation-size-prototype.json. Goalactive/mainthreadonly/no git mutation.


## R266: measured invariant argument staging in complete applications

Installed normal CLI loop argument hoisting reduces original/idiomatic renderer cycles5.793642/6.134369%,startup4.072974/4.361514%,keyboard3.934136/4.212978%; no sampled regressions. Same6Bbyte packets move before a proved positive loop; full source/formals/publications/calls/finalRAM/layout retained. Shared Prefix/finite/writesSafe/liveness proofs run on original native code before private recurrence entries.1,656,358actual pairs preserve all original helper/direct-cell domains;3actual faults and separate HWprovenance metadata fault reject.1,686root+15runner/7targetedDebug/fullhost/74sections/46interactiveVICEgreen.41installedCLIemissions exactverifiedcandidate. No new loaded/working/arena/ZP/HWpeak savings:7518/7677B,working262/250B. Prior356has2changedapps,0byte/hostcyclegain; original321cumulative−6662B/−126382hostcycles unchanged.34oldABIcontrols+4guard/divisioncontrols/117archives/103modulePRGs/818sidecars exact. Previouscasehistories/regressions retained. Game-pointer idea deferred after actualprofiles showedonly0.053%keyboard/zero renderer potential. R265201Bsizeprototype remainsunaccepted. Hostcompile medians recordedseparately, no hostspeedclaim. Nextprofile substantial softwarestack FP/SP/staging work and broader word/address recurrences by actualtotal/proofeffort. [Measurements](LOOP_ARGUMENT_HOISTING_R266.md), optimization/round266-loop-argument-hoisting.json. Goalactive/mainthread/noagents/no git mutation.


## R267: unread link writes in stack-to-static bridges

Installed source/native-bound removal of two globally unread saved-FP writes while retaining full original frames, anonymous2Breservation, parameters, FP/SP, capacity checks, actual calls and full raw return state. XOR original225cases2,380,102→2,249,170cycles(5.501109%),370→366B;stack-parameterdivision original5,879cases42,783,883→42,642,787(0.329788%),568→564B. Both save4B; a transient six-byte division statement was corrected against actual images. Working20/23B,arena256,allocatedhigh9/8,HW10/8,ZP6each unchanged; timedwritehigh9→4and8→4doesnotfreeallocation.80,346actual source/nativepairs,6real opcodefaults plus independent metadatafault reject;1,690root+15runner/7Debug/fullhost/74sections/four-image36case8stepVICEgreen.41installedCLIoutputs exact. Original356round−24B/−72hostcycles over2privatefixtures; original321round−20/−60,cumulative−6682B/−126442hostcycles; additive35round−4/−12separate.33oldprofiles/pairs+staticdivision/117archives/103modulePRGs/818sidecars exact. Fullapps exactR266; no new appgain, prior46VICEsteps transfer by identity. Test-only backend expectation update retained original pre-optimization bridge coverage; finalCLI rebuilt, all38benchmark/control outputs freshly reproduced and fullhost rerun. Next measured word-return reload budget87,288cycles before proof/refresh costs; broader recurrences/application coverage remain priorities. R265compaction staysunaccepted. [Results](STATIC_BRIDGE_LINKS_R267.md), optimization/round267-static-bridge-links.json. Goalactive/mainthread/noagents/no git mutation.


R268 main-thread increment: complete AX word returns survive private cleanup through deadY; exact liveNZ uses INX/DEX. Checked candidate e53dd4b4a32edf77ede8d4384e53d9d9017676e052fefdbc3a1061976f319121. Against installedR267 XOR225cases2,249,170→2,161,882cy,366→360B; division5,879cases42,642,787→42,548,723cy,564→558B. No allocated-memory reduction; allcorpus/fullapps exact. Fulltests/native/exhaustive/VICE green; see WORD_RETURN_REGISTERS_R268.md and round268 proof record for final installation state. Mainthread only/noagents/no git mutation; goalactive. Next broader recurrences/apps per user focus.


R269 verified host proof foundation: replay complete R255 source/native producer including exact already-optimized pointer-store recipe; bind real source-derived generated JSR/cold-JMP/strides without fake Program function or generic gate relaxation.3new substantive tests/6filteredSafe entries;1,696root/fullhost/356corpus/350timings/103modulePRGs/818sidecars/117archives exactR268. Current compiler604234566426681aca44d01f1e5f66a7d58c314549332fc98e7fb41fe45416d7 has no new target rewrite or target gain. Fresh9,216same-image renderer pairs give original86,316,440/idiomatic86,938,520cycles. DrawCell-only invariant high packet gross2,985,984cycles; call+return4,478,976; Dguard3,732,480 (overlap/no promised gain). Next scoped continuation-aware regional context/transitive effects then word-high argument hoisting with actual X/NZ kills across real entry, preserving full source/status/SP/HW domains. Details WORD_RECURRENCE_CONTINUATION_R269.md, final state/hash audit round269 record. Goalactive/mainthread/noagents/no git mutation.


R270 candidate c78ca0ed929b89e9e9635453b0623439dc210db1477af67987df86639b71d1a9: original/idiomatic complete renderers−2,654,208cy each (3.074974/3.052971%) over4,608cases;1,656,358nativepairs no regression, fullD/status/SP/directkernels kept. Move6B original full-word high LDX/STX to positive preheader under existing source/native recurrence proof, exact real callee kills, first-entry liveness, early-observer/stability and fixed-layout/branch certificates. R269 replay still validates actual generated output; defaults unchanged. All1,700root/7Debug/fullhost/74sections green;350host metrics exact, corpus354exact+2changed same-size apps,39other CLIcontrols/117archives/103modules/818sidecars exact. Full31source functions/full86/72param bytes from actual retained emission, no guessed static aggregate plan.6actualfaults, equal-CPU early-read guard/control, same-byte finalHWmetadatafault verified. Final settledVICE/install/hash state in round270 record. No agents/git mutation/features/flags/narrowing. Next current-profile/padding census for recurrence-entry inlining/D-mode loop unswitching with strict original-domain/HW proof; goalactive.


R271 continuation: real terminal recurrence inline implemented/verified in main thread only. Two full renderer domains80,303,000/80,925,080cycles(−3,359,232each vsR270),4.015231/3.985596%; all1,656,358original native pairs no regressions. Existing normal/private entries and table retained, caller fill55→1B; PRG/allocatedRAM/HW peaks unchanged. Native observer fault drove independent HW/code/alias check. Actual binary JSRRTS versus inline and cold realJSR own-provenance proof,6opcodefaults/equal-valueobserverguardcontrol/separatemetadatafault pass.1,704root/7Debug/fullhost/74sections/46settledVICE pass;41fresh installed CLI emissions exact; final source/artifact/history hashes frozen. Current profiles/next plan refreshed per user's impact-for-effort priorities. Detailed source/artifact/history audit in round271 manifest. No agents/git mutation; goal active; CLT launch works.


R272 private call-input liveness: actual callee-prefix/source-consumer kills remove pure setup across one proved real private call; default CFG/return/public ABI barriers stay. Revalidate all deletions against final retained effects to prevent obsolete or recursive entry-kill summaries. Whole-source/width/FP-SP/memory/call contracts remain. Layout matters: unpadded −7B scalar core regressed +128cycles, so retain necessary unreachable tail padding to anchor later source/runtime loops; final scalar core −880cycles at unchanged size. All1709root/8Debug/165147native/fullhost/74sections/108VICEcases pass; original321 cumulative −6933B/−130532hostcycles, additive35 separate. Loaded-code savings do not release allocated RAM. All3fullapps exactR271, so next effort must target broader loop/recurrence transforms, substantial software-stack costs and safe whole-application admission. [R272 details](CALL_INPUT_DEAD_VALUES_R272.md).


R273 exact flag flow: forward must-facts refine both conditional edges and meet all predecessors/backedges; code entries and actual alternate targets start unknown, calls/status/unknown effects kill knowledge. Redundant CLC/SEC/CLV removal requires its exact raw flag value already present, never liveness or a mode/ABI assumption. Consumer reuses complete original source/native recurrence and physical observer proof, keeps source events/calls/entries/tables, returns2Bto unreachable caller tail. Both complete renderer domains save883716cycles(about1.10%), no size/RAM/peak gain.1715root/9Debug/1656358native/fullhost/74sections/46VICE pass, no sampled regressions; all39otherCLIcontrols and350timings exact. Independently execute each removed old instruction with full CPU equality/no effects; false-identity SEC/NOP prefix rejects even with equal pre-stepCPU, including when its precondition-only guard is disabled. Own256cell HWjournals remain mandatory. Next opportunity budget Dguards2985984+fastJMP1119744/application-domain is gross, not captured. Prioritize broader loops/stack/application coverage by benefit per effort. [R273 results](FLAG_FLOW_R273.md).
