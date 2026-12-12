# R230: original self-doubling temporaries in affine reductions

The existing affine reduction pass now recognizes an original loop-local word
initialized from the index and assigned `term = term + term` one through fifteen
successive times, followed by the accumulation of `term + literal`. It reuses
R225/R229 running-term and parity-factored closed recipes. There is no synthetic
multiplication AST, source rewrite, new source feature, flag or calling convention.

## Admission and retained interfaces

The full original byte-count/word-seed/index/total requirements remain. The
function must return the total immediately after the loop; the loop must contain
exactly the word temporary declaration, its complete self-doubling chain, the
accumulation and a unit index increment. The temporary is mutable, full u16,
initialized from the actual index, and distinct from every source parameter or
other state cell. Its lifetime is confined to that iteration; there are no side
uses, escapes or effects. Casts, non-doubling operands, other state updates and
longer statement sequences decline. Full-word counts remain outside this proof.

The native matcher checks actual index loads, the full temporary allocation and
its owner/disjointness, both initialization stores, every complete low/high
addition/carry/PHA/PLA/store packet, and the original final load/bias/accumulation.
Only an optional redundant low load is permitted where A is already the exact
stored low byte. All existing CFG isolation, source-image/alias/control/observer,
static-root and aggregate image separation/visibility/declared-limit proofs
remain. The closed growth budget and original running-term fallback are shared.
New temporary forms trigger the same physical CPU/HW source-observer rejection
as R229, even without an explicit static policy.

The original source word and its type remain in the AST. Source parameters,
index/total cells, real calls/entries and declared ABI roots stay. No intermediate
value is promised in physical RAM during the closed replacement: only the
existing index/total availability marker restores those values at the exit.
The temporary's lexical lifetime ends within the replaced loop body. Its full
unused two-byte declaration remains in this round's output; the older downstream
private-store pass had reclaimed it after forwarding the original stores. This
is an explicit2B working-storage regression, not a source-width reduction or a
fabricated final value. Reclaiming this unused declaration is lower priority than
removing the measured stack loop traffic.

## Same-source measurements against R229

256 identical runtime inputs per original source/compiler, full wrapping word
values, independent iterative numeric oracle and six actual sum calls:

| Source | PRG bytes R229 → R230 | Timed cycles R229 → R230 |
| --- | ---: | ---: |
| Additions, static | 1037 → 1049 | 6228096 → 685056 |
| Additions, stack | 1178 → 1178 | 27344896 → 27344896 |
| Mixed comparisons, static | 637 → 637 | 254294 → 254294 |
| Mixed comparisons, stack | 693 → 693 | 276184 → 276184 |

Static additions use89.0006% fewer cycles, with no current-grid regressions.
PRG/loaded RAM grow12B: loaded1035→1047B, named working27→29B. Distinct ZP2B and
additional hardware-stack peak4B stay. Stack retains its256B arena capacity,
11B observed write high-water,2B loaded working,6B HW peak and6 distinct ZP bytes;
the comparison sibling's arena high-water remains4B. Calling conventions and
original source inputs/outputs remain identical. This gap includes different
loop transformations and is not a measurement of parameter-calling overhead.

Against the unchanged additions source first retained in R226/R228, the separate
cumulative series is920→1049B/15644288→685056cycles (95.62% fewer cycles), with
working27→29B. Keep R229's16 count-one regressions against R228 as prior-round
history; R230 has no new grid regression. Do not replace the older baseline.

All356 corpus images/350 host timing rows,30 existing ABI profiles with7070 fresh
Peddle cases,103module/placement PRGs,818 sidecars and117 archived source files
remain exact against R229. Complete Tic applications stay7677/7518B and
Spreadsheet35058B, exact images/assembly/labels/maps. Original321 history stays
−6526B/−121991cycles. R228 renderer/startup improvements are prior application
history, not new R230 gains.

## Behavior and ABI evidence

1552 Zig/report tests, full host (241 pass/571 compile-fail/9 runtime-fail/
109 smoke),74 section round-trips and2048 matched benchmark executions pass.
The ordinary source-bound CLI compiler is `32870d84…`.

Independent original frontend inventory verifies full source types, all policies,
exact eight self-doublings, volatile ports and six unchanged caller prefixes.
The native binding retains every instruction/data byte of assembly outside the
third loop and its accounted unused word declaration; all prior allocation
identities/sizes stay. The original two optimized loops remain exact.

74240 actual original-program pairs cover every65536word seed at count1,
16word edges at every byte count,32 binary status contexts over word/count edges,
and four rotating hardware SP positions. Each phase executes445440 real helper
calls and checks2672640 physical parameter bytes at entries AND returns. All
retained data/ZP/output values, complete-program raw CPU, every helper entry CPU
and the first two unchanged helpers' return CPU agree. Changed third-helper
return Y differs147424 times and is caller-clobbered; all other bits agree.
The stricter initial raw-Y failure is retained. ALL ordered hardware events and
the full hardware page agree after independently verifying actual JSR/RTS
return PC/SP/byte values and representing only own return bytes by source call
ordinal/byte. PHA/PLA payloads, caller stack, twelve ordered output stores,
readonly inputs, code and write bounds remain checked. No mid-execution source,
input, parameter or register substitution occurs.

Three additional source behavior controls replace exactly eight self-doublings
with1/3/15 and retain all other original types/policies/ports/calls. Each has the
same74240-pair native proof and independent slopes2/8/32768; these are QA controls,
not rewritten headline performance examples. Together the four groups execute
296960 program pairs/1781760 real helper calls per phase and10690560 physical
parameter bytes per phase. Large QA cycle pools are not representative scores.
These are binary-mode proofs, not decimal-mode or IRQ-timing equivalence.

Seven source controls (Y observer, HW-page observer, public export, word count,
nonunit step, temporary escape and non-doubling operand) retain exact R229 images.
A changed actual new reduction ADC#255→254 is rejected by the full-source native
harness. Four normal-IRQ VICE runs cover old/new original static additions,
current stack additions and both-order comparison:43 cases/eight steps.
Unchanged full applications retain their R228 interactive proof and fresh exact
image controls; no new whole-application or competitor speedup is claimed.

Initial QA inventory assertions omitted `name_owned`; binding initially exposed
the accounted old allocation-elision comments. These harness assumptions were
corrected; their failure logs remain. No production workaround was needed.

## Next measured target

The actual stack `sum3` already has known-frame absolute accesses, but its
left-associated repeated word addition still pushes A/X, loads/stages the simple
right local through a temporary, then pops A/X. Extend the existing typed direct
operand planner/emitter where its real frame/observer proof permits. Preserve
full slots/arena capacity/traps and actual FP/call contracts; do not infer a
fixed FP from one caller or weaken source HW/register guards. Then extend useful
recurrence recipes to declared stack frames and return to measured application
offset/address loops with the established renderer and full-main witnesses.

Frozen record: `optimization/round230-self-doubling-affine.json`.
`build/opt-after/round230/installation.json` records promotion and fresh installed
CLI equivalence. Main thread only; no commits. The broad optimization goal stays
active.
