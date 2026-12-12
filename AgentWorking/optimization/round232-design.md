# R232: shared closed affine sums in declared stack frames

The original affine source matcher and parity-factored closed arithmetic now
serve eligible declared stack functions. The unchanged additions pair remains
the benchmark; source types, statements, calling conventions and first-class
memory/ABI artifacts are untouched. This is optimizer coverage, with no new
language feature or flag.

## Source, native and layout certificate

`affine_reduction.rewriteStack` runs after existing late value/arena passes.
It accepts the original pure ungrouped byte-count/word-seed/index/total loop,
unit increment and immediate word return. Original repeated-index expressions
and complete loop-local word self-doubling chains use the same source matcher;
unsupported stack multiplication remains rejected. No narrowed static clone,
synthetic multiplication AST or chosen caller context is used.

Every candidate requires the established `private_stack_memory.prove` and
`canElideLiteralMathScratch` source image/arena/HW observer guards, the original
full frame planner and `stack_states.knownFrameOffsets`. Actual whole-native
`stack_pointer_proof` FP AND SP bounds at the real entry must agree exactly with
that source context and full frame size. Native initializers, high/low condition,
all two-byte operations/carry bridges, increment, failed exit and word return are
matched against actual source-owned slot widths/offsets. Every removed loop-local
label is audited for outside references. Unknown FP, joins, public/module/DLL,
placement, source arena/ZP/register/HW/code observers, ASM/IRQ/SED/native-control
cases keep their previous output. The initial direct-RMW recipe consumes only
already-proven fixed frames; relative/unknown frames keep their existing code.

The shared arithmetic receives a stack exit mode. Its nonzero exit restores the
original full index=count, high byte zero, Y=count (the matched word increment's
low result), X=0 and failed-header C=1/V=0 before the unchanged word return. Zero
trip preserves seed/index and incoming V/Y. Current stack bridges have no pending
spill; static-only final affine-term reconstruction/PHA/PLA is omitted. The
static recipe/output remains unchanged. Only state/index regain RAM availability;
original iteration-local term values are unavailable during the closed reduction,
not fabricated in RAM or as nonexistent iteration snapshots. All source words,
full frames, capacity/traps, entries/calls and root policies remain.

Twelve unique zero-byte global address equates let the shared symbolic +1 word
operands retain exact machine/layout parsing. They allocate no RAM. Equates stay
outside code sections; instruction/data emission outside the three helpers stays
exact after accounting for those independently bound aliases. No source label
counter changes. Per-kernel growth is bounded by128B against the actual old loop.
The aggregate proposal repeats the complete native control/trap/image/observer,
resident limit/separation and pointer proof; unsafe growth falls back to the
complete original image. No static admission guard was relaxed.

## Measured impact against installed R231

Same256 runtime inputs per original source/compiler, six real sum calls and
independent complete wrapping word oracles:

| Original source | PRG bytes R231 → R232 | Timed cycles R231 → R232 |
| --- | ---: | ---: |
| Additions, static | 1049 → 1049 | 685056 → 685056 |
| Additions, stack | 998 → 1063 | 17687296 → 714912 |
| Mixed comparisons, static | 637 → 637 | 254294 → 254294 |
| Mixed comparisons, stack | 693 → 693 | 276184 → 276184 |

Stack additions use95.9580% fewer cycles for65 additional PRG/loaded bytes.
Loaded RAM996→1061B; loaded working2B, declared arena256B, full9/9/11B frames,
observed write high-water7B, additional HW peak4B and distinct ZP6B all stay.
There are no full-benchmark grid regressions. Per-helper body timings at every
count0..255 also have no sampled regression, including0/1/2/3. The exact original
calls, source frame/param data and paired calling conventions remain measured.

| Count | sum3 body before → after | sum7 body before → after | sum256 body before → after |
| ---: | ---: | ---: | ---: |
| 0 | 65 → 55 | 65 → 55 | 65 → 55 |
| 1 | 201 → 185 | 273 → 228 | 261 → 167 |
| 2 | 337 → 186 | 481 → 229 | 457 → 168 |
| 3 | 473 → 238 | 689 → 281 | 653 → 220 |
| 127 | 17337 → 503 | 26481 → 546 | 24957 → 485 |
| 255 | 34745 → 556 | 53105 → 599 | 50045 → 538 |

Body timings are actual original-program helper entry through RTS, excluding
caller JSR; both calls and all sampled seed/status/SP contexts agree per count.
Full256-count JSON/CSV and selected table are retained under the frozen record.
These are kernel timings, not whole-application scores.

Current source-pair comparison: static1049B/685056cycles versus stack1063B/
714912cycles. Loaded1047/1061B, loaded working29/2B, separate software arena0/256B,
observed arena write high-water0/7B, HW4/4B, ZP2/6B. Both now use the shared closed
arithmetic, with different exits/caller lowering; the gap is still not a pure
parameter-call overhead measurement. Keep R226's original stack1214B/28914688cycle
baseline, R227/R2301178B/27344896cycle and R231998B/17687296cycle separately.
The current round grows65B against R231; older cumulative size savings are not
substitutes for that tradeoff. R230's unused2B static allocation remains visible.

All356 prior corpus images/350 host timing rows remain exact against R231.
Original321 history stays−6526B/−121991cycles. All30 profiles have7070 fresh Peddle
cases with exact images/metrics.103module/placement PRGs,818 sidecars and117
source archives remain unchanged. Complete Tic apps stay7677/7518B and
Spreadsheet35058B, exact images/assembly/labels/maps. No new application or
competitor gain is claimed.

## Verification

Final normal source-bound CLI `94a79105…`:1559 Zig/report tests, full host
(241 pass/571 compile-fail/9 runtime-fail/109 smoke),74 section round-trips and
2048 paired benchmark executions pass. Original frontend inventory checks full
source types/loops/expressions/all policies/six source call prefixes; independently
loaded saved/current full frame plans are identical. Real native aliases bind
actual source slots and FP. A numeric-label64tass round-trip independently checks
the alias values and exact ordinary CLI image bytes.

74240 complete original-program pairs execute445440 real helper calls per phase
and check2672640 physical parameter bytes per phase at entries AND returns.
Coverage: all65536word seeds at count1,16word edges at every byte count,
32binary status contexts over16word/ninecount edges and four hardware SP positions.
Independent iterative arithmetic, full index/total RAM/AX results, actual FP/SP/
capacity, twelve ordered output bytes, readonly inputs, caller stack and code/
write limits pass. Entire program and ALL helper entry/return raw AXYP/SP match.
Every actual JSR/RTS PC/SP/return byte and PHA/PLA payload is validated. Private
hardware/scratch contents may differ; no complete bus-journal equality is claimed.

Saved16699392 actual word term publications are checked against the original
index/doubling oracle. Current closed reductions have zero such iteration
publications by design. No old snapshots, source values, callee inputs or CPU
state are injected mid-execution. Complete per-count helper body curves show no
sampled regression. QA cycle pools are execution accounting, not benchmark
scores. These are binary proofs, not decimal/IRQ-timing Cartesian equivalence.

Eight actual source controls (Y, hardware page, source frame, FP ZP, code, public
export, full-word count, joined incoming FP) keep exactly the saved R231 image.
A wrong actual new word ADC operand, shifted full-word seed certificate, false
full source-frame size and false saved-word publication binding are rejected.
Unit controls also check malformed native condition/SP packets and bounded image
fallback. Five normal-IRQ VICE runs cover old/new stack sums, unchanged static sum/
comparison and full relative-recursive main:52 cases/10 steps.

The relative-recursive QA source/current image is byte-identical to R231's
verified image; its294912-pair changing-FP/raw-CPU witness is retained historical
evidence, not rerun/recounted as fresh R232 pairs. Current before/after assembly,
labels/maps match, and VICE rechecks complete main. Unknown FP is not silently
admitted to the new reduction.

Initial tests failed as expected. Zig enum conditional inference was corrected;
then byte-cost diagnosis found equates inside the code fragment made its size
unknown. Global zero-byte equates fix this without broadening the parser/layout
model. The first independent binder requested ordinary VICE labels, which omit
numeric constants; numeric-label mode provides the required alias proof. QA
logs/attempts remain; no compiler was promoted before complete verification.

## Next work by impact for effort

Return to a measured complete-application consumer, particularly pixelOffset/
drawCell word multiply/offset loops, using existing scalar/access facts and the
closed leaf/native-origin certificate. Reuse4608renderer/full-main/interactive
witnesses, preserve full words/real calls/ordered screen-color effects and fixed
layout where required. Choose actual native costs and a transformation before
extending analysis. Large application gaps remain despite the strong sum gains.

Relative stack recurrence lowering remains a concrete broader-coverage target;
it needs actual indirect RMW expansion and its own FP/ABI/observer proof. Do not
replace unknown frames with one selected caller context. Source param/arena/
public/module/DLL requirements and all prior-round regressions remain.

Frozen record: `optimization/round232-stack-affine.json`; promotion and fresh
installed CLI equivalence: `build/opt-after/round232/installation.json`. Main
thread only; no subagents or commits. Broad optimization goal stays active.
