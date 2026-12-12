# R246: coalesce private word-high publications

Accepted R245 normal compiler `a0154858…` is the baseline. Candidate `4a93dc6e…` is the checked ReleaseSafe normal compiler; project build defaults and source artifacts are unchanged. The original by-value and idiomatic Tic-Tac-Toe sources, imports, options, types, full words, parameters, Board layouts and calls stay intact. No language feature, source rewrite, compiler flag, ABI change or new permanent benchmark.

## Transformation and proof

A new late consumer selects a private scalar helper returning a `u16` local initialized from a full `u16` parameter. Its original source contains only scalar expressions, assignments to that local, conditionals and returns of that local. The complete actual native leaf must contain only owned scalar accesses, PHA/PLA and independently certified immutable selector lookup loads. Calls, opaque effects, hidden memory accesses, external local references, address escapes, observers and unsupported configuration decline. Existing complete-source/native control, physical storage/origin and lookup admission remain authoritative.

The prefix before the lookup is a forward CFG. The pass rejects any high-byte read, callback, exit, unknown access, backedge, bypass entry or suffix reentry. A meet across EVERY predecessor proves the old private high byte equals X at the merge: an exact absolute STX establishes it and any X write kills it. The merge postdominates the removed stores, before any selector guard exit or X clobber. Three STX stores become one STX after all incoming labels and immediately before the original lookup note/guard. STX changes no register or flag. Every other instruction, source note and ordered label remains. Branch spans may not grow. Source/native lookup and region certificates are rebuilt after the edit.

Six bytes become post-code tail padding, preserving subsequent source entries, frames, tables, real JSR PCs and full normalized maps. This increment does not reclaim loaded bytes or mutable memory. Production selection uses structural source/native facts, without helper names, selector thresholds or benchmark constants.

## Observation contract

These are non-idempotent intermediate writes: a private high byte can go 1→0→1 in the old helper and directly 1→1 after coalescing. Requiring equal value-changing write streams would reject a valid optimization. The old checker rejection is retained in `adverse/old-value-change-contract.log`.

The new independently bound native plan selects exactly ONE actual private LOCAL high byte, at 5817/5972, derived from the full `u16`/2-byte source frame slot. It selects no formal. A freshly built pinned-Peddle checker records the ordered address/value of EVERY actual emulated read of that byte, including dummy reads, and requires equality. It counts all removed writes and value changes honestly. Source entry/RTS raw AXYP/SP, every full actual typed parameter byte, all real calls and own PC+2/SP/return payloads, all other ordered ordinary/HW writes, raw hardware page, complete final data and independent renderer oracle remain equal. No CPU, memory-read result or source value is substituted. The production no-read/escape/callback proof is necessary in addition to sampled read equality.

Fault controls remove the publication or use the wrong register; both fail. Additional explicit observer stress inserts the SAME real LDA high at the formerly unobserved prefix cut in BOTH images, compensates existing tail fill and retains all real function/data/frame entries. The next original LDA overwrites its A/NZ, so CPU, parameters, calls, other writes, raw HW and final data still match. Actual intermediate read values differ: the new read journal rejects it. These stress images never provide original CLI timing evidence. Unit tests also reject an early read, clobber, callback, forced byte width, bypass/reentry, external reference and public/HW/code observer.

## Fresh measurements against accepted R245

| Complete original program | 4,608 board draws, cycles | Saved per board | Startup to first GETIN | PRG / working RAM |
| --- | ---: | ---: | ---: | ---: |
| By-value Board Tic | 144,234,954 → 142,741,962 (1.0351% fewer) | 324 | 38,606 → 38,282 | 7,518 B / 260 B, unchanged |
| Idiomatic Tic | 144,858,614 → 143,365,622 (1.0307% fewer) | 324 | 38,586 → 38,262 | 7,677 B / 248 B, unchanged |

Every renderer case improves. Labeled 54 existing legal-value/cursor samples improve 1,675,314→1,657,818 and 1,684,872→1,667,376 cycles; these are subsets, not extra tests or all legal boards. GETIN-stub key replays improve 30,182,352→29,936,436 and 30,162,903→29,916,987 cycles, explicitly deterministic harness timing, not elapsed C64 gameplay. Combined 741,347 helper/control kernels per app improve 66,116,743→62,745,735 and 66,211,423→62,840,415 cycles. There are no regressions in the current 1,492,518 pairs, including full word inputs, all byte selectors and 64 incoming flag contexts. All historical R235/R240 short-case regressions and rejected R241 prototype stay recorded.

Per phase: 7,104,448 source boundaries, 21,219,456 full typed parameter bytes, 3,558,258 real JSRs and 7,116,516 checked actual return bytes. All 31 source functions are observed per app across modes. Selected private writes 5,209,808→2,649,666; value changes 1,362,894→786,210; all 1,417,358 actual read events match in order/value. Raw hardware differences are ZERO; actual JSR PCs do not move. Renderer HW peak remains 7, startup 11, key replays 16, kernels 3. Arena, ZP, full frames, capacities, reservations and working memory stay. Explicit tail fills increase 422→428 / 471→477 B, prior 45 B interior NOP padding retained. Spreadsheet 35,058 B stays exact.

All 34 fresh static/stack profile and four paired-example emissions match accepted PRG/asm/labels/full maps. Accepted 7,070 profile and 2,048 paired timing cases are reused by exact image identity, with ZERO fresh timing claims. The matched affine static/stack pair remains 1,049/1,023 B and 685,056/702,112 cycles; comparison pair 637/669 B and 254,294/268,504 cycles. Complete declared ABI/arena artifacts remain. The 356-input corpus changes only the two same-size Tic images; 354 PRGs and all 350 fresh host timings stay exact. Original 321-input history remains −6,654 B / −124,290 host cycles; 35 additive inputs remain separate. All 117 source archives, 103 module PRGs and 818 sidecars remain exact.

## Validation and continuation

1,613 ReleaseSafe unit/report tests, six targeted Debug tests, full host 241 language pass / 571 compile-fail / 9 runtime-fail / 109 smoke, 74 section fixtures and one settled two-app normal-IRQ/KERNAL interactive VICE batch (46 steps) pass. The isolated checked host runner completes in 24.83 s. Unit log reports 4G execution / 2G compiler peak RSS; this different test set is not a controlled memory comparison to R245. Initial formatter and assertion-whitespace failures remain in logs; production guard was not weakened. Frozen source/build/native/control/history evidence and 15 installed emissions bind the accepted result.

Next prioritize larger recurrence/loop savings, residual stack overhead, and reusable complete-application applicability by measured benefit versus proof/maintenance cost. The fixed-extent strategy continues to trade actual size savings for simple layout/ABI proof; later compaction needs phase-specific source/data/return-address correspondence, not credit for removed live bytes alone. No competitor parity or whole-game speedup claim. Main thread only; optimization goal active.
