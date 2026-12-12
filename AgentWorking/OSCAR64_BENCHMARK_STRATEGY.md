# Oscar64-Inspired Optimization Corpus

Research date: 2026-11-10. This is the benchmark strategy for the user's overnight
optimization request; it is not a competitor-performance claim or a language
extension. Compiler code and shared requirements were not changed by this task.

## Recent-thread context and verified primary references

The requested recent thread is **“Does oscar64 come with tests or samples related
to optimizations. If so tell me about them”**, thread
`01a1c45c-ee79-75c2-a5fc-679e773cf03f` (2026-11-09). Its answer identified loop
index rebasing, pointer page boundaries, comparison ranges, odd constant
multiplication, striped layouts, volatile effects, function-pointer optimization,
loop unrolling, particle examples, and fixed-point Mandelbrot. The separate
zero-page discussion is thread `01a1c45f-96b5-79c1-b71a-0c42945b137b`.
Only these task-relevant thread identities/findings are recorded here.

All following source files were fetched and inspected at the repository's
existing pinned Oscar64 revision **`443e3232275d43e02928c5f39681ccf4186afeb8`**.
Research copies and a source manifest are under
`build/optimization-research/benchmarks/`.

- [autotest/makefile](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/autotest/makefile)
  executes ordinary tests at default/O0/O2/O3/Os in native and bytecode modes;
  there are per-test exceptions. This is principally optimization correctness,
  not a saved code-size/cycle series.
- [loopindexrebasetest.c](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/autotest/loopindexrebasetest.c)
  fills indices 768–1023, retains the final selected pointer after a loop, and
  stores both index bytes. It checks an entire 1,280-byte surrounding window.
- [looppointerrangetest.c](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/autotest/looppointerrangetest.c)
  explicitly tests the last pointer increment crossing a 256-byte boundary.
- [cmprangeshortcuttest.c](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/autotest/cmprangeshortcuttest.c)
  counts signed/unsigned `< <= > >= == !=` outcomes inside bounded loops.
- [intoddmultest.cpp](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/autotest/intoddmultest.cpp)
  tests factors 3, 5, 7, 9, 10, with templates and `__assume` operand ranges.
- [stripedarraytest.c](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/autotest/stripedarraytest.c)
  compares normal, striped, and page-aligned striped word arrays through stores,
  arithmetic updates, reverse indexes, and reads. Larger 32-bit cases also exist.
- [volatiletest.c](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/autotest/volatiletest.c)
  checks read/write counts and ordering through Oscar64's test-device registers,
  including ignored function results and a loop where only one read contributes
  to a retained value. Those test-device addresses are not a C64 CIA interface.
- [funcvaropt.c](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/autotest/funcvaropt.c)
  exercises function-pointer selection; ZeroPage does not support this language
  feature, so it is a reference for future work rather than an exact port.
- [loopunrolltest.cpp](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/autotest/loopunrolltest.cpp)
  defines many explicit factor/stride/direction tests, but calls to those tests
  are disabled by `#if 0` in the inspected revision. The active test calls
  `autounroll`. Do not present all explicit cases as active upstream coverage.
- [fireworks_ptr.c](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/samples/particles/fireworks_ptr.c)
  and [fireworks_stripe.c](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/samples/particles/fireworks_stripe.c)
  contrast pointer-linked records and page-aligned striped records linked by
  byte indexes. They also change coordinate representation, so the original
  graphics programs are not a controlled compiler-only comparison.
- [mbfixed.c](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/samples/fractals/mbfixed.c)
  uses specialized fixed-point functions, 32-bit intermediate squares, C64 bitmap
  IO, and ROM mapping. An exact port requires unsupported arithmetic; defer it.

Write fresh ZeroPage workloads expressing these techniques and cite the relevant
source. Do not paste upstream implementation bodies into the compiler or claim
unsupported C extensions exist in ZeroPage. The inspected repository's LICENSE
is GPLv3; the source copies remain research artifacts, not newly vendored runtime
code.

## First corpus: ten useful cases

Keep readable examples in `examples/optimization/`, pure assertion wrappers in
`tests/fixtures/emu/lang/pass/optimization/`, and the single CIA effect case in
`tests/fixtures/emu/smoke/`. A small module per workload may be imported by its
wrapper; retain module-local source names in the measurement manifest. Reuse an
existing fixture when it already provides the required shape rather than making
an indistinguishable duplicate.

| Proposed workload | Reference and purpose | Independent oracle and boundary coverage |
| --- | --- | --- |
| `wide_index_rebase` | Index-rebase test; u16 `while` indices 768..1024 write two ordinary-RAM windows. Variants fill, store low/high index bytes, and retain the last selected address after the loop. | Host-generated expected complete windows, untouched prefix/suffix sentinels; last low byte `$ff`, high byte 3, cursor after loop 1024. Repeat at all 256 base low bytes in native tests. |
| `page_cross_copy` | Pointer-range test; copy/fill varying counts with u16 cursor and both aligned/unaligned RAM bases. | Entire source/destination and guard bytes, counts 0/1/2/255/256/257, pointer lows `$00/$01/$7f/$fe/$ff` plus all-low-byte native sweep. Check a retained last address and the first address after the range. |
| `bounded_relations` | Comparison shortcuts; collect all six unsigned comparison outcomes inside u8/u16 loops, including thresholds below/inside/above the proven range. | Arithmetic host counts, thresholds 4/5/10/14/15 for range [5,15); additional [250,260), 0/255/256/65535 edges. Calls and alias writes inside one variant invalidate range facts. Signed ordering remains rejected. |
| `odd_constant_multiply` | Odd-multiply test; ordinary named `times3/5/7/9/10` functions, general u16 operands and values masked to 31/63/127. | Python `(value * factor) & 65535`, byte oracles modulo 256; complete byte operands, word boundary set and optional all-word sweep. Masks are real source behavior, not unchecked assumptions. |
| `shift_extract_mix` | Reuse `optimization_shifts.zp64` and its native proof, adding an example wrapper only if useful. Exercises byte extraction plus residual shifts, 0/1/7/8/9/14/15 and dynamic counts. | Existing 2.8-million-case exact-state proof plus independent width-masked host oracles; do not inflate corpus totals by copying the same kernel under a different filename. |
| `records_vs_fields` | Striped arrays/particles; same 16-particle update represented as `[16]Particle` and explicit per-field arrays. Use identical unsigned wrap arithmetic, coordinate scale, ordering and active set. | Full per-particle records reconstructed in the host and deterministic checksum. AoS and SoA consume exactly the same inputs. 16 records of <=15 bytes fit current source limits. This measures source layout as well as compiler behavior, reported separately. |
| `active_index_chain` | Particle byte-link technique; a small explicit index list over records, with a counterpart over split field arrays. Follow links to a fixed sentinel and update only visited entries. | Host walk detects cycles and gives ordered visited indexes/state; empty/single/full/fragmented lists and index boundaries. Do not label this an exact pointer-list port: dynamic integer-to-struct pointers are intentionally unsupported. |
| `short_scalar_calls` | Direct-call adaptation of function-selection scenarios, targeting argument staging, widening and leaf-function pruning. Include nested calls, a byte return widened to a word, and literal/static/indirect argument mixes. | Independent formula oracle; all byte inputs, page-boundary pointer arguments, explicit native aliases to callee slots, and callers that consume results. A function-pointer source case stays a negative compile test if added; no function-pointer syntax extension. |
| `bounded_reduction` | Active automatic-unroll test plus explicit fixed-trip/tail shapes; sums/reductions over 0/1/2/3/7/10/11 trips, varying stride and direction using supported source. | Host sums and full memory guards. Rolled and manually grouped variants execute the same logical operations, including tail and break/continue cases. Do not introduce pragmas or compiler CLI policy flags. |
| `volatile_effect_counts` | Volatile test; ignored reads, small helper reads and partial-result loops using the existing CIA read-counter model. | Read ordinal differences and two-byte read width; count every source access independently of its retained result. This is smoke/native hardware-hook coverage, not pure language timing or real CIA wall time. Keep actual VICE validation for the later batch gate. |

Priority for the first overnight implementation: wide rebasing/page crossing,
range relations, odd constants, equal-semantics record layouts, scalar calls and
volatile effects. The remaining kernels are small additions/reuse. Each should
have deterministic test inputs and exported or otherwise reachable kernel entry
labels so native timing can invoke the kernel without assertion/setup overhead.

## ZeroPage semantic adaptations

1. Use Zig-shaped supported syntax and real declarations; Zig 0.16 remains the
   syntax front door. No C casts, increment operators, templates, `__assume`,
   `__striped`, `#pragma`, or new command-line optimization policy settings.
2. C's `unsigned`/`int` widths and promotions are not the specification. Name
   `u8`/`u16` explicitly, widen operands before a word expression where necessary,
   and make modulo-256/65536 expectations explicit. Current signed ordering and
   multiplication remain rejected; raw signed storage is not signed arithmetic.
3. Fixed source arrays are limited to 255 **bytes**, not 255 elements. Use small
   local arrays, or ordinary many-item scalar RAM pointers for larger windows.
   Use a u16 `while` for non-zero-based/wide ranges; do not enable unsupported
   `for (768..1024)` as a side effect of adding benchmarks.
4. Source pointer math uses supported indexed scalar pointers and ordinary u16
   address expressions. A retained address can be represented explicitly as
   `usize`/a scalar pointer; do not approximate its post-loop value away.
5. `[16]Particle` and separate `[16]u16`/`[16]u8` fields give an idiomatic explicit
   layout comparison. They do not change the language ABI or promise automatic
   striping. Use unsigned coordinate deltas or raw wrap additions rather than
   introducing unsupported signed physics or 32-bit fixed-point math.
6. Keep normal RAM kernels independent of C64 IO and use caller-supplied RAM
   pointers where possible. Host wrapper fixed windows must not overlap the
   assembled image, test stack, or compiler scratch. Inspect the map and reserve
   explicit addresses where the project's memory settings support it.

## Measurement and proof strategy

- Pin the accepted round-18 compiler and snapshot (SHA-256
  `d55a2eeca1d7fade35e83fecb05521339c4eae1a3949f54f4c1330523909d023`) before
  measuring new cases. New fixtures have no old history until measured with that
  saved compiler. Expand the baseline explicitly; exclude additions from old
  common-corpus deltas. Later integration must verify this hash is still the
  chosen starting point.
- Run normal hook-aware Peddle assertions first. Save source/import, compiler,
  PRG, hook count, bytes, cycles and instruction hashes/metrics through the
  existing immutable report tooling. A targeted run is explicitly partial.
- Add a separate kernel microbenchmark driver using the existing native Peddle
  ABI. Seed runtime arguments so literal propagation cannot erase the intended
  workload. Exclude setup/checksum/assertion costs from isolated kernel timing,
  and retain whole-wrapper metrics as a separate row. Keep PRG/map/label hashes.
- Correctness needs complete output windows and sentinels, result registers,
  source frames, canonical pointer identity and live stack balance. Earlier
  passes may prove all A/X/Y/P/SP; when only the declared ABI is invariant,
  declare the clobber scope explicitly and test consuming source callers.
- Use independent Python arithmetic/state reconstruction, not only a second
  ZeroPage function that could share the same compiler bug. Decimal execution
  can be a differential exact-state check without claiming source decimal-mode
  arithmetic semantics. Check ROM/IRQ zero-page effects separately from kernel
  arithmetic correctness.
- Keep elapsed host speed and CPU cycles separate. Report minimum/median/range
  across input sets or page placements, plus slower-case counts; do not hide
  page-crossing regressions behind an aggregate gain. Size reports include all
  smaller/larger rows and source-layout changes are explicitly marked.
- Do not import Oscar64's optimization flags into the application's policy.
  Our baseline is our current compiler; Oscar64/Prog8 like-for-like timing stays
  deferred until the established substantial-progress gate.

## File ownership for safe parallel implementation

A benchmark agent can own only new `examples/optimization/`, new
`tests/fixtures/emu/lang/pass/optimization/`, a uniquely named volatile smoke
fixture, `scripts/verify_optimization_examples.py`, and its dedicated baseline
artifacts. It must not edit `src/ast.zig`, parser/codegen, shared memory settings,
shared requirements, existing optimization history or `build.zig` concurrently.
The main agent owns plan/requirements integration, accepted baseline expansion,
shared docs/history, scheduling and final verification. A separate zero-page
agent owns its agreed allocator/configuration files. Run shared `build/emu`
measurement writers serially or use unique output roots; compiler invocations
for independent outputs may run concurrently with a pinned binary.

Acceptance: a useful handful of runnable examples, corresponding independent
correctness proofs, baseline measurements on our compiler, no hidden language
extension, explicit attribution/semantics, and a manifest linking each case to
its technique and exact reference. Competitor speed claims are not required for
this slice.
