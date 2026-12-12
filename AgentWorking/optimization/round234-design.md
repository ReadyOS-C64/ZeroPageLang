# R234: existing pointer arithmetic in complete application regions

Following the user's priority of broader loop/recurrence work, lower software-stack overhead and safe complete-application optimization ranked by measured benefit for proof effort, this increment consumes the repeated wide-address setup in the original renderer. It reuses the direct-base/captured-register recipes already implemented in R47/R48, rather than adding a language feature or changing source examples. The pinned Oscar64/Prog8 techniques and earlier native evidence are recorded in [direct indexed bases](DIRECT_INDEX_BASES.md). The three original applications and all first-class ABI/arena benchmark sources remain unchanged.

## Implementation and safety

`pointer_add_forwarding.rewriteApplicationRegions` is a late consumer immediately before the existing R233 selector pass. The ordinary whole-image `rewrite`/`rewriteWithDirectBases` retain their opaque-assembly guard. The new consumer requires the original R228 whole-source observer/index query, original complete native containing-frame origins, full source624×2-byte enclosure plus preceding255-byte indexed dummy-read page, monotonic ordinary image and original source default-static/private ownership. Public/module/DLL/configured ABI/stack/placement/ZP policy/unknown code/HW/IRQ/banking/assembly cases retain fallback. No source/AST/type is narrowed, no array extent is assumed to be an index bound, and no global guard is relaxed.

The existing exact adjacent15-instruction setup copies an ordinary full source base to the owned FB/FC pointer, loads a complete ordinary index, stages its full word in `zeropage_ptr_value`, and computes the pointer. The shared10-instruction direct-base recipe loads the index, retains both scratch stores, and adds the disjoint original base directly. Both source words and the scratch object remain complete owned ordinary RAM words; the source objects cannot alias the scratch or ZP pair. The selected pointer pair must be uniquely owned, canonical, nonwrapping and identical to the actual numeric assembly alias. Ordinary captured-register forwarding remains available when a direct base's whole-word identity is unknown: it keeps all P/V writes and forwards only the exact captured AX. The unit corruption of a source index declaration therefore permits20B of that safe fallback, rather than52B of direct-base folding.

The consumer validates control explicitly after a size-only parse; size completeness alone is not control/observer proof. Every local branch/jump target is a unique internal named label. Source calls must be real named source functions, uniquely defined, and **all physical JSRs precede every edit**. No external interior entry/address or trap is allowed. The unchanged instruction widths before edits preserve each JSR PC/return bytes; saved bytes become unreachable tail padding outside the executable fallthrough. All following function entries, source frames/data and section maps stay exact. Internal branch operands legitimately relocate to the same named labels; the entire encoded prefix is therefore not byte-identical. All four actual JSR addresses and bytes are independently checked. Source/debug label names and counters stay unchanged.

At each packet endpoint AXYP/SP, full staged index word, final pointer and pending PHA value are identical, including native decimal-mode contexts. The direct recipe omits exactly two transient compiler-owned pointer base-preload writes; it does not remove source stores, scratch publications, final pointer stores or hardware events. The complete-source query excludes source ZP/HW observers, and no instruction/call/label can enter the matched packet. Ordinary readonly read order changes; no full bus journal or arbitrary private-ZP masking claim is made.

R234 runs before R233 introduces its compiler-owned selector table. Original source/native origins are checked with the unchanged R228 enclosure. The unchanged R233 table has a separate exact0..8 guard and readonly/dummy-read bound, disjoint from the changed address-setup region. Do not treat it as an original unbounded source origin, or globally weaken the original-origin proof.

## Actual application results

Four actual store sites in the original idiomatic `drawCell` qualify. Each old37-byte/15-instruction setup becomes24-byte/10-instruction code, using the shared existing emitter. The52 removed bytes become52 unreachable padding bytes. Two sites execute per pixel,162 per board, saving18cycles/setup and324 transient ZP writes/board. All final effective addresses, values and ordered screen/color writes stay exact.

| Measurement | R233 saved/current baseline | R234 | Change |
|---|---:|---:|---:|
|4608 actual idiomatic board draws, body cycles|182799857|169362929|−7.350623%|
|Each board draw, cycle delta|—|−2916|No tested regression|
|Complete idiomatic main to first GETIN entry|46230|43314|−6.307592%|
|Idiomatic PRG / loaded bytes|7677 / 7675|7677 / 7675|Same|
|Idiomatic loaded mutable storage|248|248|Same|
|Renderer additional hardware-stack peak|7|7|Same|

Board timing is physical entry through RTS, excluding12 external harness cycles. Complete startup executes the original Game initialization/render/callers without CPU/source substitution, excludes only external JSR6cycles, and is checked in32 binary raw-status contexts. Neither is a timing claim for every interactive application path.

The original by-value Board app stays byte-identical at7518B/260B loaded mutable storage and its prior46245cycle first-GETIN startup. Its native indexed full-frame/dummy enclosure overlaps this code region, so it conservatively declines. The source array/copy width alone is insufficient to drop that guard. Spreadsheet stays byte-identical35058B. All arena/frame capacity and ZP policies/reservations remain; fewer transient writes do not free ZP bytes or source storage. This increment is faster fixed-extent code, not an image or RAM reduction.

Historical original-source regional application series (older rows are retained evidence, not counted fresh):

| Idiomatic measurement | Before R228 | R228/R232 | R233 | R234 |
|---|---:|---:|---:|---:|
|4608 renderer body cycles|197529301|187030001|182799857|169362929|
|First-GETIN main cycles|49124|47148|46230|43314|

That is14.259339% fewer renderer cycles since the pre-R228 regional baseline, at the same7677B PRG. Keep R233's selector1 leaf+4/+3cycle regressions and full256-selector curves: those unchanged kernels are not re-counted as new R234 gains. No new competitor percentage is claimed; a refresh follows a substantial comparable bundle.

The four retained original matched ABI sources are freshly recompiled and measured with both compilers,2048cases total. All remain exact R233 controls: sums static1049B/685056cycles, stack1063B/714912; comparisons static637B/254294, stack693B/276184. Keep stack arena256B/full9,9,11B frames/high-water7B/loaded working2B/HW4/ZP6 and static sums loaded working29B/HW4/ZP2 separate. Shared closed arithmetic has distinct exits/caller lowering, so the cross-ABI gap is not pure calling overhead. All30 prior profiles7070freshcases are exact.

## Proof and gates

`build/opt-after/round234/binding-proof.json` binds both original complete CLI ASTs to the source archived in R233, the shared pre/post-regional/final test checkpoints, and both normal old/current CLI outputs. No copied optimizer pipeline or synthetic function is used. Original native origins independently resolve to original complete frames and avoid the entire changed code span. Four actual source/native packets independently bind exact assembled opcode/operand bytes, original full source base/index/scratch objects, final indirect store suffix and real caller JSRs. Every byte outside the one changed old code section and every original source frame/function entry/section map is exact. The unchanged R233 introduced table is separately guarded and bounded.

Native fast Peddle evidence:

- 2424832 explicitly isolated native packet pairs: two unique actual source recipes cover all65536basewords×9index edges and the inverse; all four physical sites cover16×16word edges×64binary/decimal raw flags. Complete original two-byte cells remain, no dereference or narrowed AST is manufactured. Independent binary wrapping pointer/index oracles, exact AXYP/SP, mapped actual packet-end PC, pending hardware byte, fullHWpage, P/V and remaining ordered writes. This input injection is an additional local proof, not the full-program source domain.
- 4608 actual original `drawBoard` entry pairs, executing all original nested source callers, plus32 actual complete main startup pairs. The tested outer drawBoard return and main GETIN endpoint match raw AXYP/PC/SP; hardware-page bytes, IO reads and remaining ordered source/HW/scratch/final-pointer writes also match.1503360 mapped packet entry/end cuts compare original full source base/index words, AXYP/SP/P/V and real pendingPHA bytes. Only exactly validated original base-preload instructions are omitted from the event relation;1503360 corresponding old transient writes are accounted. Every actual JSR/RTS ownPC/SP/return slot is checked. No per-case timing regressions.
- The independent original R224 renderer oracle freshly validates both full normal images,41472drawCell/373248pixel calls per phase,746496 ordered visible writes,2668032 physical parameter bytes, readonly original Board/cursor and7B HW peak. Its old per-case body timings exactly reproduce R233, independently matching the pair runner.

Total new paired native executions2429472. Do not call the accumulated packet cycles an application speedup, or double-count the two phases/cuts as independent source cases.

1564Zig tests/report gates, full host241pass/571compile-fail/9runtime-fail/109smoke,74section fixtures, original356-input corpus/350hostmetrics,103modulePRGs/818sidecars/117sourcearchives and the changed full application's normalIRQinteractive VICE23steps are recorded in the frozen round234 record/install evidence. One of356 images changes at the same size;355images/all350host timings exact. Original321 cumulative history remains−6526B/−121991cycles; renderer timing is a separate application series. Both original matched ABI source pairs remain in size/performance/memory analysis.

Five complete source application fallback variants cover public, HW/code/opaque observers and a real source JSR after the prospective edits. Three deliberately corrupt actual native recipe images must fail the independent packet relation/oracle. Seven native unit controls cover moved calls, external interior entries/addresses, P alias, arithmetic/high-write corruption and incomplete source word/direct-base fallback. The initial unit expectation incorrectly excluded that valid register-only fallback; it was corrected without weakening production checks. Initial QA prefix-byte equality was also too strong: internal branch operands relocate while widths/JSR PCs stay. A test-script cleanup temporarily omitted its result-list initialization; final evidence is regenerated. These diagnostics remain archived, never accepted or installed.

## Next highest-value increment

Take the measured by-value/other application admission gap when a compact native proof will repay it. Its compiler-generated copy/index paths may admit tighter per-origin index/dummy-read bounds, but prove their actual initialization/latch/range/all entries and actual address-width/layout first; declared array extent is not that proof. Reuse the new existing-recipe consumer without weakening the original global origin rule. In parallel priority, broaden real recurrence/induction/address reuse and relative-stack cases by expected dynamic savings, reuse, size/RAM effect and proof cost. Do not start a broad analysis-only census or unrelated source feature. Public/DLL/arena/ABI contracts and all original/prior/additive histories stay. Main thread only; no commits or remotes; goal active.
