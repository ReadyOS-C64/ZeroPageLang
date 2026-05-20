# Testing

M0 test layers:

- Zig unit tests for diagnostics, source loading, tool discovery, PRG helpers, and host memory loading.
- Negative Zag64 semantic tests for valid Zig syntax rejected by the target subset, such as `@import("std")`, `defer`, and unsupported integer widths.
- First vertical slice assembly generation for `examples/border.zag64`.
- Optional 64tass assembly when `64tass` is available through env, local tooling, or `PATH`.

Current small-demo coverage:

- `examples/small/01_border.zag64`: C64 border register write.
- `examples/small/02_flow.zag64`: `u8`, `while`, `+=`, `if/else`, screen chars/text.
- `examples/small/03_functions.zag64`: positional params, scalar returns, nested calls, bool branch.
- `examples/small/04_types.zag64`: `u8`, `i8`, `bool`, `u16`, `i16`, `usize`.
- `examples/small/05_struct_fields.zag64`: fixed-field struct initializer and field reads.
- `examples/small/06_module_main.zag64`: local `.zag64` module import and dotted module calls. `.z64` imports are also accepted by the compiler and covered by focused unit fixtures.
- `examples/small/07_loop_control.zag64`: `break`, `continue`, and observable loop counters.
- `examples/small/08_assignment_math.zag64`: plain assignment, `-=`, and binary subtraction.
- `examples/small/09_console_scroll.zag64`: Zig-style tuple formatter arguments, stream-style console printing, newline/wrap/scroll, format placeholders, and CIA-backed sleep.
- `examples/small/10_inline_asm.zag64`: inline 6502 assembly, block-local labels, branch rewriting, external KERNAL `JSR` preservation, and `@name` access to byte params/locals.
- `examples/small/10_console_scroll_human.zag64`: human-paced console scroll using frame waits between lines.
- `examples/small/11_strings_petscii.zag64`: module-scope PETSCII string constants, compile-time `++`, length-counted console output, KERNAL `CHROUT`, and KERNAL `SETNAM`.
- `examples/small/12_mutable_strings.zag64`: fixed-capacity mutable string buffers, runtime append, string assignment from `++`, console output, KERNAL `CHROUT`, and KERNAL `SETNAM`.
- `examples/small/13_string_controls.zag64`: explicit PETSCII/ASCII byte contexts, `\xNN`, multiline strings, and compile-time PETSCII control constants.
- `examples/small/14_keyboard_input.zag64`: PETSCII keyboard polling, buffered wait/read behavior, key constants, and VICE keyboard input automation.
- `examples/small/15_array_lookup.zag64`: module-scope lookup tables, mutable local byte arrays, word arrays, `.len`, indexed mutation, and visible lookup output.
- `examples/small/16_inline_asm_strings.zag64`: inline asm string operands, const string byte reads, mutable buffer byte/length writes, and visible copied string output.
- `examples/small/17_for_array_loop.zag64`: fixed-array `for`, indexed `for`, fixed range loops, lookup-table sums, mutable local array writes, and visible loop output.
- `examples/small/18_switch_dispatch.zag64`: scalar `switch` statement/expression dispatch over PETSCII key constants, range selectors, `for` table iteration, and visible output.
- `examples/small/19_enum_struct_game.zag64`: `enum(u8)` tags, enum arrays inside nested flattened structs, PETSCII keyboard input, `for`, `switch`, array indexing, field-path assignment, and visible game-state output.
- `examples/small/20_struct_value_helpers.zag64`: exact-type flattened struct copies, struct-return init helpers, struct-param scoring helpers, enum arrays, nested structs, `for`, `switch`, and visible helper output.
- `examples/small/21_pointer_mmio.zag64`: scalar pointers, typed `@ptrFromInt`, volatile MMIO stores/loads, local address-of, dereference expressions, and direct screen-memory writes.
- `examples/small/22_pointer_indexing.zag64`: many-item pointers, `[*]volatile u8` screen/color writes, pointer-indexed local buffers, table-driven `for`, and visible indexed output.
- `examples/small/23_as_casts.zag64`: limited scalar `@as`, explicit byte/word shaping, exact pointer annotations, table indexes, switch results, volatile screen/color pointers, and visible output.
- `examples/small/24_optional_union_event.zag64`: optional payload captures, optional/union event dispatch, PETSCII keyboard input, scalar switch payloads, and visible result output.
- `examples/small/25_struct_array_table.zag64`: fixed arrays of flattened structs, module table records, runtime indexed field reads/writes, enum and word fields, indexed `for`, and visible table output.
- `examples/small/26_static_abi_metadata.zag64`: visible C64 output under explicit static `zag64_options`, proving stack-region metadata and per-function `.static` frame policy remain executable through normal demo/e2e/VICE paths.
- `examples/small/27_stack_main_border.zag64`: first executable leaf `export fn main` using the Zag64 software stack, scalar locals/control flow, and a visible border-color write.
- `examples/small/28_static_calls_stack_helper.zag64`: static `main` calling a non-exported leaf stack helper through the static-to-stack bridge, with a visible border-color write.
- `examples/small/29_module_rodata_assets.zag64`: imported source-module string and array rodata grouped under the imported owner, with visible output and border-color proof through normal demo/e2e/VICE paths.
- `examples/small/30_stack_main_calls_static_helper.zag64`: stack `main` calling a scalar static helper through the stack-to-static bridge, with a visible border-color write.
- `examples/small/31_stack_calls_stack_helper.zag64`: stack `main` calling a non-exported scalar stack helper through the direct stack-to-stack bridge, with a visible border-color write.
- `examples/small/32_stack_recursive_border.zag64`: recursive scalar stack helper with checked software-stack overflow guards, producing a visible border-color write.
- `examples/small/33_reu_copy_smoke.zag64`: raw `z64.reu` copy/compare path using a far REU address, visible console output, and border-color proof through host/e2e/VICE.
- `examples/small/34_near_heap_arena.zag64`: named near arena heap allocation, byte writes through returned pointers, reset reuse, visible console proof, and border-color proof through host/e2e/VICE.
- `examples/small/35_fixed_heap_blocks.zag64`: named near fixed-block heap allocation, explicit free/reuse, reset reuse, visible console proof, and border-color proof through host/e2e/VICE.
- `examples/small/36_far_reu_arena.zag64`: named far REU arena allocation, explicit C64-to-REU and REU-to-C64 copies through an opaque far byte handle, visible console proof, and border-color proof through host/e2e/VICE.
- `examples/small/37_far_reu_struct_view.zag64`: typed far REU struct-array view over an opaque far byte allocation, explicit `get`/`set` record transfers, visible console proof, and border-color proof through host/e2e/VICE.
- `examples/small/38_far_reu_materialize_flush.zag64`: whole far-view materialization into a named near arena heap, local near-view mutation, whole-view flush back to REU, visible console proof, and border-color proof through host/e2e/VICE.
- `examples/small/39_far_reu_materialize_range.zag64`: subrange far-view materialization into a named near arena heap, local near-view mutation, range flush back to the correct REU offset, visible console proof, and border-color proof through host/e2e/VICE.
- `examples/small/40_module_metadata.zag64`: main-source `zag64_module` metadata, scalar stack export sidecar emission, visible console proof, and border-color proof through host/e2e/VICE.
- `examples/small/41_module_binary.zag64`: main-source `zag64_module` binary `.z64mod` sidecar emission, jump-table-first payload assertions outside VICE, visible console proof, and border-color proof through host/e2e/VICE.
- `examples/small/42_module_ordinals_relocs.zag64`: multi-export `zag64_module` ordinals plus metadata-only relocation discovery for a module-local stack helper call, sidecar assertions outside VICE, visible console proof, and border-color proof through host/e2e/VICE.
- `examples/small/43_module_rodata_relocs.zag64`: multi-export `zag64_module` ordinals plus `lo8`/`hi8` metadata-only relocations for a module rodata array address, sidecar assertions outside VICE, visible console proof, and border-color proof through host/e2e/VICE.
- `examples/small/44_module_loader_window.zag64`: `zag64_options.modules` load-window/REU-cache metadata recorded in JSON and binary `.z64mod` sidecars, visible console proof, and border-color proof through host/e2e/VICE.
- `examples/small/45_module_relocation_sim.zag64`: non-executing relocation simulator sidecar over a configured module load window, covering `abs16`, `lo8`, and `hi8` before/after operand bytes, visible console proof, and border-color proof through host/e2e/VICE.
- `examples/small/46_module_runtime_load_window.zag64`: first runtime `z64.module.load("id")` path, staging the current module payload through REU into a `$c000` load window, applying relocation patches, asserting visible load success, and proving the loaded jump table byte through VICE memory checks.
- `examples/small/47_module_registry_state.zag64`: one-record module registry state, `isLoaded` before/after `load`, idempotent repeated `load`, visible loaded proof, and load-window byte proof through VICE memory checks.
- `examples/small/48_module_unload_state.zag64`: one-record `unload`, clearing loaded state, reloading the current module, visible unload proof, and load-window byte proof through VICE memory checks.
- `examples/small/49_module_dynamic_call.zag64`: checked `z64.module.call` through the relocated load-window jump table, visible call proof, and load-window byte proof through VICE memory checks.
- `examples/small/50_module_disk_load.zag64`: first `z64.module.loadFromDisk("id", "filename")` path with a configured disk staging buffer, generated payload PRG sidecar, embedded-load fallback for host/VICE environments without the file mounted, visible disk-load proof, dynamic-call proof, and load-window byte proof through VICE memory checks.
- `examples/small/51_module_disk_load_real.zag64`: mounted-D64 `z64.module.loadFromDisk("id", "filename")` proof with no embedded fallback, generated module payload packaged as `enemyrt`, successful KERNAL load under VICE, dynamic-call proof, border-color proof, and load-window byte proof.
- `examples/small/52_module_preload_policy.zag64`: `.modules.policy.current.mode = .preload` proof, with startup disk loading from a mounted payload before `main`, checked dynamic-call proof, and load-window byte proof through both host EMU and VICE.
- `examples/small/53_module_on_demand_policy.zag64`: `.modules.policy.current.mode = .on_demand` proof, with no explicit load and no startup preload; the first checked dynamic call lazily uses the mounted disk loader and succeeds through both host EMU and VICE.
- `examples/small/54_module_dependency_metadata.zag64`: ordered dependency metadata proof with two ABI-visible dependency ordinals, ordinary visible runtime output, and sidecar assertions for matching JSON/binary dependency records.
- `examples/small/55_module_registry_plan.zag64`: multi-module registry metadata plan proof with current/dependency rows, dependency edges, ordinary visible runtime output, and sidecar assertions for matching JSON/binary registry records.
- `examples/small/56_module_disk_reload_matrix.zag64`: host and VICE mounted-disk proof for KERNAL-backed load, dynamic call, unload, disk reload, and second dynamic call, with C64 load-window and REU-cache byte assertions.
- `examples/small/57_module_disk_manifest.zag64`: dependency disk-manifest metadata proof with current/dependency filenames, registry capacity, ordinary visible runtime output, and sidecar assertions for matching JSON/binary/packaging manifest records.
- `examples/small/58_module_registry_rows.zag64`: target-side registry-row proof with current/dependency `isLoaded` observations, runtime-owned row bytes, planned REU cache slot constants, ordinary visible runtime output, and sidecar assertions for matching registry/manifest order.
- `examples/small/59_module_dependency_disk_load.zag64`: manifest-driven dependency disk-load proof with two separately packaged dependency payloads, dependency-row REU cache residency, dependency `isLoaded` observations, ordinary visible runtime output, and VICE REU-cache byte assertions.
- `examples/small/60_module_dependency_call.zag64`: compile-time-known dependency late-dispatch proof with separately compiled dependency sidecars, dependency disk loads, activation from dependency REU cache slots into the shared load window, ordinal jump-table calls for `u8`, `bool`, and `u16` exports, visible runtime output, and VICE load-window relocation byte assertions.
- `examples/small/61_module_dependency_unload.zag64`: dependency lifecycle proof with manifest-driven dependency load, ordinal dispatch, dependency unload clearing callability, null call after unload, reload, visible runtime output, and VICE load-window/registry byte assertions.
- `examples/small/62_module_typed_dependency_call.zag64`: typed dependency binding proof with `z64.module.import(.id, .{ ... })`, dotted calls for `u8`, `bool`, and `u16` exports, the same ordinal dispatch and activation path as low-level `z64.module.call`, visible runtime output, and VICE load-window relocation byte assertions.
- `examples/small/63_module_typed_dependency_lifecycle.zag64`: typed dependency lifecycle proof with `Binding.load()`, `Binding.isLoaded()`, `Binding.unload()`, null callability after unload, reload, typed dotted calls, visible runtime output, and VICE load-window/registry byte assertions.
- `examples/small/64_module_typed_current_binding.zag64`: typed current-module binding proof with row-`0` `load`, `loadFromDisk`, `unload`, null callability after unload, typed dotted dispatch, visible runtime output, mounted D64 payload, and VICE load-window assertions.
- `examples/small/65_module_state_metadata.zag64`: current-module persistent-state snapshot metadata proof with sidecar-visible load-window-relative ranges and REU snapshot slot planning, visible runtime output, and VICE plan coverage.
- `examples/small/66_module_state_runtime.zag64`: current-module persistent-state runtime proof; it saves two load-window bytes on unload, clears the window, reloads, restores from the REU snapshot slot, prints `MODULE STATE RUNTIME` / `STATE RESTORE OK`, and sets border color `5`.
- `examples/small/67_module_dependency_state_metadata.zag64`: dependency persistent-state metadata proof with two dependency snapshot plans, sidecar-visible per-dependency ranges, visible runtime output, and VICE plan coverage.
- `examples/small/68_module_dependency_state_runtime.zag64`: dependency persistent-state runtime proof with two separately loaded dependency rows; it mutates declared load-window ranges, switches active ownership, unloads/reloads one dependency, restores from dependency REU snapshot slots, prints `MODULE DEP STATE RUNTIME` / `DEP STATE RESTORE OK`, and sets border color `5`.
- `examples/small/69_module_dependency_preload_policy.zag64`: dependency preload policy proof; startup loads `math_core` from the mounted D64 into its dependency REU cache slot before `main`, `main` observes row loaded state, activates the dependency via ordinal dispatch, prints `MODULE DEP PRELOAD` / `DEP PRELOAD OK`, and sets border color `5`.
- `examples/small/70_module_dependency_on_demand_policy.zag64`: dependency on-demand policy proof; no explicit `loadDependency` or startup preload runs, the first typed dependency call lazily KERNAL-loads `math_core` from the mounted D64 into its dependency REU cache slot, activates through the known ordinal jump table, prints `MODULE DEP ON DEMAND` / `DEP ON DEMAND OK`, and sets border color `5`.
- `examples/small/71_module_dependency_refcount.zag64`: dependency ownership proof; idempotent typed loads ensure residency without refcount churn, explicit typed acquires increment a direct dependency refcount without reloading, release leaves the dependency callable until final release clears callability, reload restores dispatch, and the demo prints `MODULE DEP REFCOUNT` / `REFCOUNT OK` with border color `5`.
- `examples/small/72_module_dependency_graph_metadata.zag64`: dependency graph metadata proof with two direct dependencies, one transitive-only graph node, registry capacity, disk-manifest filenames for every graph row, ordinary visible runtime output, and sidecar assertions for JSON/binary graph rows/edges plus packaging manifest order.
- `examples/small/73_module_dependency_graph_load.zag64`: manifest-driven dependency graph loading proof; it mounts separately compiled `fixedmath` and `mathcore` payloads, loads the transitive prerequisite before the requested direct dependency, verifies both rows are REU-cache-resident, performs one direct dependency call through the existing ordinal dispatch path, prints `MODULE GRAPH LOAD` / `GRAPH LOAD OK`, and sets border color `5`.
- `examples/small/74_module_dependency_graph_on_demand_policy.zag64`: graph-aware dependency on-demand proof; no explicit graph load runs in source, the first typed `math_core` call finds the direct row unloaded, lazily loads `fixed_math` then `math_core` from the mounted D64, activates only `math_core`, prints `MODULE GRAPH ON DEMAND` / `GRAPH ON DEMAND OK`, and sets border color `5`.

Current sample-app coverage:

- `sampleapps/ticzagtoe/ticzagtoe.zag64`: a playable TicZagToe app using cursor-key PETSCII input, flattened `Cell`/`Board`/`Game` state, move-history bitmasks, deterministic AI, direct screen/color RAM board rendering through `[*]volatile u8`, and inline asm border feedback.

Fast host coverage:

- `zig build test` lowers every small demo and checks for expected assembly features.

Host 6502/6510 emulation:

- `zig build emu-test` runs the pure Zig unit tests first, then compiles selected Zag64 fixtures through `zag64c` and 64tass.
- The generated PRGs are loaded into a Peddle-backed host 6510 runner without launching VICE.
- The runner starts at the `main` label by default, or at the generated `$080d` program entry for startup-policy cases such as module preload; it stops at `zag64_test_exit` or explicit `test6502` pass/fail hooks.
- Host assertions cover screen RAM, border color, KERNAL output, test hook observations, C64 memory bytes such as module load-window contents, label-owned runtime state such as registry bytes, and sampled REU-cache bytes.
- Host hooks model KERNAL `CHROUT` `$ffd2`, queued `GETIN` `$ffe4`, `SETNAM` `$ffbd`, `SETLFS` `$ffba`, and `LOAD` `$ffd5`. `LOAD` succeeds when the case mounts a virtual disk file, copying the PRG payload into the configured staging address and clearing carry; otherwise it preserves the deterministic carry-set failure path.
- Language pass fixtures can opt into host-runner setup through leading comments: `zag64-emu-start: program_entry`, `zag64-emu-disk: enemyrt`, `zag64-emu-module: filename=enemyrt source=tests/fixtures/emu/modules/enemy_runtime.zag64`, `zag64-emu-memory: $c000=$4c`, `zag64-emu-label-memory: zag64_module_registry_loaded=$01`, and `zag64-emu-reu: $030000=$4c`.
- `zag64-emu-module` compiles the named source as a separate module payload and mounts its generated `.z64mod.disk.prg` under the requested C64 filename. Dependency-call fixtures also feed the generated dependency sidecars back into the host build, so the target still avoids runtime metadata parsing while host EMU proves real disk bytes from a separate source.
- Pure language fixtures live under `tests/fixtures/emu/lang/pass/` and use only `@import("test6502")`, not `c64`. They assert compiler-output behavior for scalar locals and assignment, local `const`, inferred scalar locals, limited scalar/exact-pointer `@as`, narrow layout comptime builtins, boolean values, `!`, short-circuit `and`/`or`, byte and word expressions, unsigned multiplication, unsigned bitwise masks, unsigned shifts, scalar expression-valued `if`, scalar expression-valued `switch` with scalar payload captures, optional switches with payload captures, narrow `union(enum)` values with switch payload captures, limited scalar block expressions, scalar discard statements, narrow optionals and optional payload captures, fixed-size scalar/enum arrays and indexed element mutation, scalar pointers, optional struct pointers, many-item pointer indexing, pointer-to-struct field mutation, volatile MMIO reads/writes, fixed-array/range `for` loops, `u16`/`i16`/`usize` math, scalar and enum equality/inequality, unsigned ordered comparisons, function calls/parameters/returns, nested call expressions, local imports and namespace aliases, `if`/`else if`/`while`/`for`/`switch`/`break`/`continue`, helper returns, simple and nested flattened struct fields, exact-type flattened struct copies/params/returns, field-path array indexing, string literals and compile-time concat, Zig multiline-string comment-line skipping, and inline asm register/local behavior.
- Larger pure integration fixtures may live in themed subfolders such as `tests/fixtures/emu/lang/pass/integration/`; the recursive runner discovers them automatically. `integration/ticzagtoe_core.zag64` exercises the TicZagToe rules without C64 UI code, including 2-player wins/draws, AI wins/draws, early dead-board draws, invalid moves, and move-history snapshots.
- Compile-negative fixtures live under `tests/fixtures/emu/lang/fail_compile/` and must include a `// zag64-emu-error: ...` marker that matches the expected diagnostic substring.
- Runtime-negative fixtures live under `tests/fixtures/emu/lang/fail_runtime/` and must fail through a `test6502` assertion or explicit fail hook.
- C64-facing emulator smoke fixtures live under `tests/fixtures/emu/smoke/`; the runner also keeps the `examples/small/` host-emulated smoke checks.
- `tests/fixtures/emu/smoke/keyboard_input.zag64` covers PETSCII keyboard polling, blocking buffered keypress reads, `c64.key.*` comparisons, and the host runner keyboard queue.
- `tests/fixtures/emu/smoke/inline_asm_strings.zag64` covers inline asm copying module string bytes into a mutable string buffer, setting `.len`, and mutating one buffer byte.
- `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zag64` covers local and module fixed scalar arrays, `.len`, literal/runtime indexing, bool/signed/unsigned/word element types, mutation, compound assignment, calls, returns, scalar `if`, and scalar block expressions.
- `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zag64` covers fixed-array loops, indexed loops, fixed range loops, payload/index discards, nested loops, `break`, `continue`, module tables, mutation through captured indexes, and scalar element types.
- `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zag64` covers bool, byte, word, signed equality-only, usize, char selector, comma-list selector, unsigned range selector, statement prongs, expression prongs, block-expression prongs, switch in local init/assignment/return/call args/conditions/loops, nested switch, and exact-once operand materialization.
- `tests/fixtures/emu/lang/pass/parity/control/switch_payload_captures.zag64` covers scalar statement and expression switch payload captures, including comma-list and range prongs, nested switches, read-only payload behavior, and exact-once operand materialization.
- `tests/fixtures/emu/lang/pass/parity/optionals/optionals_scalars.zag64` and `optional_pointers.zag64` cover scalar/word/bool optionals, optional params/returns, `null`, `== null`, `!= null`, `if` optional payload captures, optional `switch` payload captures, exact-once call-return captures, optional struct pointers, pointer-field mutation through optional captures, and optional-pointer null handling.
- `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zag64` covers narrow `union(enum)` locals, params, returns, assignment/copy, payloadless and payload-bearing literals, destination-typed union literals, scalar/enum/word/pointer payloads, and statement/expression union switches with payload captures.
- `tests/fixtures/emu/lang/pass/parity/composites/enums.zag64`, `enum_arrays.zag64`, and `composite_structs.zag64` cover `enum(u8)` declarations, explicit and implicit tag values, context-typed enum literals, enum params/returns/comparisons/switches, enum arrays, `for` over enum arrays, and nested flattened `Cell`/`Board`/`Game` storage with `game.board.cells[i]`, `.len`, immutable const-composite reads, and mutable field-path writes.
- Categorized parity fixtures live under `tests/fixtures/emu/lang/pass/parity/`. The recursive runner discovers these subfolders automatically; keep future broad sweeps grouped by theme instead of adding new catchall `zig_behavior_*` files.
- `tests/fixtures/emu/lang/pass/parity/scalars/` contains the baseline scalar fixtures and newer numeric/operator parity coverage.
- `tests/fixtures/emu/lang/pass/parity/scalars/as_casts.zag64` covers accepted `@as` shapes: fitting numeric literals, unsigned widening, signed explicit storage from literals, bool no-op annotations, matching enum annotations, scalar if/block/switch results, array literals and indexes, typed `@ptrFromInt`, exact same-type pointer annotations, and volatile pointer annotations.
- `tests/fixtures/emu/lang/pass/parity/comptime/layout_builtins.zag64` covers `@sizeOf`, `@alignOf`, `@offsetOf`, nested field paths, and literal/layout arithmetic in array lengths.
- `tests/fixtures/emu/lang/pass/parity/control/` contains statement/expression control-flow, short-circuit, block-expression, and discard fixtures.
- `tests/fixtures/emu/lang/pass/parity/calls/` contains function-call, parameter, return, side-effect, and caller-isolation fixtures.
- `tests/fixtures/emu/lang/pass/parity/strings_asm/` contains string literal/concat/PETSCII and inline-asm language fixtures.
- `tests/fixtures/emu/lang/pass/parity/modules/` contains local module import and namespace fixtures.
- `tests/fixtures/emu/lang/pass/parity/composites/`, `struct_values.zag64`, and `struct_params_returns.zag64` deepen enum/composite coverage and prove exact-type struct copies, const snapshots, struct-return helpers, struct-param helpers, nested arrays/fields, and instance isolation in generated machine code.
- `tests/fixtures/emu/lang/pass/parity/unit_lowering/` mirrors behavior-bearing unit-test snippets so unit-only assembly expectations also get a host-emulated proof. When a unit test embeds a `test6502` assertion in source text, the same behavior should either already exist in a language fixture or be added here.
- `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/` covers edge cases from recent Zig behavior sweeps: zero-length arrays, zero-iteration array/range `for`, bool statement `switch` without `else`, local const-array reads, early loop breaks, discarded switch expressions with side effects, and nested switch-in-for values.
- `tests/fixtures/emu/lang/pass/parity/pointers/` covers local address-of, pointer params, pointer returns through calls, bool/scalar/enum/word dereference loads and stores, literal-index array element addresses, typed `@ptrFromInt`, `@intFromPtr`, many-item pointer loads/stores/compound assignment, volatile C64 MMIO memory observation, and nonvolatile struct-pointer auto-deref field reads/writes through flattened nested storage.
- `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointers.zag64` covers `*Board`/`*Game`, `&game`, `&game.board`, pointer returns, scalar/enum/word field access, nested array field mutation, `.len` on array fields, and pointer identity observation through `@intFromPtr`.
- `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zag64` covers in-place game-state helpers, invalid move handling, temporary mutation/restore, and instance isolation without C64 IO.
- Stack metadata and codegen fixtures cover duplicate and malformed `zag64_options`, invalid software-stack zero-page pointer pairs, missing stack regions for `.stack` functions, invalid frame policies, stack frame size over 255 bytes, first executable leaf stack `main`, static callers invoking stack helpers with byte/word/bool returns, stack callers invoking static helpers with byte/bool/word/usize-shaped returns, stack callers invoking stack helpers with byte/bool/word/usize-shaped returns, recursive and mutually recursive stack helpers, imported/prefixed bridge labels, checked software-stack overflow runtime failures, rejected nested bridge arguments, rejected runtime calls from stack code, and the current stack boundary for aggregate params/locals/returns, arrays, optionals, mutable string buffers, and unions.
- Raw REU fixtures cover `z64.reu.present`, C64-to-REU copy, REU-to-C64 copy, swap, compare true/false, fill, far addresses above `$00ffff`, literal address validation, zero-length rejection, malformed API calls, and the rule that REU memory cannot be treated as an ordinary near pointer.
- Near heap fixtures cover named arena and fixed-block metadata, mixed arena/fixed heaps, two independent heap regions, cursor advancement, fixed free-list reuse, reset reuse, out-of-memory returning `null`, runtime zero length returning `null`, fixed runtime length greater than block returning `null`, pointer writes through returned near memory, helper emission on demand, section ownership, heap APIs rejected from `.stack` functions, malformed metadata, unknown heap lookups, unsupported heap functions, reserved-region overlap, final PRG overlap diagnostics, and rejected typed/slice/far allocation attempts.
- `zig build emu-test` reports separate counts for language pass, language compile-fail, language runtime-fail, and smoke cases. Current language pass fixtures contain more than 700 pure `test6502.expect*` assertions, plus lower-level hook checks for hits, snapshots, and pass/fail behavior.
- The coverage map in `AgentWorking/ZIG_BEHAVIOR_EMU_COVERAGE.md` tracks the pinned Zig 0.16 behavior-test checkout and the RepoQL-indexed upstream `github://ziglang/zig/test/behavior/**` inventory.

Assembler-backed integration:

- `zig build e2e` runs `scripts/verify_small_demos.sh --skip-build`.
- The script compiles every small demo to a `.prg` through `zag64c` and 64tass.
- `zag64c compile` verifies each PRG load address is `$0801`.
- `scripts/verify_sampleapps.sh --skip-build` separately compiles app-scale samples under `sampleapps/` so they can grow beyond the small-demo suite.

Refactor byte-equivalence workflow:

- Before a behavior-preserving backend refactor, run the full PRG-producing suite and snapshot every generated PRG hash under an untracked `build/refactor-baseline/` directory.
- Use a command shape like:

```sh
mkdir -p build/refactor-baseline/pre/files
find build -type f \( -name '*.prg' -o -name '*.asm' -o -name '*.labels' -o -name '*.vice.yaml' \) \
  ! -path 'build/refactor-baseline/*' ! -path 'build/refactor-after/*' -print | sort |
  while IFS= read -r f; do
    dest="build/refactor-baseline/pre/files/$f"
    mkdir -p "$(dirname "$dest")"
    cp "$f" "$dest"
  done
find build -type f -name '*.prg' \
  ! -path 'build/refactor-baseline/*' ! -path 'build/refactor-after/*' -print |
  sort | xargs shasum -a 256 > build/refactor-baseline/pre/prg.sha256
```

- After the refactor, rerun the same suites, create a post-refactor manifest, and `diff -u` the pre/post PRG hash manifests. Existing PRGs must remain byte-for-byte identical; if a suspicious output pattern appears during the refactor, record it for a later bug-fix pass instead of changing behavior.
- Assembly text, `.labels`, and VICE plans are copied for diagnosis, but PRG byte identity is the acceptance gate.

Optimization size workflow:

- Optimization passes intentionally change PRG bytes, so behavior and size replace byte identity as the acceptance gates.
- Before editing, run the full PRG-producing suite and copy `.prg`, `.asm`, `.labels`, and `.vice.yaml` outputs into an untracked `build/opt-baseline/roundN/files/` directory.
- Save a baseline size table as `build/opt-baseline/roundN/prg-sizes.tsv`.
- After the optimization, rerun the same suites, run `zig build size-report`, and copy the post-optimization outputs into `build/opt-after/roundN/`.
- `zig build size-report` writes `build/size-report/prg-sizes.tsv` and `build/size-report/summary.md`. Set `ZAG64C_SIZE_BASELINE=/path/to/prg-sizes.tsv` to compare against a specific baseline; otherwise the round-1 baseline path is used when present.
- Existing PRG paths should not grow during a de-bloating pass unless the tradeoff is called out before commit. New test/demo PRGs may appear without a baseline delta.
- If an optimization-adjacent language feature grows an important PRG, keep the measurement rather than hiding it. Document whether the feature still shrinks versus the original baseline and what follow-up optimizer target would make the idiomatic source shape cheaper.
- Behavior still has to pass through `zig build test`, `zig build e2e`, `zig build emu-test`, the sample-app build checks, and the optional VICE smoke suites used for that pass. For backend output-shape changes, also add a focused assembly/PRG proof when the important behavior is not directly visible in C64 RAM.

Section marker verification:

- `zig build section-marker-test` runs `scripts/verify_section_markers.sh`.
- The script compiles representative fixtures to assembly and PRG, asserts the `zag64_section_begin` / `zag64_section_end` ownership markers are present, checks the companion `.z64map.json` section map including source-module rodata owners, strips only those comments, assembles both versions with 64tass, and compares the resulting PRGs byte-for-byte.
- This is the acceptance gate for ownership marker and map metadata. VICE remains the major-phase proof that the generated programs still behave on the C64-facing harness.

Optional VICE integration:

- `zig build vice-test` runs `scripts/verify_vice_automation.sh`, which invokes the existing full headless VICE UI automation through the generated YAML plans and the sibling `vice_tasks_dotnet` harness.
- The VICE summary should include counts. It currently runs 73 small-demo VICE plan invocations plus 1 sample-app plan, for 74 headless VICE UI plans total.
- REU VICE coverage uses the normal harness path with a 16 MB REU enabled by `-reu -reusize 16384`; do not replace it with an ad hoc VICE runner.
- `scripts/verify_small_demos.sh --vice` compiles the small demos, generates VICE plans for the configured demo loop, and asserts visible screen text for demos with dedicated VICE plans. Demos 14, 19, and 24 inject PETSCII key bytes through the VICE task harness.
- `scripts/verify_sampleapps.sh --vice` compiles the sample apps, generates VICE plans, and drives app-scale UI flows. The TicZagToe plan launches once, checks invalid move handling, plays all 2-player and AI result scenarios with F1/F3/cursor/Space input, and includes representative screen/color RAM assertions for the PETSCII block board.
- Current value checks also assert visible hex output such as `TOTAL=06`, `U16=0400`, `X=05`, and `TOTAL=07`.
- The console-scroll VICE smoke asserts scrolled output including `LINE 1C`, `LINE 1D`, and `DONE 1E`.
- The PETSCII string VICE smoke asserts `STRING DEMO`, `HELLO, WORLD`, `CONSOLE PUTS OK`, `KERNAL CHROUT OK`, and `SETNAM OK`.
- The mutable string VICE smoke asserts `MUTABLE STRING DEMO`, `HELLO, MUTABLE OK`, `RUNTIME APPEND`, `KERNAL BUFFER OK`, and `BUFFER SETNAM OK`.
- The string-controls VICE smoke asserts `CONTROLS DEMO`, `REVERSE`, `RAW BYTE: A`, `BUFFER`, and `ASCII PROXY: OK`.
- The array-lookup VICE smoke asserts `ARRAY DEMO`, `LOOKUP 04 07 09`, `WORD 0101`, and `ARRAY OK`.
- The inline-asm string VICE smoke asserts `INLINE ASM STRINGS`, `ASM STRING O!`, and `ASM STRING DONE`.
- The for-loop VICE smoke asserts `FOR LOOP DEMO`, `SUM 20`, `INDEXED 04 08 0B`, and `FOR OK`.
- The switch-dispatch VICE smoke asserts `SWITCH DISPATCH`, `DISPATCH 27`, `WORD 0200`, and `SWITCH OK`.
- The enum-struct-game VICE smoke injects PETSCII `1`, `5`, and `9`, then asserts `CELLS 01 02 01`, `HIST 00 04 08`, `MOVES 03`, and `GAME OK`.
- The struct-value-helper VICE smoke asserts `STRUCT VALUES`, `CELLS 01 02 01`, `HIST 00 04 08`, and `STRUCT VALUE OK`.
- The pointer-MMIO VICE smoke asserts `POINTER MMIO`, `LOCAL 21`, direct screen-memory text `MMIO!`, and `POKE OK`.
- The pointer-indexing VICE smoke asserts `POINTER INDEXING`, `LOCAL 2A 2B`, direct screen-memory text `INDEX! OK`, and `INDEX OK`.
- The `@as` VICE smoke asserts `AS CASTS`, `BYTE 09 WORD 0109`, direct screen-memory text `AO!`, and `AS OK`.
- The static ABI metadata VICE smoke asserts `ABI METADATA` and `STATIC OK`, proving `zag64_options` metadata is exercised by a real generated C64-facing demo while the selected frame policies remain `.static`.
- The stack-main border VICE smoke asserts the `$d020` low nibble is border color `5` through VICE's memory-read shape (`$f5`), proving the first executable Zag64 software stack slice reaches a C64-visible side effect through the full UI automation harness.
- The static-to-stack bridge VICE smoke asserts the `$d020` low nibble is border color `5` through VICE's memory-read shape (`$f5`), proving a static caller can invoke a leaf stack helper through the full UI automation harness.
- The module-rodata assets VICE smoke asserts `RODATA MODULE` and `ASSET OK`, while section-marker and map tests remain the owner proof for imported `module:assets` rodata.
- The stack-to-static bridge VICE smoke asserts the `$d020` low nibble is border color `5` through VICE's memory-read shape (`$f5`), proving a stack caller can invoke a scalar static helper through the full UI automation harness.
- The stack-to-stack bridge VICE smoke asserts the `$d020` low nibble is border color `5` through VICE's memory-read shape (`$f5`), proving a stack caller can invoke a non-exported scalar stack helper through the full UI automation harness.
- The recursive stack VICE smoke asserts the `$d020` low nibble is border color `5` through VICE's memory-read shape (`$f5`), proving checked recursive stack code reaches a C64-visible side effect through the full UI automation harness.
- The REU copy smoke asserts `REU COPY SMOKE` and `REU OK`, asserts the `$d020` low nibble is border color `5`, and includes a REU-specific VICE plan action while relying on the 16 MB REU launch configuration.
- The near heap arena smoke asserts `NEAR HEAP ARENA`, `ALLOC OK`, `RESET OK`, and the `$d020` low nibble as border color `5`, proving named heap allocation and reset through the full UI automation harness.
- The fixed heap blocks smoke asserts `FIXED HEAP BLOCKS`, `FREE REUSE OK`, `RESET OK`, and the `$d020` low nibble as border color `5`, proving fixed-pool allocation, explicit free/reuse, and reset through the full UI automation harness.
- The far REU struct-view smoke asserts `FAR STRUCT VIEW`, `ENEMY OK`, the `$d020` low nibble as border color `5`, and includes a sampled REU dump, proving typed record `get`/`set` over REU through the full UI automation harness.
- The far REU materialize/flush smoke asserts `FAR MATERIALIZE`, `FLUSH OK`, the `$d020` low nibble as border color `5`, and includes a sampled REU dump, proving a whole far view can move into near heap RAM, mutate locally, and flush back through the full UI automation harness.
- The far REU materialize-range smoke asserts `FAR RANGE`, `RANGE OK`, the `$d020` low nibble as border color `5`, and includes a sampled REU dump, proving a subrange can move into near heap RAM, mutate locally, and flush back to the correct far offset through the full UI automation harness.
- The module-metadata smoke asserts `MODULE METADATA`, `METADATA OK`, and the `$d020` low nibble as border color `5`; `scripts/verify_small_demos.sh` and section-marker verification also assert the generated `.z64mod.json` sidecar contains the expected format, module id, export label, dependency ordinal shape, section data, and empty relocation list.
- The module-binary smoke asserts `MODULE BINARY`, `BINARY OK`, and the `$d020` low nibble as border color `5`; `scripts/verify_small_demos.sh` also asserts the generated `.z64mod` starts with `Z64M`, uses version `1`, has a matching additive checksum, has a nonzero payload, and that demo `01` still emits no module sidecars.
- The module-ordinals/relocations smoke asserts `MODULE RELOCS`, `ORDINALS OK`, and the `$d020` low nibble as border color `5`; `scripts/verify_small_demos.sh` also asserts JSON ordinals, a nonempty `abs16` relocation targeting `bump`, a binary relocation count, a matching additive checksum, and no sidecars for demo `01`.
- The module-rodata-relocations smoke asserts `MODULE RODATA RELOCS`, `RODATA RELOCS OK`, and the `$d020` low nibble as border color `5`; `scripts/verify_small_demos.sh` also asserts JSON and binary `lo8`/`hi8` records targeting `zag64_arr_reloc_table` with addend `1`, matching checksums, and no sidecars for demo `01`.
- The module-loader-window smoke asserts `MODULE WINDOW`, `WINDOW OK`, and the `$d020` low nibble as border color `5`; `scripts/verify_small_demos.sh` also asserts loader JSON/binary records and an empty relocation-simulator sidecar for loader metadata without relocation records.
- The module-relocation-simulator smoke asserts `MODULE RELOC SIM`, `SIM OK`, and the `$d020` low nibble as border color `5`; `scripts/verify_small_demos.sh` also asserts the `.z64mod.relocsim.json` report includes `abs16`, `hi8`, and `lo8` applied records with target labels, before/after bytes, and a relocated-payload checksum.
- The module-runtime-loader smoke asserts `MODULE LOAD WINDOW`, `LOAD OK`, the loaded window jump-table opcode at `$c000`, and the `$d020` low nibble as border color `5`; host-emulated ABI coverage checks the loaded window's relocated `abs16`, `hi8`, and `lo8` bytes against the simulator's expected patch shape.
- The module-unload smoke asserts `MODULE UNLOAD`, `UNLOAD OK`, the reloaded window jump-table opcode at `$c000`, and the `$d020` low nibble as border color `5`; host-emulated ABI coverage corrupts the window after unload and proves a later load restores it.
- The module dynamic-call smoke asserts `MODULE CALL`, `CALL OK`, the loaded window jump-table opcode at `$c000`, and border color `5`; host-emulated ABI coverage proves unloaded calls return `null`, loaded calls return scalar optionals, and reloaded calls dispatch again.
- The module disk-load smoke asserts `MODULE DISK LOAD`, `DISK LOAD OK`, the loaded window jump-table opcode at `$c000`, and border color `5`; small-demo verification asserts the generated `.z64mod.disk.prg` sidecar starts at the configured staging address.
- The real disk-load, preload-policy, on-demand-policy, and disk-reload matrix smokes mount generated module payloads under host EMU and VICE. Host EMU now also has language ABI fixtures that mount separately compiled module payload sources, proving KERNAL `LOAD` success, disk-to-staging copy, staging-to-REU cache transfer, REU-to-load-window copy, relocation patching, registry loaded/refcount bytes, and dynamic calls without falling back to embedded payloads.
- The module registry-plan smoke asserts `MODULE REGISTRY PLAN`, `REGISTRY PLAN OK`, and border color `5`; small-demo and section-marker verification additionally assert the JSON registry object and binary registry flag/record preserve current row, dependency rows, and edges in source order.
- The module disk-manifest smoke asserts `MODULE DISK MANIFEST`, `MANIFEST OK`, and border color `5`; small-demo and section-marker verification additionally assert the JSON module sidecar, binary `.z64mod` flag/record, and packaging `.z64mod.diskmanifest.json` preserve current/dependency rows and CBM-normalized filenames in dependency ordinal order.
- The dependency graph metadata smoke asserts `MODULE DEP GRAPH`, `GRAPH META OK`, and border color `5`; small-demo and section-marker verification additionally assert the JSON sidecar, binary graph flag/record, and packaging manifest preserve current/direct/transitive row order plus graph edges.
- The module registry-rows smoke asserts `MODULE REGISTRY ROWS`, `ROWS OK`, and border color `5`; host EMU and section-marker verification additionally assert row `0` compatibility labels, dependency row loaded bytes, per-row REU cache slot constants, and dependency `isLoaded` lowering.
- The module dependency disk-load smoke asserts `MODULE DEP LOAD`, `DEP LOAD OK`, and border color `5`; host EMU mounts separately compiled `mathcore` and `pathing` payloads, then asserts staging bytes, dependency REU cache bytes, row loaded/refcount labels, and dependency `isLoaded` state, while VICE mounts the generated D64 and samples each dependency cache slot.
- The module dependency-call smoke asserts `MODULE DEP CALL`, `DEP CALL OK`, border color `5`, the active load-window jump opcode at `$c000`, and a patched dependency relocation byte in the shared load window. Host EMU compiles separate `mathcore` and `pathing` module sidecars, mounts their disk payloads, proves unloaded calls return `null`, loads both dependency rows to REU, activates rows on demand, switches between rows, and checks `u8`, `bool`, and `u16` optional scalar returns through known jump-table ordinals.
- The module dependency-unload smoke asserts `MODULE DEP UNLOAD`, `DEP UNLOAD OK`, border color `5`, an active load-window jump opcode after reload, and the dependency row loaded byte. Host EMU proves load-call-unload-null-reload-call, stale window bytes remaining non-callable, inactive dependency unload preserving the active row, and two-row unload independence.
- The module dependency-refcount smoke asserts `MODULE DEP REFCOUNT`, `REFCOUNT OK`, border color `5`, dependency row loaded/refcount bytes, active row ownership, REU-cache bytes, and the active load-window jump opcode. Host EMU proves repeated ensure loads stay idempotent, explicit low-level and typed dependency acquires own the `255` cap, ordinary calls do not increment, release/unload decrements until final release, and stale window bytes are non-callable after the final release.
- The dependency graph-load smoke asserts `MODULE GRAPH LOAD`, `GRAPH LOAD OK`, border color `5`, sampled REU bytes for the transitive prerequisite and direct dependency rows, and the active load-window jump opcode after the direct dependency call. Host EMU proves topological graph load order, rollback when a prerequisite file is missing, repeated graph-load idempotency for already-loaded rows, independent row bytes, and no load-window mutation until an explicit direct dependency call activates a row.
- The graph-aware dependency on-demand smoke asserts `MODULE GRAPH ON DEMAND`, `GRAPH ON DEMAND OK`, border color `5`, direct-row active load-window bytes, and sampled REU bytes for the prerequisite and direct rows. Host EMU also covers the missing-disk path, proving the nullable call stays `null` and graph rollback leaves dependency rows unloaded when the mounted files are absent.
- The typed dependency-call smoke asserts `MODULE TYPED CALL`, `TYPED CALL OK`, border color `5`, the active load-window jump opcode at `$c000`, and a patched dependency relocation byte in the shared load window. Host EMU uses the same separately compiled dependency payloads as the low-level dependency-call tests, but source dispatches through typed bindings so the ergonomic path and low-level ordinal path stay behaviorally identical.
- The typed dependency-lifecycle smoke asserts `MODULE TYPED LIFE`, `TYPED LIFE OK`, border color `5`, the active load-window jump opcode at `$c000`, and a patched dependency relocation byte. Host EMU proves typed `load`, `isLoaded`, `unload`, null after unload, reload, and two-binding active-row switching.
- The typed current-module binding smoke asserts `MODULE TYPED CURRENT`, `TYPED CURRENT OK`, border color `5`, the row-`0` load-window jump opcode at `$c000`, and mounted-D64 disk loading after typed unload. Host EMU proves typed embedded load, disk reload, row-`0` state, null callability after unload, and typed dotted dispatch.
- The module state metadata smoke asserts `MODULE STATE META`, `STATE META OK`, and border color `5`; small-demo and section-marker verification additionally assert the generated sidecars contain the persistent-state mode, snapshot REU slot, and load-window-relative range records.
- The module state runtime smoke asserts `MODULE STATE RUNTIME`, `STATE RESTORE OK`, border color `5`, and restored C64 load-window bytes at `$c100/$c101`; host EMU also checks `zag64_module_state_current_saved` plus the REU snapshot bytes at `$030900/$030901`.
- The dependency module state metadata smoke asserts `MODULE DEP STATE`, `DEP STATE META OK`, and border color `5`; small-demo and section-marker verification assert the dependency snapshot records for `math_core` and `pathing` preserve dependency order and deterministic REU snapshot slots.
- The dependency module state runtime smoke asserts `MODULE DEP STATE RUNTIME`, `DEP STATE RESTORE OK`, border color `5`, and restored dependency load-window bytes at `$c400` and `$c500`; host EMU also checks dependency saved flags and REU snapshot bytes at `$032400/$032401` and `$032d00/$032d01`.
- The border-only demo remains covered by assembler integration and the generic border VICE plan.
