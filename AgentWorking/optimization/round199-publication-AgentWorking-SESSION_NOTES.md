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
