# Zag64 Design Learnings

This file captures durable guidance for future agents. `SESSION_NOTES.md` is the timeline; this file is the compass.

## Zig Syntax First, Zag64 Subset Second

Zag64 should keep using Zig's own parser as the syntax front door. If source is not valid Zig syntax after Zag64's documented preprocessing steps, reject it before lowering. After that, Zag64 may still reject valid Zig constructs when they are outside the supported subset or do not yet have a clear 6502/C64 lowering.

The preferred shape is "real Zig syntax, smaller semantics." Do not invent C-like shortcuts just because they are easy to parse.

Concrete example: `c64.console.print` uses Zig's formatter convention:

```zig
c64.console.print("LINE {x}\n", .{line});
c64.console.print("READY\n", .{});
```

Do not accept or add new examples using variadic-looking calls such as:

```zig
c64.console.print("LINE {x}\n", line);
```

That call shape is not Zig-ish, even though it would be easy for a tiny compiler.

## C64 APIs Should Reveal Machine Constraints

The `c64` module is not a generic host abstraction. It is a C64-facing library with APIs that should make the machine model visible without making normal code needlessly awkward.

Rules of thumb:

- Ordinary value arguments should accept the currently supported expression grammar, including nested function calls when codegen can preserve values safely.
- Arguments that are really compile-time placement, fixed screen addresses, or 6502 addressing-mode choices may stay narrower. Keep those restrictions explicit and tested.
- If a helper exists mostly for observability, such as `screen.hexAt`, favor predictable lowering and test clarity over pretending it is a general UI library.
- Keep unsupported-but-valid Zig forms rejected with direct diagnostics instead of guessing.

Current examples of this balance:

- `c64.vic.border = expr`, `c64.screen.putAt(x, y, expr)`, `c64.screen.hexAt(x, y, expr)`, `c64.console.print("{x}", .{expr})`, and `c64.time.sleepTicks(expr)` accept value expressions.
- `c64.screen.putsAt(x, y, "TEXT")` keeps the text as a compile-time literal because it lowers directly to fixed screen/color writes.
- Coordinate forms remain intentionally limited where they map to direct or indexed C64 screen addressing.

## Inline Assembly Is An Intentional Exception

Inline assembly is the clearest place where Zag64 straddles two languages. The user-facing form is Zig-like:

```zig
asm {
    lda #$00
    sta $d020
}
```

The block body is not Zig syntax. Zag64 extracts asm blocks in a preparser, replaces them with placeholder calls for Zig parser validation, then lowers the original block with 6502/6510-specific validation.

This exception is acceptable because it is named, scoped, documented, and tested. Future exceptions should meet the same bar:

- The syntax boundary is obvious to the programmer.
- The parser/lowering behavior is documented.
- Invalid forms fail clearly.
- Host/unit tests cover both accepted behavior and rejected unsafe cases.

## ABI Simplicity Is A Constraint, Not A Style Preference

Zag64 currently uses static locals/params, scalar returns in `A`, and compiler-owned scratch slots. This makes generated PRGs simple and inspectable, but it means features such as nested calls need deliberate codegen support.

When broadening expression support, check whether evaluation order can clobber:

- callee static parameter slots,
- `A`, `X`, `Y`,
- zero-page pointers,
- helper scratch bytes,
- C64 memory-mapped registers.

The nested-call fix uses depth-indexed `zag64_call_arg_N` scratch bytes before copying into callee param slots. Keep that pattern in mind before accepting richer expression forms in more C64 APIs.

## Ownership Metadata Comes Before Physical Colocation

Section ownership markers are the first REU/module roadmap slice. They make ownership visible in generated assembly without moving bytes: function code, function static frames, compiler scratch, runtime data, and module rodata are wrapped in comment-only `zag64_section_begin` / `zag64_section_end` markers.

Keep this distinction clear:

- marker ownership is observable metadata for tests and future map output;
- params, locals, returns, hidden payloads, and scratch still have static lifetime under `c64_static`;
- comments must not change PRG bytes, so representative PRG hashes should stay identical;
- physical colocation is the next slice and should build on the marker coverage rather than mixing both changes together.

Use `zig build section-marker-test` for the durable marker proof. It checks marker presence, strips only those comments, reassembles with 64tass, and compares PRG bytes. VICE cannot observe comments directly, so pair this with `zig build vice-test` at major phases to prove the full generated programs still run through the headless VICE UI automation harness.

## Function Static Frames Are Colocated, Not Stack Frames

The second memory-roadmap slice moves function-owned static frame storage to live immediately after each function's emitted code. This is physical placement only. Params, locals, mutable string buffers, fixed local arrays, hidden loop/payload slots, and storage-backed return records still have static lifetime and are still non-reentrant.

Keep this distinction clear:

- scalar returns stay in `A` or `A`/`X`; do not invent static return slots just to satisfy section shape;
- compiler scratch, call-arg temps, runtime data, module strings, and module arrays remain global tail storage;
- PRG bytes and symbol addresses are expected to change after colocation, so compare against a saved baseline and document the movement instead of treating byte differences as regressions;
- this is still not the software stack ABI, heap model, REU far storage, or dynamic module loader.

## Section Maps Are Observability, Not Linker Policy

`.z64map.json` is emitted from assembly section comments plus 64tass labels after the PRG assembles. It is a concrete address map for tooling and future memory validation, but it does not drive layout yet.

Keep this distinction clear:

- map sections should mirror real emitted labels and addresses, including function-colocated static frames;
- unsectioned helper routines can sit between sections, so map range ends must use the first label after a section end marker, not merely the next section start;
- empty sections are allowed and should use `null` start/end with size `0`;
- adding or changing map output must not change PRG bytes.

## Source Module RoData Uses Real Owners

Module-scope string constants and fixed array constants now carry source-module ownership in the AST. Imported constants use the import alias as their owner, while main-source constants use `main`.

Keep this distinction clear:

- labels stay prefixed exactly as before, such as `zag64_str_assets_title`, so existing references remain stable;
- rodata is physically grouped by source owner, which is intentional preparation for future module images;
- this is still static linking, not `.z64mod`, relocation, REU caching, or dynamic module loading;
- PRG size should not grow just because ownership becomes more precise, even when label addresses move.

## Local Const Is Not Comptime

Zag64 local `const` should feel like Zig source syntax, but under the current ABI it is immutable scalar storage in the same static-slot model as `var`. It is not a promise of full Zig comptime evaluation, value propagation, or address-free constants.

Consequences:

- Enforce immutability at Zag64 lowering/codegen boundaries (`=`, `+=`, `-=`), even though the backing slot is ordinary memory.
- Keep top-level scalar constants and local string/struct constants rejected until the compiler has a real semantic model for them.
- Keep inline asm conservative: `@name` operands should refer to mutable byte locals or params until the asm layer can distinguish read-only operands from write targets.

## Layout Comptime Is ABI Introspection

Zag64 `@sizeOf`, `@alignOf`, and `@offsetOf` are host-known layout facts over the current static 6502 ABI, not general comptime execution. They should disappear into immediate scalar values and must not become a back door for arbitrary constant evaluation.

Keep the boundary crisp:

- `@sizeOf(T)` returns flattened storage bytes for supported Zag64 types.
- `@offsetOf(T, "field.path")` follows flattened struct field paths and reports byte offsets from the aggregate anchor.
- `@alignOf(T)` is currently `1` because the ABI is byte-aligned.
- Array lengths can use literal/layout arithmetic, but runtime values, local constants, type reflection, `@TypeOf`, and `comptime {}` stay rejected until a real semantic/comptime model exists.

## Scalar If Expressions Need Explicit Branch Rules

Expression-valued `if` is Zig-shaped and useful immediately after local `const`/inference, but Zag64 does not yet have Zig's peer type resolution or comptime model. Keep v1 scalar-only and make branch compatibility explicit:

- A bool condition is required, just like statement `if`/`while`.
- Matching bool or matching signed branch types are accepted.
- Unsigned byte/word scalar branches may widen to a word result, with `usize` preserved when either branch is `usize`.
- Mixed signed/unsigned, strings, structs, and payload-capture forms stay rejected until there is a richer semantic layer.

This avoids silently inventing type coercions that would later fight real Zig behavior.

## Block Expressions Are Still Static-Slot Code

Zag64 scalar block expressions make source look much more like ordinary Zig, but they are not a full lexical-scope model yet. A block-local `var` or `const` is still emitted as a function-static slot under the current ABI.

Consequences:

- Use block expressions for scalar control flow and result selection, not for hiding storage lifetime or enabling shadowing.
- Require explicit `break :label scalar_expr` results so codegen can route all result paths through internal labels.
- Keep string/struct results, payload captures, standalone block scopes, and mixed signedness rejected until a semantic layer can model them deliberately.
- Treat `_ = scalar_expr;` as scalar side-effect evaluation only; pointer, tuple, and string discards stay out of scope.

## Signed Arithmetic Needs Explicit Semantics

Do not treat `i8`/`i16` arithmetic as "just the same bytes" when adding operators whose meaning depends on signed interpretation. Equality and storage can preserve byte patterns, but ordered comparison and multiplication need deliberate signed lowering and tests.

For multiplication v1, Zag64 supports unsigned `u8`/`u16`/`usize` `*` and `*=` with low-byte/low-word wrap behavior, and rejects signed operands. Future signed arithmetic should define result width, overflow behavior, and 6502 lowering explicitly before enabling `i8`/`i16` operators.

Unsigned bitwise and shift operators are highly useful for C64 code because registers, screen/PETSCII bytes, packed flags, and address math all want masks. They still need explicit type boundaries. Zag64 supports `u8`/`u16`/`usize` `&`, `|`, `^`, `~`, `<<`, and `>>`, but keeps signed `i8`/`i16` operands rejected until signed integer semantics, casts, and intent are modeled deliberately. Do not enable signed bitwise or shifts just because the same bytes could be manipulated on the 6502.

## Codegen Labels Have Two Audiences

Generated assembly labels are both machine plumbing and human/debug/test anchors. Structural labels that describe source statements, such as `while_N` and `if_N`, should have their own stable counter when tests or debugging workflows rely on their shape.

Internal helper labels introduced by expression lowering, comparison branches, bool materialization, string loops, or other scratch code should use a separate internal counter. This keeps adding one internal branch from renumbering unrelated statement labels.

When unit tests fail on label numbers after a codegen feature, first distinguish "assembly anchor changed" from "behavior changed." If the behavior is fine, preserve the stable structural anchors and move the new helper labels to an internal namespace/counter.

## Language Tests Should Not Depend On The C64 Library

Fast emulator tests now have two jobs, and keeping them separate matters:

- `tests/fixtures/emu/lang/` tests the Zag64 language subset with only `@import("test6502")`.
- `tests/fixtures/emu/smoke/` and `examples/small/` test C64-facing behavior such as screen RAM, KERNAL calls, VIC/CIA hooks, and convenience libraries.

When adding a language feature, first write a pure `test6502` fixture that asserts values directly. Then add C64 smoke coverage only if the feature changes an IO-facing contract. This keeps the fast suite about compiler semantics instead of accidentally proving that a demo happened to draw the right text.

For low-level compiler contracts such as inline asm preservation, it is acceptable for `test6502` to grow small host-only control hooks. `primeRegs` is the model: it makes the precondition explicit, has no production meaning, and exists so tests can prove the compiler restored `A`/`X`/`Y`/`P` rather than guessing from startup state.

## C64 Keyboard Input Has Two Layers

Buffered PETSCII input and physical keyboard-matrix state are different APIs. `c64.keyboard.readPetscii()` and `waitPetscii()` are KERNAL `GETIN` helpers: they return PETSCII/control bytes from the input buffer, with `0` as no key. They are right for menus, prompts, and simple command input.

Do not describe this as full key-up/key-down matrix scanning. A future held-key or game-control API should read the keyboard matrix or joystick state explicitly and document repeat/debounce behavior separately.

## Arrays Are Fixed Storage First

Zag64 fixed arrays should look like Zig source where that is useful, but v1 is deliberately storage-oriented. They are C64 lookup tables and small mutable buffers over the existing static-slot ABI, not slices, pointers, stack lifetimes, or full by-value Zig arrays.

Consequences:

- Keep array params, returns, assignment copies, address-of, slices, sentinel arrays, nested arrays, and non-scalar element arrays rejected until the ABI and semantic layer can model them deliberately.
- Use module-scope `const` arrays for lookup tables and local arrays for function-static mutable buffers.
- Keep each fixed array within 255 bytes while runtime indexing lowers through simple 6502 `,Y` addressing.
- Literal indexes should be bounds-checked at compile time; runtime indexes are unchecked until Zag64 has a runtime-safety story.

## Pointers Are Explicit Storage Addresses

Zag64 pointers are a narrow bridge to fixed storage and C64 memory-mapped IO. They are word-sized addresses over the static-slot ABI, not a full Zig pointer/slice/lifetime model.

Consequences:

- Keep pointer targets deliberate: scalar and `enum(u8)` pointers cover direct machine addresses; nonvolatile `*Struct` covers mutable flattened struct storage and in-place helpers. Whole arrays, strings, pointer-to-pointer, volatile struct pointers, and many-item struct pointers remain out of scope until their semantics are explicitly designed.
- Keep address-of narrow and obvious. `&local_scalar`, `&array[literal]`, `&local_struct`, and `&local_struct.nested` are stable fixed-storage addresses; `&const`, runtime-index address-of, and temporary address-of should remain rejected.
- `@ptrFromInt` should require an explicit pointer destination type and should stay scalar/enum-only for now so MMIO intent is visible in source. Inferred integer-to-pointer casts and raw integer-to-struct pointers are too easy to misread.
- `*volatile T` means each source dereference emits a real load/store. It is useful for VIC/CIA/KERNAL-facing MMIO, but it is not a substitute for a richer memory model, alias analysis, or runtime safety.
- `[*]T` and `[*]volatile T` are unchecked fixed-address indexing tools. They are for C64 screen/color/MMIO tables and explicit pointer-backed buffers, not slices, array decay, provenance, or lifetime semantics.
- `*Struct` uses Zig-style auto-deref field access over flattened byte offsets. It enables in-place helpers like `applyMove(game: *Game)`, but it does not imply struct-valued field copies, explicit `ptr.*.field` syntax, pointer arithmetic, or full lifetime/provenance semantics.
- Prefer `@intFromPtr` for observability and tests. Do not add pointer comparison or arithmetic until there is a deliberate semantic model beyond indexed fixed-address access.
- Be careful choosing MMIO readback proofs. Host hooks may model simple register reads as RAM-like for test convenience, while real C64/VICE register read semantics can differ by chip/register. For VICE-visible examples, prove volatile reads through known readable memory such as screen RAM unless the specific hardware register's read behavior is part of the contract being tested.
- In-place source shape and smaller output are related but not identical. Pointer-to-struct field lowering can be more verbose than copy-compacted value flow until the backend learns to cache/materialize pointer field addresses more efficiently.

## `@as` Is Type-Shaping, Not Reinterpretation

Zag64 should accept `@as` where it makes already-supported Zig-shaped source clearer, especially because Zig's behavior tests use it constantly to pin widths. It should not become a back door to casts the compiler has not modeled.

Consequences:

- Allow fitting numeric literals, unsigned widening, matching enum values, bool no-op annotations, and exact same-type pointer annotations.
- Keep runtime narrowing, signed reinterpretation, bool/integer conversion, raw integer-to-enum conversion, enum-to-integer conversion, pointer child/volatile conversion, aggregate casts, slices, strings, and other cast builtins rejected until each has a deliberate semantic model.
- Treat exact pointer `@as` as documentation for an existing pointer type. Pointer provenance, array decay, pointer casts, and lifetime semantics are still out of scope.
- Prefer diagnostics that say "unsupported @as cast" for cast boundary failures; reusing arithmetic or pointer helper errors hides the actual source construct the user wrote.

## For Loops Follow The Storage Model

Zag64 `for` should feel Zig-shaped where arrays and small count ranges are already supported, but it is still built over static slots. The v1 model is fixed-array and `0..N` iteration, not slices, pointers, iterator protocols, expression-valued `for`, or full lexical scoping.

Consequences:

- Treat payload captures as read-only scalar copies. Mutating the source array should go through `array[index]`, not a pointer payload.
- Keep `for ... else`, pointer captures, labels, string iteration, and general zip iteration rejected until their semantics are deliberately modeled.
- Avoid reusing payload/index names in the same function until Zag64 has a true lexical-scope model or unique scoped storage mapping.
- Keep `for_N` labels structural and separate from internal scratch labels, like `while_N` and `if_N`.

## Switch Is Scalar Dispatch, Not Full Zig Switching

Zag64 `switch` should be useful for byte tables, PETSCII commands, state machines, and small word dispatch, but v1 is deliberately scalar. It evaluates the operand once into compiler-owned static scratch storage and compares constant prongs in source order.

Consequences:

- Keep selectors compile-time and scalar: literals, chars, bools, C64 key/PETSCII constants, lists, and unsigned ranges.
- Require `else` for integer switches until a richer exhaustiveness model exists; bool may cover both values directly.
- Reject pointer captures, payload mutation, type/error switches, switch loops, labeled switch control, signed ranges, non-scalar results, and peer-type cleverness until those semantics are explicitly designed. Optional and tagged-union switches are now narrow special cases with explicit payload-copy rules, not a general Zig switch model.
- Keep switch comparison/helper labels internal so adding switch lowering does not perturb structural `if_N`, `while_N`, or `for_N` anchors.

## Composites Are Flattened Storage

Zag64 structs and enums should unlock useful Zig-shaped state models, but the ABI is still static storage. `enum(u8)` is a named byte tag type, and supported structs flatten their scalar, enum, fixed-array, and nested-struct fields into labels such as `main_game_board_cells`.

Consequences:

- Treat enum tags as typed bytes. Qualified tags and context-typed `.tag` literals are fine, but raw integer assignment, mixed enum comparison, casts, payloads, methods, and reflection stay rejected.
- Treat struct variables as storage aggregates with a narrow value surface. Field-path reads/writes are supported; exact-type struct params, returns, assignment, and const snapshots copy flattened static storage byte-for-byte; and nonvolatile `*Struct` can mutate flattened field paths in place. Arrays of structs, layout-compatible conversion between different struct names, struct-valued pointer-field copies, and full Zig value lifetime semantics are not.
- Const composite locals make all flattened fields immutable. That is source-level immutability over static slots, not a full Zig comptime constant model.
- When adding composite tests, include both direct field paths and nested indexed field paths such as `game.board.cells[i]`, because that is where parser flattening, type lookup, storage labels, and array lowering all meet.
- Include word-sized nested fields in composite tests. A field path such as `board.row.weight` still needs the normal `A`/`X` word convention; otherwise low-byte-only field loading can hide until a host-emulated `expectEqualU16` checks the actual machine result.
- Fixed arrays of structs are array-of-records storage, not parallel field arrays. `items[i].field` must lower as `base + i * @sizeOf(Item) + @offsetOf(Item, "field")`; flattening it to `items_field[i]` would silently change layout and would make later interop/layout builtins lie.
- Keep struct-array payload captures conservative until scoped aggregate payload storage is designed. `for (items, 0..) |_, i| { items[i].field ... }` is the v1 idiom; `for (items) |item|` would imply a read-only struct copy payload and a new static-slot naming story.

## Optionals Use Explicit Presence Storage

Zag64 optionals are Zig-shaped syntax over simple storage, not the full Zig optional model. Scalar and enum optionals are `{present, payload}` records. Optional pointers use `$0000` as `null`, which is practical on C64 for ordinary user objects but must stay documented: ultra-low-level zero-page code that truly needs address `$0000` should use a non-optional pointer and a separate flag.

When adding optional payload captures, materialize the optional expression exactly once before branching. This matters for call-return optionals because checking presence and then loading payload by re-emitting the expression would call the helper twice. Use compiler-owned scratch storage and emu tests with call-return optionals to prove the capture semantics.

Payload captures are read-only copies under the current static-slot model. Reusing the same payload name multiple times in one function can collide with static labels until Zag64 grows real lexical scopes, so fixtures should either use unique capture names or add compile-negative coverage for the boundary.

Optional switches use the same exact-once materialization rule as optional `if`: copy the optional into `zag64_optional_tmp`, switch on presence, and only allow an `else` payload capture when a separate `null` prong handles the null case. This keeps `else => |value|` from accidentally treating `null` as a payload-bearing case.

## Tagged Unions Are Tag Plus Fixed Payload

Zag64 `union(enum)` is a small static-storage construct, not the full Zig union/comptime/reflection model. Store byte 0 as the tag, reserve fixed payload bytes for the widest scalar/enum/pointer payload, and expose payloads only through `switch` captures.

Consequences:

- Keep union fields out of structs and arrays for v1; nested aggregate storage would need a separate layout and copy audit.
- Reject payload field access like `event.key`. A switch capture is the source contract because it proves the active tag before exposing the payload copy.
- Allow destination-typed `.{ .tag = value }` where the destination union is explicit, but do not generalize anonymous aggregate literals into full peer type resolution.
- Keep payload captures read-only and exact-copy. Mutating a captured union payload would imply references into variant storage, which this ABI deliberately does not provide.

## Unit Tests Need Runtime Pudding

Assembly-shape unit tests are useful, but any unit source snippet that embeds observable `test6502` behavior should have matching host-emulated coverage. The unit can prove labels, helper emission, or absence of bloat; the emu fixture proves the generated machine code actually does the thing.

When auditing a unit test, ask: "If this source contains a value assertion, where does emu execute that assertion?" If the answer is nowhere, add or extend a pure `lang/pass` fixture. This catches stale expectations in unit-only snippets before they fossilize as misleading documentation.

Keep parity fixtures categorized by language area once they grow beyond a focused scenario. Broad catchall files make it harder to tell whether a new compiler-unit behavior has an emu proof, and they make failures harder to bisect. Prefer `parity/scalars`, `parity/control`, `parity/calls`, `parity/arrays_for_switch`, `parity/composites`, `parity/pointers`, `parity/strings_asm`, and `parity/unit_lowering` over new `zig_behavior_recent_*` accumulators.

Keep doing the same after each language pass against Zig's own behavior tests. The valuable misses are often edge shapes rather than headline features: empty fixed arrays, zero-iteration loops, bool switches without `else`, exact-once operands, immutable element writes, and discarded expressions with side effects. Those are cheap to emulate and good at catching lowering assumptions.

## First Optimizations Need Behavioral Proof

Once optimization is enabled, PRG byte identity is no longer the contract. The contract becomes: the host and VICE behavior stays the same, existing PRGs do not grow without an explicit tradeoff, and the size report explains what changed.

Consequences:

- Take a size baseline before changing output, including sample apps and host-emulated fixtures. Keep the generated PRGs, assembly, labels, and VICE plans untracked for diagnosis.
- Add emu fixtures around any pattern the optimizer touches. Unit tests can prove a peephole or helper-pruning rule, but generated machine-code behavior still needs pudding.
- Peepholes must be local and conservative at first. Do not optimize across labels, calls, branches, stack operations, inline asm, volatile pointer accesses, or `test6502` hooks.
- Helper pruning should be driven by feature-use flags, not by hopeful assumptions about which library calls are "nearby." For example, console output should not drag in hex formatting unless a hex formatter is actually referenced.
- Aggregate copy compaction is a backend size optimization over the existing static-slot ABI. It is not hidden return-slot aliasing, not in-place mutation, and not a new struct pointer model.

## Refactors Preserve Bytes First

Before optimization work, backend refactors should treat current PRG bytes as the contract, even when the current assembly looks redundant or suboptimal. Capture a baseline manifest for generated `.prg` files, perform the smallest mechanical moves possible, and compare post-refactor hashes before committing.

Do not fix discovered codegen bugs or clean up inefficient output inside a behavior-preserving refactor. Write the finding down, keep output byte-identical, and handle the bug or optimization in a separate pass with its own tests and intentional output delta.

When splitting the 64tass backend, preserve `tass64.emitProgram(...)` as the public API. It is fine for the first split to keep behavior-bearing methods on the `Emitter` while extracting stateless type/layout helpers, binding data shapes, inline-asm helpers, and literal runtime routine text. Deeper statement/expression/storage extraction should stay mechanical and be guarded by PRG hash comparison.

For the optimization seam, add a pipeline layer before adding the optimizer: `emitUnoptimizedAssembly(...)` should produce the existing assembly, and `finalizeAssembly(...)` should remain a no-op until a dedicated optimization pass. This keeps the API shape ready for peepholes without mixing refactor risk with intentional output changes.

When moving recursive backend helpers out of `Emitter`, avoid wrapper-to-wrapper recursion through inferred error sets. Let extracted modules call their sibling extracted functions directly, and keep `Emitter` wrappers as compatibility shims for existing call sites.

The final pre-optimization refactor should leave expression lowering in place and only isolate low-risk library/runtime call-site emission. Put the optimizer behind an explicit module even while it is a no-op, then make the first real peephole pass a separate intentional output-changing commit with focused tests and PRG diff review.

## Inline Asm Should Use Stable Symbolic Operands

Do not teach users to reach for generated labels such as `zag64_str_name` or `main_msg_data` from source. Those names are backend details. When inline asm needs compiler-managed storage, add a narrow symbolic operand surface and test the rewriting.

String interop follows that rule: `@name.data`, `#<@name.data`, `#>@name.data`, `#@const.len`, and `@buffer.len` are source contracts. Module string constants stay read-only; mutable string buffers expose raw data and length bytes because that is exactly the fixed storage model the C64 programmer is asking to touch.

## Sample Apps Can Be Larger Than Examples

Use `sampleapps/<name>/` for app-scale Zag64 programs that are meant to be played or driven end-to-end, and keep `examples/small/` focused on compact language/runtime demonstrations. Give each sample app its own verification path so app flows can use longer VICE automation without slowing or cluttering the small-demo loop.

When a sample app has meaningful pure logic, mirror that logic in a `tests/fixtures/emu/lang/pass/integration/` fixture that imports only `test6502`. Zag64 cannot yet share arrays of structs, slices, or multi-file app modules ergonomically enough for a single reusable game-core module, so duplicating a one-file core between the playable app and pure fixture is an acceptable v1 tradeoff when the test fixture asserts the duplicated rules exhaustively.

## Future ABI Metadata Should Be Visible Before It Is Executable

For memory-roadmap work, introduce the Zig-shaped source contract before changing generated code. `zag64_options` now accepts stack region and frame-policy metadata, but only `.static` is executable; `.stack` and `.auto` intentionally fail until the scalar stack ABI exists. This keeps future-facing examples honest and gives diagnostics, import/module boundaries, and tests a stable place to grow.

Keep metadata parsing narrow and strict. Unknown fields, duplicate function overrides, invalid stack regions, imported-module options, and unknown function names should fail loudly rather than silently compiling under the current static ABI.

## Stack Layout Should Be Validated Before Stack Codegen

For the memory roadmap, planning and diagnostics can land before executable ABI changes. The scalar stack planner now proves effective frame policies, offset ordering, slot sizes, hidden loop/payload slots, and scratch reservations while `.stack` still fails before 64tass emission. This gives negative fixtures a real compiler path and keeps `.static` programs byte-stable until the prologue/epilogue slice intentionally changes output.

Keep planner metadata internal until there is a runtime stack implementation. Frame offsets are not C64 addresses and should not be documented as a `.z64map.json` contract until the stack pointer, growth direction, and bridge rules exist.

## Software Stack Vocabulary Matters

When implementing stack ABI work, say "Zag64 software stack" for compiler-managed frames in normal C64 RAM, and reserve "6502 hardware stack" for `$0100-$01ff` return addresses and KERNAL compatibility. The first executable stack slice deliberately initializes `sp`/`fp` zero-page pairs, grows upward from the configured base, and supports only leaf `export fn main`; that wording keeps future bridge, recursion, interrupt, and module ABI discussions from blending two very different stacks.

Keep stack slices behavior-first. Unit tests should prove emitted prologue/epilogue and frame-relative load/store shape, but every executable stack feature also needs host-emulated fixtures and at least one C64-visible small demo through VICE. Negative fixtures are just as important: calls, runtime helpers, bad zero-page reservations, oversized frames, and aggregate stack storage must fail before codegen can accidentally produce half-valid assembly.

## Static-To-Stack Bridges Must Preserve Returns While Releasing Frames

The first static-to-stack bridge keeps stack helpers leaf-only and lets the static caller own frame setup/release. That means scalar return registers are live exactly when the caller still needs to restore `sp = fp`; releasing the Zag64 software stack clobbers `A`, so byte and word returns must be saved in compiler-owned scratch before the release and reloaded afterward.

Do not use the 6502 hardware stack as the easy answer here. Keeping return preservation in explicit compiler scratch matches the current static ABI, keeps KERNAL/hardware-stack assumptions narrow, and makes the memory reservation visible in section markers, docs, and tests.

## Stack-To-Static Bridges Must Save FP On The Software Stack

When stack code calls a static helper, one global `fp` scratch slot is not enough. A static callee may itself use the existing static-to-stack bridge, which rewrites `zag64_stack_fp`; the original stack caller frame must survive that nested path. Save the caller `fp` pair at the current Zag64 software-stack `sp`, advance `sp` by two bytes before `jsr`, then pop/restore `fp` after the static call. Scalar returns still need compiler scratch while the bridge pops/restores `fp`, because those pointer operations clobber `A`.

Keep the v1 boundary narrow: scalar params and scalar/void returns only, and no nested call expressions in bridge arguments until nested argument evaluation has a stronger temporary model.

## Stack-To-Stack Bridges Must Evaluate Before Switching FP

Direct stack-to-stack calls need a different ordering from stack-to-static calls. Evaluate bridge arguments while `zag64_stack_fp` still points at the caller frame, store them in caller-frame compiler scratch slots planned by `frame_layout`, then save the caller `fp` pair on the Zag64 software stack. Only after those values are secure should the bridge copy args into the callee frame through `zag64_stack_sp`, set `fp = sp`, reserve the callee frame, and `jsr`.

As with the earlier bridges, return registers cannot be trusted across frame cleanup. Save scalar returns in `zag64_stack_ret_lo` / `zag64_stack_ret_hi`, release the callee frame, pop/restore the caller `fp`, then reload `A` or `A`/`X`. This keeps nested stack frames explicit and still avoids the 6502 hardware stack.

## Recursive Stack Calls Need Checked Growth

Recursive Zag64 software-stack calls should land with overflow guards, not as an unchecked curiosity. Every stack reservation must verify the next-free `sp` against `.stack.base + .stack.size` before writing frame bytes or saved `fp` state. Use a nearby guard-local branch target followed by an absolute `jmp` to the shared trap; direct conditional branches to the trap can exceed the 6502 branch range in larger generated programs.

## Raw REU Must Be Tested Through The Real Register Path

The first REU surface should stay bulk-transfer-shaped and register-driven. `z64.reu` calls now lower through `$DF00-$DF0A` helper code, and the Peddle host runner models command execution on `$DF01` writes against a 16 MB buffer. That catches the same setup-order mistakes as real code better than a host-only shortcut API would.

VICE REU tests should use the existing full automation harness, not a one-off runner. The sibling harness already launches with `-reu -reusize 16384`; keep future REU demos on that path so host, e2e, and VICE all exercise the same generated PRG.

Do not let raw REU convenience blur the memory model. REU addresses are far storage and not ordinary near pointers; v1 intentionally accepts literal addresses only and rejects zero-length transfers until the 64K hardware special case has a designed source contract.

## Near Heap Allocation Starts Explicit And Nullable

The first near heap slice deliberately exposes only named arena heaps, `allocBytes`, `reset`, and `?[*]u8`. That keeps allocation visible in source, gives out-of-memory a normal `null` result before Zag64 has error unions and `try`, and avoids promising typed allocation or slices before the ABI can represent them cleanly.

Metadata-only heap declarations should not perturb assembly. Emit heap state and helper code only when a heap API is referenced, and validate final PRG overlap from parsed metadata after assembly instead of relying on emitted heap labels.

Optional pointer test hooks need normalized presence values. A successful pointer like `$9000` is truthy for source `if`, but `test6502.expectSomePtr` should pass `1` for present rather than the pointer high byte; otherwise host tests can fail even when the generated optional pointer value is correct.

Under the current static ABI, repeated optional payload names in one function still collide in generated storage labels. Use distinct payload names in demos and fixtures until lexical static-slot scoping improves.

## Fixed Pools Use Explicit Free Without Ownership Checks Yet

Fixed-block near heaps are useful enough to justify explicit `free`, but the first implementation keeps validation out of runtime code. A fixed free writes the old free-list head into the freed block's first two bytes and makes that block the new head. That gives LIFO reuse with tiny helpers, but wrong-heap pointers, unaligned pointers, double frees, null frees, and non-heap pointers remain documented invalid behavior.

Keep tests honest about that boundary. Positive fixtures should prove allocation order, OOM, reset, and free/reallocate reuse. Negative coverage should reject bad metadata and source-level misuse such as `free` on an arena heap or `free` of a non-pointer. Runtime ownership checking can be a later debug-profile feature if the code-size tradeoff is worth it.

## First Far Handles Stay Opaque And Transfer-Only

The first far REU heap slice should not make REU memory feel like near RAM. `FarBytes` is useful only because it is opaque: it can be captured from `?FarBytes`, copied to or from C64 RAM, and reset through its owning heap, but it cannot be dereferenced, indexed, cast with pointer builtins, assigned to `[*]u8`, or freed through near heaps.

There is still no public `u24` or user-namable far-handle type in Zag64. Internally, the compiler can carry a far allocation as a plain storage record: `reu_addr_lo`, `reu_addr_mid`, `reu_addr_hi`, `len_lo`, and `len_hi`. Existing optional machinery is enough for this as long as `?FarBytes` is treated as presence byte plus that non-pointer payload, rather than trying to pretend the handle is a near pointer or a Zig integer type.

Keep the byte arena deliberately boring. Nullable `allocBytes`, explicit transfer helpers, on-demand runtime-owned cursor state, and 16 MB host/VICE coverage establish the memory tier without promising typed far pointers, slices, or direct field access too early. The next typed storage-view slice can add `get`/`set` on top of this handle discipline instead of weakening it.

## Typed Far Views Are Structured Transfers, Not Far Pointers

The first typed REU view layer should make arrays of structs convenient without weakening the far-handle boundary. `z64.reu.view(Enemy, far, count)` is a compiler-known opaque view over a `FarBytes` allocation: it carries the same internal five-byte payload plus compile-time element type/count metadata, but source still cannot name it as `FarPtr`, index it as `view[i]`, dereference it, cast it, or pass it to near APIs.

`get` and `set` are explicit record transfers. They compute a far address, stage exactly one flattened struct record through runtime-owned C64 storage, and reuse the raw REU copy helpers. That keeps the cost visible and sets up the next bulk `materialize`/`flush` slice, where hot loops can work in near RAM and copy back in larger REU-friendly chunks.

## Far View Materialization Is Explicit Heap-Backed Near RAM

Whole-view materialization should stay explicit: `FarView.materialize("main")` allocates `count * @sizeOf(T)` bytes from a named near arena heap, returns opaque `?NearView(T)`, and copies the full REU view into normal C64 RAM only after allocation succeeds. `NearView(T)` is internally just a two-byte C64 address plus compile-time struct/count metadata, not a user-namable pointer or slice.

`NearView.get` and `NearView.set` use direct C64 RAM loads/stores through pointer scratch and must not invoke REU transfers. `FarView.flush(local)` copies the whole compatible near view back to the original far base. Users own heap lifetime: materialization performs no hidden cleanup, and demos/tests should reset or otherwise manage the chosen near heap explicitly.

## Range Materialization Keeps Near RAM Pressure Honest

`FarView.materializeRange("main", start, count)` should be the default shape for working on large REU collections in small near-RAM windows. It preserves the explicit transfer cost model, but avoids allocating an entire far table when gameplay logic only needs a page-sized working set. Literal bad ranges fail at compile time; runtime out-of-bounds materialization returns `null` before near heap allocation, while runtime out-of-bounds `flushRange` is still documented invalid behavior because the API returns `void`.

Keep `NearView(T)` opaque even for ranges. Its payload remains a two-byte C64 address plus compile-time struct/count metadata; the reduced count is what lets `flushRange` copy exactly the materialized window back to `far_base + start * @sizeOf(T)`. Tests should prove both literal and runtime starts, OOM/null behavior, and high REU addresses so the range path stays a transfer API rather than a disguised far pointer.

## Module Metadata Before Module Loading

Dynamic-module work should start with validated, inspectable metadata before binary `.z64mod` loading. `zag64_module` now proves the source contract, scalar stack-export boundary, dependency ids, section references, and empty relocation-table shape through `out.prg.z64mod.json`, while deliberately avoiding loader/runtime behavior. That keeps errors compiler-side while the ABI is still cheap to adjust.

Keep the export boundary narrow until executable module objects exist. Stack-frame scalar functions are allowed because their call lifetime is explicit; static-frame-only helpers, aggregate storage, far handles, far views, near views, and heap-owned opaque values stay rejected so a future jump-table/export ABI does not inherit hidden global-storage assumptions.

## Binary Modules Start As Format Contracts, Not Loaders

The first `.z64mod` binary writer should be treated as an observable file-format contract. It now records deterministic little-endian metadata, a simple additive checksum, exported jump-table entries, and selected code/rodata bytes, but it does not relocate, reserve a RAM window, allocate REU cache, or make exports dynamically callable.

Keep tests focused on inspectability: magic/version, counts, offsets, checksum, export order, jump-table `JMP absolute` bytes, dependency/section parity with JSON, and no sidecars for non-module programs. Loader work can then evolve from a locked binary shape instead of trying to debug format and runtime behavior at the same time.

## Relocation Discovery Should Be Explicit Compiler Metadata

Do not discover module relocations by scanning payload bytes. Zag64 controls codegen, so the compiler can emit zero-byte labels plus `; zag64_relocation ...` comments immediately before supported absolute operands such as module-local `JSR helper`. 64tass preserves the labels for address calculation, ignores the comments for PRG bytes, and the sidecar writer can compute `payload_offset` from labels instead of guessing from opcode patterns.

Export ordinals are now generated from `zag64_module.exports` declaration order. Keep that order stable and visible in JSON, binary export records, and the jump table until there is a deliberate explicit-ordinal source syntax. Module-export call graphs should stay narrow: reachable helpers must be scalar stack functions, and static-frame helpers, runtime/C64 helper calls, inline asm, and opaque storage boundaries should fail before the sidecar silently omits a relocation.

`#<label` and `#>label` must be modeled as separate byte relocations, not fake `abs16` records. The loader will patch distinct operand bytes, so Zag64 now records `lo8` and `hi8` independently with their own `payload_offset`, target, and addend. Keep address-taking inside module export call graphs deliberately narrow until loader-owned mutable state exists: immutable module rodata scalar/enum array element addresses are valid, while locals, static-frame slots, mutable string buffers, compiler/runtime scratch, heap state, and labels outside the selected payload should fail before sidecar emission.

## Loader Windows Should Be Validated Before Loading Exists

`zag64_options.modules` now records the future C64 load window and REU module cache as source-level ABI metadata, but still emits no loader code. That is the right order: page alignment, reserved-memory overlap, stack/heap overlap, REU-heap overlap, final PRG overlap, and selected `.z64mod` payload fit are all cheap compiler-side checks and painful runtime surprises.

Keep loader records as contracts until relocation application is proven. JSON sidecars expose readable load-window/cache requirements; binary `.z64mod` files set a loader flag and append a fixed loader record before the payload. The next useful proof is an off-target relocation-application simulator that can patch a window image from sidecar records before any KERNAL disk IO, REU cache population, banking, registry, or dynamic calls land.

Relocation patching should be proven off-target before loader code exists. The non-executing simulator now builds the same jump-table-first payload image as the binary writer, applies `abs16`, `lo8`, and `hi8` records against the configured load-window base, and reports target math plus before/after operand bytes in `.z64mod.relocsim.json`. Keep this as the debug oracle when the runtime loader starts copying bytes into RAM; if simulator and loader disagree, the loader is suspect first.

## Runtime Loader Must Stay Matched To The Simulator

The first `z64.module.load("id")` implementation should use the relocation simulator as its contract, not as adjacent documentation. The runtime helper now stages the current module's jump-table-first payload through the configured REU cache, copies it into one C64 load window, and applies `abs16`, `lo8`, and `hi8` patches with the same target formula as `.z64mod.relocsim.json`.

Keep this loader intentionally single-module and current-module-only until registry state exists. It returns `false` for missing REU and `true` after copy/patch, but it does not resolve dependencies, unload, expose `isLoaded`, dispatch dynamic export calls, stream from disk, use UCI, or bank ROM out. Host tests should compare loaded window bytes against simulator-predicted patches before trusting broader VICE smoke results.

## Registry State Before Module Calls

Make the loaded window observable before generating export-call stubs. The first registry is deliberately one current-module record: a loaded byte plus a reserved refcount byte, with ids still validated at compile time rather than stored on target. `load` is idempotent once the loaded flag is set, and `isLoaded` reads that flag; unload, dependency ownership, refcount decrement, disk loading, banking, and dynamic calls remain separate future slices.

## Unload Clears Lifecycle State, Not Memory

The first `z64.module.unload("id")` should be honest about what it owns. It clears the one loaded byte and reserved refcount byte so `isLoaded` becomes false and a later `load` takes the full copy/relocation path again, but it does not erase the load window, reclaim the REU cache, snapshot mutable state, or imply dependency ownership. Tests should prove reload repairs stale or corrupted window bytes so the registry flag, not leftover memory contents, remains the callability contract.

## Dynamic Calls Must Use The Relocated Window

The first `z64.module.call` path must not accidentally call the original statically linked export label. Runtime `load` now patches the copied jump-table operands in the load window, and dynamic call sites `JSR` through that window entry only after checking the registry loaded byte. Unloaded calls return `null`, so stale bytes left behind by `unload` remain non-callable. Keep host tests proving `$c000` jump-table operands point at relocated payload addresses, not original PRG labels.

## Disk Loading Starts With Explicit Staging

The first `z64.module.loadFromDisk("id", "filename")` path uses an explicit C64 staging buffer, not direct disk-to-REU magic. The compiler emits a `.z64mod.disk.prg` whose load address is the configured `.modules.disk_staging.addr`; runtime KERNAL `LOAD` places bytes there, then the existing REU-cache-to-load-window relocation path takes over. This keeps file IO, REU transfer, and relocation patching as separate observable contracts.

Host emulation should not lag behind VICE once a loader path is meant to work. The Peddle runner now models enough KERNAL disk state for modules: `SETNAM`, `SETLFS`, successful `LOAD` from a virtual mounted file table, carry-set failure for missing files, C64 staging bytes, REU-cache bytes, and registry/load-window assertions. Keep both paths: host EMU should prove deterministic success and failure quickly, while VICE remains the proof that the same generated payload works through the real mounted-D64 harness.

Separate module-payload host tests are useful before the runtime can load arbitrary external packages, but they are transitional. The target still never consumes sidecars; the compiler may consume them to prove export ordinals, relocation records, and ABI shape, so `zag64-emu-module` fixtures must mount separately compiled payload sources that match the sidecars supplied to the host build. This is still valuable: it proves the host app really loads disk bytes from another compiled source instead of its own embedded sidecar.

## KERNAL Disk Filenames Are C64 Bytes

`loadFromDisk("id", "enemyrt")` should let source stay readable, but the bytes handed to KERNAL `SETNAM` must match the CBM directory entry. `c1541` stores that filename as uppercase PETSCII/CBM bytes (`ENEMYRT`), so emitting lowercase ASCII made the mounted-D64 VICE proof fail with a real file-not-found path. Keep disk filename encoding explicit and tested at the assembly-byte level whenever expanding KERNAL file APIs.

## Preload Is Startup Policy, Not Autoload

`.modules.policy.current.mode = .preload` should lower to one explicit startup call to the existing disk loader before `main`, not to hidden dynamic-call autoload. `z64.module.call` must stay checked against the registry loaded byte, so host tests can still observe the unloaded path when the Peddle runner starts at `main` and VICE can prove the BASIC-entry preload path with a mounted D64.

## On-Demand Loading Belongs At Explicit Calls

`.modules.policy.current.mode = .on_demand` should be lazy only at explicit `z64.module.call("id", "export", .{...})` sites. The call site checks the current-module loaded flag, invokes the existing disk loader only when needed, rechecks the flag, and still returns `null` if loading fails. Do not hide this behind ordinary dotted-call lowering; the source should keep module-loading cost and failure visible until a real multi-module resolver exists.

## Dependency Metadata Can Precede Dependency Loading

Dependency ids are now valid, ordered, inspectable module metadata before they are executable loader inputs. Keep source-order dependency ordinals stable in JSON and binary sidecars, reject duplicates early, and continue making `load`, `loadFromDisk`, `isLoaded`, `unload`, `call`, `.preload`, and `.on_demand` require empty `.deps` until a real multi-module registry and resolver own dependency lifetimes.

## Registry Shape Before Dependency Loading

The first multi-module registry should be a validated, inspectable plan before it owns runtime rows or file IO. `.modules.registry.capacity` now commits source to enough rows for the current module plus dependencies, rejects self-dependencies, and emits JSON/binary current/dependency rows plus edges. Keep dependency loading, D64 search, refcount ownership, and dynamic dependency calls separate so tests can prove the ABI shape without pretending dependencies are executable.

## Package Filenames Before Dependency Resolution

Dependency filenames and package order should be validated and inspectable before a resolver owns loading. `.modules.disk_manifest` now records the current module filename and exactly one filename per declared dependency, emits JSON/binary plus `.z64mod.diskmanifest.json` rows in dependency ordinal order, and keeps executable APIs empty-deps-only. This gives tooling and future D64 packaging a stable contract without implying dependency REU cache slices, target registry rows, or dynamic dependency calls exist yet.

Dependency graph shape should be validated before it owns runtime behavior. `.modules.dependency_graph` now proves direct/transitive ids, deterministic row order, manifest coverage, self-dependency rejection, and cycle detection entirely in parser/sidecar/fixture coverage. That keeps future graph loaders from discovering bad package shape on a C64 target where diagnostics and rollback are expensive.

## 2026-05-17 - Dependency Rows Can Be Observable Before They Are Loadable

Target-side registry rows are useful before dependency loading exists. Row `0` remains the current module and keeps the legacy `zag64_module_registry_loaded/refcount` labels; dependency rows follow dependency ordinals, start unloaded, and can be read by `z64.module.isLoaded("dep_id")`. Each row records planned REU cache slot math from the manifest and load-window size, but only current-module load/unload/call mutate row `0`. Keep this separation: dependency rows are observability and ABI shape before later slices give them loading, activation, call, and refcount behavior one step at a time.

## Dependency Cache Residency Is Not Callability

Manifest-driven dependency loading should stop at the REU cache boundary first. `z64.module.loadDependency("dep_id")` can prove filename lookup, KERNAL staging, loaded-length calculation, staging-to-REU copy, and dependency row loaded/refcount state without implying the dependency is relocated, resident in the C64 load window, export-resolved, or dynamically callable. Keep host and VICE tests checking both sides of that boundary: REU bytes and row flags may change, but row `0` and the shared load window remain current-module territory until a dedicated activation design lands.

## Dependency Dispatch Is Compile-Time Known, Not Reflection

The DLL path should stay small enough for 6502 realities: dependency export names, ordinals, scalar signatures, stack-frame offsets, payload length, and relocation patch bytes are compiler-side facts from sidecars. Runtime late dispatch should only check whether a registry row is loaded, activate that row from REU into the shared load window when needed, and `JSR` through `load_window + ordinal * 3`. Do not add target-side method-name lookup, signature parsing, JSON/binary metadata parsing, or reflective dispatch tables; the source-visible `z64.module.call("dep", "export", .{...})` is checked at compile time and remains nullable only because loading/activation can fail at runtime.

## Typed Module Bindings Are The Ergonomic End State

The current string-literal `z64.module.call("dep", "export", .{...})` shape is a useful bring-up surface because it makes late dispatch, sidecar validation, nullable failure, and loader cost obvious while the ABI is still moving. It should not be mistaken for the final user-facing style. The long-term goal is a typed binding such as `const EnemyAI = z64.module.import(.enemy_ai, .{ .score = fn (u8) u8 });` with calls like `EnemyAI.score(value)` lowering to the same compile-time-known row/ordinal/signature path. Module ids can become comptime identifiers/tags in source; target code still must not store or compare names. Now that dependency unload and active-window ownership have concrete semantics, typed bindings are the right next ergonomic layer as long as they do not change the underlying ABI.

## Dependency Unload Clears Callability, Not Bytes

`z64.module.unloadDependency("dep_id")` should release dependency ownership and clear `zag64_module_registry_active_row` only on the final release when that row owns the shared load window. It must not pretend to erase the C64 load window, REU cache slot, staging buffer, or payload bytes. Tests should prove the sharp edge directly: after final release, stale bytes can remain visible, but dependency calls return `null` until `loadDependency` or `acquireDependency` restores the row state.

Typed module bindings must stay compile-time sugar, not a second module ABI. `z64.module.import(.dep_id, .{ .method = fn (T) U })` is useful because it removes stringly source calls and catches signature drift against dependency sidecars, but the generated target code should be the same row/ordinal/relocation path as `z64.module.call`. Do not let bindings introduce target-side method-name strings, signature tables, JSON parsing, or reflection; the C64 runtime should still only manage loaded rows, active-window ownership, and jump-table dispatch.

Typed dependency lifecycle methods should be boring aliases, not new state. `Binding.load()`, `Binding.acquire()`, `Binding.isLoaded()`, `Binding.release()`, and `Binding.unload()` are clearer source spelling for the same dependency ensure, explicit acquire, loaded-byte read, and release helpers. Tests should keep proving that final release clears callability while leaving stale bytes alone, and that reload restores the same row/active-window behavior as the low-level API.

Typed current-module bindings should be the same kind of boring alias over row `0`. `Binding.load()`, `Binding.loadFromDisk("file")`, `Binding.isLoaded()`, `Binding.unload()`, and typed export calls are easier to read than the stringly bring-up API, but they must still lower to the existing current-module helpers and checked ordinal dispatch. Keep proving the generated assembly does not contain binding names, because that is the easiest way to catch accidental target-side reflection.

Persistent module state needs an explicit byte-range contract before runtime copying. `.modules.state.current` records load-window-relative ranges and an REU snapshot slot, while code and rodata stay immutable payload bytes. Keep snapshot ranges nonzero, non-overlapping, and sidecar-visible before adding save/restore helpers, so unload semantics remain honest about which mutable bytes are preserved and which stale bytes are merely leftovers.

Current-module state must be saved before losing active ownership of the shared window. The runtime now snapshots row `0` ranges before current unload clears callability and before dependency activation overwrites the window, then restores those ranges after current load/loadFromDisk/reactivation patches the payload. Keep that order: payload copy and relocation rebuild immutable code/rodata, then the saved mutable ranges overlay the restored module image.

Dependency state should become sidecar-visible before it becomes executable. `.modules.state.deps` reserves deterministic per-dependency snapshot slots in dependency ordinal order and records explicit load-window-relative byte ranges, but runtime hooks should land separately so dependency activation does not start guessing which stale bytes are meaningful.

Executable dependency state must be saved before the shared load window changes hands. Dependency activation should save the currently active persistent row, rebuild the target payload and relocation patches, then restore the target row's saved ranges. Active dependency unload should also snapshot before clearing callability. This keeps explicit byte ranges meaningful without dirty tracking, runtime metadata parsing, or pretending stale bytes are authoritative.

Dependency preload should mean REU-cache residency, not callability. Startup dependency policy should call the same manifest-driven row loaders in dependency ordinal order, set loaded/refcount bytes on success, and leave the shared C64 load window inactive until an explicit dependency call performs activation and ordinal dispatch.

Dependency on-demand should live only on explicit dependency call paths. A low-level `z64.module.call` or typed binding call may run the manifest-driven row loader when its direct dependency row is unloaded, but it must recheck the loaded byte and still return `null` on failure; the target runtime still does no name lookup, signature reflection, transitive dependency resolution, or ordinary dotted-call autoload.

## Dependency Refcounts Are Ownership, Not Call Counts

Direct dependency rows now separate idempotent residency from explicit ownership. `loadDependency`, typed `Binding.load`, dependency preload, dependency on-demand, and `loadDependencyGraph` are ensure paths: they load an unloaded row and set refcount `1`, but already-loaded rows stay unchanged. `acquireDependency` and typed `Binding.acquire` are the only repeated ownership increment paths, capped at `255`; `releaseDependency`, typed `Binding.release`, and compatibility `unloadDependency` decrement, with only final release clearing callability and active-window ownership. Keep this split: goals/policies should make modules resident, while ownership APIs should be opt-in so ordinary calls and graph/policy helpers do not silently consume refs.

## Graph Loading Stops At REU Residency

Manifest-driven dependency graph loading should reuse the ordinary ensure row loaders in topological order and roll back only the rows newly loaded by that API call. It must not imply transitive exports are callable: `loadDependencyGraph` gets prerequisite payloads into REU cache slots, while activation and ordinal dispatch remain limited to direct dependencies with compile-time sidecars. Separate module payload fixtures also need ABI-equivalent loader metadata, including the same staging address, because KERNAL `LOAD` honors the payload PRG's load address in both host EMU and VICE.

Idempotency is worth preserving as a first-class loader contract. Policy-driven loading and graph loading are about satisfying residency goals, not claiming ownership, so they should be small and fast no-ops when rows are already loaded. The target runtime can still support explicit ownership through one refcount byte and acquire/release helpers; there is no need for goal bitsets, target-side names, or reflection to make those concepts coexist.

## Module Scratch Must Relocate With Payload Code

When a module payload uses compiler stack-return scratch such as `zag64_stack_ret_lo` / `zag64_stack_ret_hi`, those operands must be relocation records and the compiler scratch section must be selected into the module payload. Otherwise relocated dependency code can write to the original PRG address range instead of payload-local scratch, corrupting the host program after activation.

## Graph-Aware On-Demand Is A Cold-Path Policy

Graph-aware dependency on-demand should not make every dependency call pay for graph logic. The call site should first read the direct dependency row's loaded byte; only the cold unloaded branch should run `loadDependencyGraph`, and even then it activates only the direct dependency for ordinal dispatch. That preserves the fast already-loaded path and keeps transitive prerequisites as REU-cache residency, not target-side names, reflection, or transitive callability.

Graph-aware dependency preload is still a residency goal, not callability. Startup may use the graph loader to cache prerequisites before the direct dependency, but it must leave `zag64_module_registry_active_row` alone and wait for an explicit direct dependency call to copy the row into the shared window and dispatch by ordinal.

Typed `Binding.loadGraph()` should stay as boring as the other typed lifecycle methods. It is source ergonomics over `loadDependencyGraph`, not a new graph binding ABI: the target still sees only row bytes, manifest filenames, graph loader scratch, and ordinal dispatch after an explicit direct dependency call.

## Graph Acquire Is Ownership, Not Residency

Keep `loadDependencyGraph` idempotent as the fast residency goal: it ensures graph rows are cached in REU and leaves already-loaded rows alone. `acquireDependencyGraph` is the explicit ownership path and must increment every already-loaded row in the requested graph, roll back only refs acquired by that call on failure, and still avoid target-side graph names, reflection, or transitive export callability.

## Graph Release Clears Ownership, Not Bytes

`releaseDependencyGraph` should mirror graph acquire in reverse topological order and delegate final-release behavior to the existing row release helpers. It clears callability and active-window ownership only when refcounts reach zero; it must not erase REU cache slots, staging bytes, or stale load-window bytes, because registry state remains the authority for whether a dependency can be called.

Typed graph ownership bindings must stay boring sugar. `Binding.acquireGraph()` and `Binding.releaseGraph()` lower directly to the low-level graph ownership helpers, so the runtime still sees only row indexes, refcount bytes, REU cache slots, and jump-table ordinals. No target-side binding names, graph names, signatures, or reflection tables are introduced for the ergonomic form.

Graph-node callability should begin with compile-time sidecar acceptance, not runtime behavior. Accepting sidecars for transitive graph rows lets the compiler validate ids, load-window compatibility, scalar signatures, payload size, and relocations before any dispatch path exists. That keeps the eventual call path row/ordinal-known and prevents graph metadata from becoming target-side reflection.

Low-level graph-node calls should be explicit and cold-path honest. A transitive row can be dispatched only when source names it, compile-time sidecars validate its scalar export ABI, and some earlier residency path has loaded the row into REU. The runtime still only checks the row loaded byte, activates the row into the shared window when needed, patches known relocation bytes, and jumps by ordinal; it should not autoload transitive rows or inspect graph metadata on target.

Typed graph-node bindings are just compile-time sugar over explicit graph-node calls. Allowing `FixedMath.bias(value)` improves source readability, but the binding must still be module-scope, sidecar-validated, and row/ordinal-known; lifecycle roots stay on direct dependencies so transitive-only bindings cannot secretly become loaders, graph owners, or target-side reflection points.

## Multi-Window Metadata Is Residency Planning, Not Banking

Extra load windows should land first as validated, sidecar-visible C64 RAM contracts. `.main` stays the compatibility window and current-module home, while dependency rows can be assigned to named ordinary RAM windows before runtime activation uses them. Keep the mental model clean: this is compile-time row/window planning for future relocation and dispatch, not target-side window names, reflection, ROM banking, or automatic allocation heuristics.

Window-aware activation should stay row/ordinal-known and per-window small. A dependency assigned to `.aux` should save only the row currently active in `.aux`, copy and relocate into `.aux`, set `zag64_module_registry_active_row_aux`, and dispatch through the configured visible-RAM aux base plus `ordinal * 3`; it should not evict row `0` from `.main` or make the target parse window names. Multi-window support is ordinary RAM residency planning, not banking.

Typed multi-window bindings must remain exactly the ergonomic layer, not a second ABI. `MathCore.add(value)` and `FixedMath.bias(value)` should lower through the same assigned-window activation helpers as low-level `z64.module.call`: compile-time sidecars pick row/window/ordinal, runtime checks loaded and active bytes, then jumps through the assigned window. Tests should keep looking for leaked binding names so this never drifts into target-side reflection.

VICE caught the important distinction between "RAM exists underneath" and "RAM is currently visible to the CPU." Extra load windows must use ordinary visible RAM until a banking slice explicitly owns BASIC/KERNAL ROM mapping. `$a000` is tempting for a large window, but without processor-port banking a `JSR $a000` enters BASIC ROM in VICE; use visible RAM such as `$6000` for current multi-window tests.

BASIC-under-RAM support should start as explicit metadata, not implicit address magic. `.bank = .ram_under_basic` makes the `$a000-$bfff` contract sidecar-visible and testable before runtime helpers toggle `$0001`; default `.visible` windows keep rejecting ROM ranges for extra windows so accidental BASIC ROM dispatch stays caught.

Current-module `$a000` execution needs banking around every CPU-visible touch, not just the final `JSR`. The row-`0` loader has to expose RAM under BASIC for REU copy, relocation patches, state save/restore, and ordinal dispatch, then restore `$0001` immediately. Banked dispatch must preserve returned `A`/`X` while `$0001` is restored, and tests should assert the processor port returns to `$37` so the rest of the program is not left in a surprising memory map.

Dependency BASIC-bank windows should be treated as just another assigned-window mode, not a separate dispatch ABI. The compiler still chooses row/window/ordinal at compile time; runtime only wraps that window's activation, state save/restore, and `JSR assigned_window + ordinal * 3` in local `$0001` save/restore. Host tests should inspect underlying `$a000` RAM, while VICE should mostly prove behavior and port restoration because monitor reads after restore see BASIC ROM again.

KERNAL-under-RAM support should start with the same explicit metadata discipline as BASIC banking. `.bank = .ram_under_kernal` is a sidecar-visible `$e000-$ffff` contract first; executable support then has to prove HIRAM toggling, interrupt-state preservation, return-register preservation, and `$0001` restoration around every CPU-visible copy, patch, state, and dispatch operation.

Current-module KERNAL-bank runtime has a stricter stack hazard than BASIC banking. Because `php` leaves status on the 6502 hardware stack until the wrapper restores it, banked dispatch must preserve returned `A`/`X` in runtime scratch bytes rather than pushing them above the saved status. Keep module exports executing from `$e000` KERNAL-independent unless a later design adds KERNAL-call trampolines.

Dependency KERNAL-bank windows should reuse the same compile-time assignment model as visible and BASIC windows. The runtime only needs the assigned active-row byte, REU cache slot, relocation patch bytes, and ordinal; the HIRAM wrapper is local around activation/state/dispatch and must leave `$0001` plus processor status restored before returning to ordinary program code.
