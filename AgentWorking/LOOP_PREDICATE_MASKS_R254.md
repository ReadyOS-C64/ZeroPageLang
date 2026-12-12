# R254: finite predicates become loop-carried masks

Verified checked ReleaseSafe compiler `a2f65d5f529294f8fa6ff02945ae8a584b44cb6bb80273f65a28c8967f832804`, versus installed R253 `c8bed47e…`. This is a reusable typed finite-predicate/loop-invariant transformation, with no source-language feature, compiler flag, ABI policy, arena or zero-page change. Normal original helper bodies and callable interfaces remain. Production sample sources are unchanged.

## Measured effect

Fresh Peddle measurements of the complete original applications, using the same inputs and scope as the accepted earlier rounds:

| Application / scope | Cases | R253 cycles | R254 cycles | Fewer cycles |
| --- | ---: | ---: | ---: | ---: |
| Original renderer | 4,608 | 129,053,786 | 124,553,624 | 3.4870% |
| Idiomatic renderer | 4,608 | 130,359,182 | 125,880,728 | 3.4355% |
| Original startup | 32 | 1,139,584 | 1,133,760 | 0.5111% |
| Idiomatic startup | 32 | 1,138,848 | 1,135,616 | 0.2838% |
| Original key/release replays | 272 | 27,885,284 | 27,648,972 | 0.8474% |
| Idiomatic key/release replays | 272 | 27,873,585 | 27,691,894 | 0.6518% |
| Original helper kernels | 741,347 | 56,341,651 | 56,341,651 | unchanged |
| Idiomatic helper kernels | 741,347 | 56,435,554 | 56,435,554 | unchanged |

There are no positive per-case deltas. Renderer samples cover every physical cell byte, legal/invalid cursor bytes and mixed boards. The existing 54-case legal-game subset improves 3.3431% / 3.2160%; these are included cases, not extra runs or exhaustive legal-game coverage. With R252, renderer cycles are 6.6373% / 6.5569% lower than R251. Keep each baseline and denominator; do not add percentages or call these elapsed-gameplay or competitor results. Key replay uses an explicit GETIN environment; VICE supplies real C64 behavioral evidence.

| Resource | Original before → after | Idiomatic before → after |
| --- | ---: | ---: |
| PRG bytes | 7,518 → 7,518 | 7,677 → 7,677 |
| Loaded bytes excluding load header | 7,516 → 7,516 | 7,675 → 7,675 |
| Mutable working bytes | 260 → 262 | 248 → 250 |
| Caller executable instruction bytes | +2 | +2 |
| Total constant zero-fill bytes | 385 → 381 | 434 → 430 |
| Renderer hardware-stack peak | 6 → 6 | 6 → 6 |
| Startup / key / helper hardware peak | 10 / 16 / 2, unchanged | 10 / 16 / 2, unchanged |
| Software arena / new zero-page bytes | 0 / 0 | 0 / 0 |

The 59-byte preheader plus six shift bytes replace a 61-byte predicate and two-byte comparison: executable code grows two bytes. Four old padding bytes cover that growth and two mutable mask cells. New mask data ends exactly at the old caller allocation boundary; following source objects/function entries stay fixed. Section maps include padding, so a smaller section labeled `code` is not an executable-byte saving. Added mask cells return to zero after every admitted complete loop. This is an explicit speed/RAM tradeoff, not dead-code or loaded-size savings.

Five alternating normal compile/64tass samples per compiler/app gave median host wall times 0.918→1.020s and 1.135→1.254s. The finite-domain proof costs approximately 0.10–0.12s here; these noisy local host timings are separate from target-cycle results. Preserve `compile-time.json` raw samples.

## Implementation and admission

`finite_predicate.zig` partially evaluates pure private bool helpers into a decision tree over invariant byte parameters, with constant masks for a literal induction range of 2–16. Supported expressions and early/nested returns are explicit; effects, local mutation, unsupported expressions, mixed index/invariant return dependencies, wide parameters and public functions decline. Enum/bool formals retain the entire 0–255 physical domain, including unnamed enum values and noncanonical booleans.

`finite_predicate_native.zig` independently decodes the actual old inline predicate and generated preheader into a small forward native CFG. Its whitelist excludes X/Y/SP/V/D/I changes, calls, stores to old state and incoming-flag assumptions. All old predicate truth values and new mask words agree for every invariant-byte combination and induction value. Setup's A=0 must come from the actual zero-counter packet; the old predicate starts with unknown A/C/N/Z. The conservative cost model requires non-regression for every admitted input, including taken-branch page costs and retained header/body branch displacement allowances. A cheap invariant-only predicate is rejected.

`loop_predicate_masks.zig` runs once after final stack/frame selection. It reuses the complete source/IRQ/banking/physical/code-origin certificate, original function/storage layout, actual call-effect and source-derived indirect-store analysis. The selected loop must have a positive fixed literal count, canonical full counter/capture initialization and latch, one mandatory predicate publication and forward body control. Full counter/capture words, invariant formals and pointer words are protected from native and transitive writes. Every selected address/loop operand must retain its canonical encoding; a forced-byte counter can invalidate the induction proof even when the effect parser recognizes the symbol.

The preheader computes an actual private mask once. Each old inline predicate becomes absolute `LSR high; ROR low`; original final `CMP #0; BEQ false` becomes `BCC false`. Original formal stores, first helper calls and all source declarations remain. Original inline labels remain in a separate existing namespace; new setup labels use their own namespace. The normal predicate helper entry/body is untouched. Both source-aware successor queries must prove old A/N/Z/C killed before use, and the loop header must kill preheader changes. X/Y/SP/V/D/I remain exact. No arbitrary function-ABI flag mask is used.

Mask storage has a separate complete native/source origin proof, including full unsigned indexed accesses and ordinary ignored NMOS dummy reads. It has no escape/IRQ/public observer, occupies two certified zero-fill bytes and is rechecked with the final region/storage model. Every original storage label retains its owner, offset and conservative physical interval. Unknown effects, aliases, entries, notes, encodings or insufficient padding retain normal compilation. Admission is based on shape/proof, not function names: renamed helpers/callers/parameters and 9/10/16-trip variants pass.

This extends the loop-invariant/strength-reduction and target-aware representation lessons already recorded from Oscar64 and Prog8 in OPTIMIZATION_ROADMAP.md. It is ZeroPage's finite-mask lowering, not a claim that either reference compiler implements this exact transform. Direct competitor reruns remain deferred.

## Verification

- 1,638 root unit tests plus 15 emulator-runner units, all checked ReleaseSafe; 12 targeted Debug tests contain nine substantive new tests and three discovery wrappers. The existing native-spill exact-output test now compares its proper pre-mask checkpoint, retaining all negative coverage.
- Full host suite: 241 language passes, 571 compile failures, nine runtime failures, 109 smoke cases. All 350 target metric lines are identical to R253. All 74 assembler section-marker fixtures pass.
- 33,554,432 actual Peddle shift pairs: all 65,536 mask words ×64 statuses ×4 hardware SPs ×2 page placements. Exact A/X/Y/SP/V/D/I, result/N/Z/C, 12 cycles and all four actual NMOS writes (including old-value dummy writes) checked.
- 1,492,518 canonical whole-source native pairs; 7,104,448 actual source boundaries and 21,219,456 full parameter bytes per phase; 2,683,620 real JSRs and 5,367,240 own return bytes per phase. Every original source function is exercised. Physical entries/returns and private inline entries compare full raw CPU/SP/formals. At the explicitly certified private predicate exits only, old A!=0 equals actual new carry; X/Y/SP/V/D/I/B stay exact and new A must equal its actual entry A. The consumer proves subsequent A/N/Z/C deaths on both paths. This representation cut is distinct from physical callable ABI proof.
- 97,182 actual mask initializations /874,638 consumes /3,773,886 added private writes independently checked against full physical inputs and each mask evolution/drain. All other ordered ordinary/HW writes, IO, actual final ordinary RAM and outer CPU match. Removed ordinary predicate reads are licensed by the finite-domain/effect/alias proof; read journals are not falsely declared equal.
- Moved real call sites have independently bound actual old/new instruction PCs. Every actual JSR writes its own PC+2 at its own SP and every real RTS consumes actual raw memory. Only the comparison journal normalizes validated static site/byte roles. No comparison shadow supplies CPU reads.
- Independent zero-byte annotation/reassembly binds every function instruction and both retained runtime GETIN call sites. A separate mask oracle plus original-byte control relocation reconstructs both entire PRGs; original interfaces/source data addresses/labels remain.
- Actual CLI loader snapshots full AST/types/arrays/options/module BEFORE emission, proves both shared checkpoints equal normal old/new CLI output, and verifies no source mutation against current and accepted earlier inventories.
- Actual target faults for retained-helper carry (same bool A), a mask bit and a redundant scratch publication diverted to hardware all fail. Fault journals use separate paths.
- One final normal-IRQ/KERNAL/keyboard VICE batch: both full interactive applications, 23 steps each, 46 successful steps, no degraded steps. Uses unchanged production sources and current compiler plans.

The first native startup audit identified two unpaired runtime GETIN call sites outside function markers; both phases correctly failed. The binder now binds their actual labels/20e4ff bytes independently, with no unchecked fallback. An initial test incorrectly expected an unchanged prefix TSX to forbid a mask optimization that adds no stack traffic; that expectation was removed, while actual invariant/counter/capture/observer negatives remain. A temporary synthetic proof wrapper lacked a newline before its virtual RTS; it was fixed before admission. None of these diagnostics justified weakening a production guard.

## Baselines and next work

All 356 fixed sources remain, with two changed complete-app images at equal loaded size; 354 images/350 host metrics are exact. Original 321-source history remains −6,662B /−124,590 host cycles; additive 35-source history is separate. All 117 archives, 103 module PRGs and 818 sidecars are exact. All 30 original profiles and four first-class static/stack paired examples are freshly emitted and byte/ASM/label/full-map identical to R253; their prior measured size/cycle/RAM/arena/HW/ZP data transfer by image identity, without new unchanged timing claims. R235/R240 and other prior regressions stay recorded.

Next, compare measured remaining address/row/column induction work with residual software-stack parameter/frame traffic, then implement the higher-value reusable family. The actual pixel-offset helper still executes once per pixel; current prefix spill and predicate-mask gains are already captured. Prefer substantial loop/recurrence or shared application proof coverage to extending padding or tiny tail templates. Goal remains active, main thread only; no git mutation or source/ABI narrowing.
