# R231: direct word operands in software-stack expressions

The stack emitter now consumes a typed private word RHS directly after computing
a compound left expression. Word `+=` can likewise consume its destination
without first staging the computed RHS through compiler scratch. Both changes
reuse the existing low/high direct-word arithmetic emitter and source-slot
selector. There is no new language feature, convention, flag, narrowed value
or source rewrite.

## Implementation and safety

`frame_layout.selectDirectMathRhs` extracts the established exact numeric-slot
kind/type/size/bounds checks from `selectDirectMath`. The old selector still
requires its original named left slot. The new expression path requires a full
numeric word RHS slot; literals retain existing literal lowering, and byte,
character, cast or effectful right expressions keep their general path.
The left expression uses the same full A/X evaluator as before, including real
calls. Left-before-right evaluation remains; a source word is read only after
that evaluation, never delayed across an additional call or replaced by a
compiler scratch value.

The `+=` path retains original RHS-before-destination evaluation. With the RHS
already in A/X it uses commutative low/high ADCs against the actual destination.
No subtraction-assignment reversal is introduced. Ordinary expression addition
and subtraction retain their operand order. The established direct-word result
emitter is shared by old/new paths: A/X, carry, overflow and low-result N/Z are
produced by the same operations. Absolute operands keep the low result in Y;
relative operands retain the established low-byte scratch store/load and actual
FP addressing. The implementation adds no source-structure labels/counters.

New paths require `canElideLiteralMathScratch` through the existing emitter
cache: private stack layout, complete movable-image and hardware-page observer
exclusion. Public exports, modules/DLLs, placements, source frame/ZP/CPU/stack/code
observers and unknown aliases retain their old output. Every source slot, frame
size, arena capacity and overflow/link/call convention stays. Scratch reservation
is deliberately retained: children may need it, relative FP needs a low-result
byte, and changing frame sizes can invalidate existing known-frame contexts.
No constant recursive FP is inferred.

## Original benchmark results against R230

All four retained static/stack examples use their unchanged first-class source
policies/arenas and identical256-case inputs per source/compiler:

| Source | PRG bytes R230 → R231 | Timed cycles R230 → R231 |
| --- | ---: | ---: |
| Additions, static | 1049 → 1049 | 685056 → 685056 |
| Additions, stack | 1178 → 998 | 27344896 → 17687296 |
| Mixed comparisons, static | 637 → 637 | 254294 → 254294 |
| Mixed comparisons, stack | 693 → 693 | 276184 → 276184 |

Stack additions use35.3177% fewer cycles and180 fewer PRG/loaded bytes, with no
current-grid regressions. Loaded RAM1176→996B; loaded working storage2B stays.
The256B declared arena stays, as do full9/9/11B function frames. Observed arena
write high-water11→7B and additional hardware-stack peak6→4B. Distinct ZP6B stays.
The existing private-arena pass can now forward all nine full-word temporary
assignments through A/X and remove unread stores. The source temporary remains
u16/2B in the frame; the compiler does not pretend stale RAM holds its value.
Both register bytes are independently verified at every publication.

R226's separate original executable stack baseline remains1214B/28914688cycles;
R227/R230's1178B/27344896cycles also remains. R225's stack assembly failure is not
a timing baseline. Static reductions and stack arithmetic now differ, so the
static/stack gap is not pure parameter-call overhead. R229/R230 static gains
remain prior history, with R230's2B unused static allocation still recorded.

One of356 prior corpus inputs, `stack_expression_values.zp64`, improves
1421→1405B/1988→1958cycles;355 PRGs and349 other host timing rows are exact.
Corpus net−16B/−30cycles. Original321 history stays−6526B/−121991cycles; this
fixture belongs to the later additive series. All30 existing call profiles have
7070 fresh Peddle cases with exact images/metrics.103module/placement PRGs,
818 sidecars and117 source archives remain unchanged. Both complete Tic apps
remain7677/7518B and Spreadsheet35058B, exact images/assembly/labels/maps. No new
application or competitor gain is claimed.

## Verification

Final ordinary source-bound compiler `6578212a…`:1555 Zig/report tests, full host
(241 pass/571 compile-fail/9 runtime-fail/109 smoke),74 section round-trips,
2048 matched benchmark executions, source/native and normal-IRQ VICE checks pass.
The initial ordinary compiler `5d806591…` and its logs are retained. One old test
required the very word pushes now eliminated; it now checks the direct simple
RHS and preserves explicit compound-RHS/byte staging and full scratch-size
assertions. Updating that test changed compiler identity, so final ordinary
verification was refreshed. No production weakening was needed.

The original CLI frontend inventory checks both entire first-class ABI sources,
full parameters/locals/expressions/policies and six source call prefixes. Saved
and current frame planners independently produce identical full slot layouts.
The native binding proves all instructions/data outside the three changed
helpers exact, including every caller parameter/FP/SP/capacity prefix. Nine
current word-publication PCs are independently resolved using zero-byte assembler
labels; reassembled bytes exactly equal the actual normal CLI PRG.

74240 complete original stack-program pairs cover every65536word seed at count1,
16word edges at every byte count,32binary status contexts over word/count edges
and four hardware SP positions. Each phase executes445440 real helper calls and
checks2672640 physical parameter bytes at entries AND returns. Independent
iterative wrapping arithmetic, full source index/total and AX results, twelve
ordered output bytes, readonly inputs, caller stack, code/write bounds and
actual frame/capacity state pass. Complete program and ALL helper entry/return
raw AXYP/SP match. Old full-word term stores and16699392 current A/X word
publications match the independent original index/doubling oracle. Only private
compiler memory/stack traffic differs; no fake RAM values or mid-run CPU/input
substitution are used. Every real own JSR/RTS PC/SP/return byte and PHA/PLA payload
is checked. Whole-program QA HW peak8→6 includes extra main/harness depth; the
benchmark's separately measured additional peak is6→4.

A separate full-value recursive QA source exercises relative FP, real recursive
calls, both add/sub and compound accumulation. Original full u16 a/b, u8 depth,
u16 total and15B frame stay; actual recursive child frames retain their two-byte
saved parent link, while the original private static root bridge already elides
its unread link.294912 program pairs cover all65536 values in each word input
through a permutation at depths0..3, plus an independent16×16word-edge Cartesian
grid×four depths×32binary statuses/four safe HW SP positions.1474560 real
recursive calls/phase and14745600 physical parameter bytes/phase are checked at
entries AND returns, with actual changing FP, parent links, capacity, independent
iterative result, complete-program/ALL recursive boundary raw CPU equality,
ordered outputs and every physical call/stack payload. Full recursive QA HW peak
14→12 is execution accounting, not a headline workload score.

Together:369152 full native pairs,1920000 real helper calls per phase,
17418240 physical parameter bytes per phase, plus the logical word publications.
No complete hardware bus-journal or raw private-frame equality is claimed;
private traffic intentionally changes. These are binary-mode proofs, not decimal
or IRQ-timing Cartesian equivalence.

Six actual source controls (Y, hardware page, source arena, FP ZP, movable code,
public export) retain exactly the saved R230 PRG. A wrong actual new direct ADC
operand, shifted full-word seed certificate, false source-frame size and false
word register-publication binding are all rejected by the native harness.
Five normal-IRQ VICE runs cover old/new stack sums, unchanged static sum and
comparison, plus full recursive relative-FP main:52 cases/10 steps. Complete
application interactive checks remain R228 evidence plus fresh exact images.

QA attempts exposed existing compact `out.*=` lowering rejection; conventional
formatter spelling `out.* =` is used in the QA source and accepted unchanged by
both compilers. Keep that parser/lowering gap for separate work. The native QA
initially assumed a saved link at the static root; actual caller inspection
showed prior root-link elision, so checks now distinguish that exact source root
from retained recursive child links. Normal versus VICE label-output formatting
was also corrected. All attempts/logs remain; none altered production semantics.

## Next work by impact for effort

The original stack loop still executes every recurrence iteration despite its
much smaller packets. Connect the existing affine source shapes/closed recipe to
a complete source/native stack certificate: reuse actual known-frame contexts
where already proven, retain full frame/arena/trap/call/parameter contracts,
restore source index/total and explicitly describe unavailable intermediates.
Unknown FP must use real relative accesses or decline until that proof exists;
never infer one caller's FP for a retained source root. Bound aggregate growth,
code/data visibility and source literal access, preserve guards and all prior
short-trip regressions, and measure both source calling conventions again.

Retain complete-application offset/address loops as the next broader application
consumer: the4608 renderer/full-main/interactive witnesses already exist. Large
application gaps remain. Prefer measured transformation to more unconsumed
analysis; no new features, flags, subagents or commits.

Frozen record: `optimization/round231-stack-word-operands.json`; exact promotion
and fresh installed CLI emissions: `build/opt-after/round231/installation.json`.
