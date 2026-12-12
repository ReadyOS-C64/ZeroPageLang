# R165: fixed stack accesses and dead Y setup

The original nested stack benchmark falls from 489 to 485 PRG bytes and
4,922,295 to 4,579,767 stepped cycles across its unchanged 225 primary calls:
6.96% fewer cycles. Branching stack saves one byte and 36,300 cycles (2.14%).
The pass specializes only private SP/FP indirect accesses with one proved
actual effective address across all reached contexts. All memory stores,
source frame layouts and demanded CPU values remain.

| Primary profile | R164 → R165 PRG bytes | Peddle cycles |
| --- | ---: | ---: |
| Static branch, 257 cases | 329 → 329 | 1,520,053 → 1,520,053 |
| Static leaf, 225 cases | 263 → 263 | 1,362,885 → 1,362,885 |
| Static nested, 225 cases | 377 → 377 | 3,030,741 → 3,030,741 |
| Stack branch, 257 cases | 353 → 352 | 1,696,613 → 1,660,313 |
| Stack leaf, 225 cases | 295 → 295 | 1,692,135 → 1,692,135 |
| Stack nested, 225 cases | 489 → 485 | 4,922,295 → 4,579,767 |

The separate default-entry matrix has the same stack gains. Its static rows
retain 268/221/333 bytes and 1,479,919/1,268,125/2,914,701 cycles. The matched
expression-chain pair retains 247/279 bytes and 1,127,045/1,424,135 cycles.
All fourteen profiles remain measured against the frozen prior compiler with
unchanged sources. The older arithmetic/reduction/copy calibration retains
308/629/495 bytes and 114,101/128,262/46,499 cycles across 626 calls. No new
competitor builds or source substitutions are part of this round.

Of 344 corpus images, twelve change in size or timing, nine shrink, and none
grows. The aggregate saving is fifty bytes and 2,142 cycles. One exception runs
129 cycles slower while shrinking 23 bytes: `stack_direct_word_compare.zp64`.
Independent instruction stepping reproduces 24,379 → 24,508 cycles and eight
assertions. It separates -18 ordinary cycles, -105 indexed base cycles and
-3 indexed page penalties from +255 branch page penalties. Branch base and
absolute JMP totals match. Moving code changes branch-page placement even
when every block shrinks; this tradeoff remains explicit in the saved report.
The original 321-source pre-R137 cohort is cumulatively down 3,287 bytes /
54,338 cycles. These heterogeneous sums do not represent one application's speedup.

Data sections, source/scratch slots, arena reservations, physical ZP claims and
hardware/software peaks match. Primary stack branch/leaf/nested retain
24/19/19 resident working bytes, six timed ZP bytes, 3/6/19 written arena bytes,
3/7/20 allocated software bytes and lifecycle hardware peaks 6/6/8. Each reserves
256 arena bytes at C800. Loaded RAM falls only by the PRG code saving.

## Proof and implementation

R163/R164's emitted-byte interpreter now accumulates effective-address bounds
at each raw indirect access. An address qualifies only when its minimum equals
its maximum over every actually reached call/loop context. Unknown pointer or
index, ambiguous caller offsets, unvisited code, unsupported effects and proof
budget exhaustion retain fallback. It starts with unknown state at actual main,
not a preferred caller or a frame-name assumption. Every rewrite re-proves its
own immutable assembly; raw-line certificates never survive an earlier edit.

The new pass accepts ordinary LDA/STA/ADC/SBC/AND/ORA/EOR/CMP operands inside the
proved private C000-D000 arena. It keeps the memory operation and its order,
replacing only its addressing mode. Public/module paths, source arena/code/ZP/
hardware observers, unknown aliases and malformed pointer bindings decline.
The whole-image audit still admits only the canonical runtime overflow packet.
No MMIO or externally observable dummy reads are removed.

Replacing `(zp),Y` with absolute costs one byte. Blocks end at every label,
scope/zone boundary and control transfer. Candidate blocks also delete only
literal LDY or INY/DEY setup whose Y/N/Z outputs are dead under the final CFG.
Every accepted block must be non-growing; rejecting a growing block restores
its indirect Y reads and requires rebuilding all demand queries. Labels,
control boundaries, every store and every non-code byte remain.

INY/DEY consume Y. Restoring a demanded increment can make an earlier LDY
necessary, so a one-shot removed-set test would be unsound. The pass restores
live candidates in reverse order to a fixed point. Later retained definitions
can kill earlier values; repeating catches newly exposed Y dependencies.
Tests explicitly cover flag-consuming branches, live return Y and rejection
of a successor block that restores an indirect Y read.

The first positive tests exposed an overly conservative forward restoration
order: it retained an earlier LDY before restoring the later demanded LDY that
killed it. Reverse order fixes that precision issue, while fixed-point iteration
retains safety. The initial and corrected logs remain. Two old backend tests
expected literal indirect parameter stores in final output. They now verify
that bridge at the actual pre-leaf checkpoint and check the planner-derived
absolute parameter address, calls and cleanup in final output. Their original
failure log remains; no behavior assertions were weakened.

## Verification

Final checks pass 1,137 Zig tests plus fourteen report tests, 229 language host
passes, 571 compile failures, nine runtime failures and 109 smoke cases. All 74
section-marker fixtures remain byte-neutral. All 103 module/placement PRGs and
818 module/disk sidecars remain identical.

The existing independent native Peddle comparator covers raw callee entry/RTS
A/X/Y/P/SP, typed parameters, ordered source-role writes, initialized locals,
returns, saved links, caller prefixes, restored pointers, ordinary RAM and
canaries. All final machine states match; finally dead frame bytes also have
zero differences. Counts are unchanged:

- Fourteen original benchmark profiles: 974,848 pairs.
- Six page/zero-page/arena placements: 417,792 pairs.
- Word expression wrappers in five FP/prefix contexts: 2,949,120 pairs.
- Live locals across calls: 327,680 pairs.
- Mixed static/active-stack caller contexts: 278,528 pairs.

Total: 4,947,968 native pairs. Twelve separate complete-program pairs cover
zero/one/255 iterations, exact fit and one-byte-short overflow with relocated
SP/FP and page-crossing arenas. The insufficient images remain unchanged.
One focused two-step VICE plan checks the original nested FFFF/FF recurrence
in the twenty-byte C8FD/E0 arena with normal interrupts.

Oscar64's register-data identity and agreement-only intersection inform the
actual-address certificate. Prog8's flag-sensitive store/load peepholes reinforce
that a dead address setup still needs a flag proof. R165 uses its own emitted
instruction interpreter and final CFG query; no upstream implementation was
copied. Local references remain Oscar64 `443e3232275d43e02928c5f39681ccf4186afeb8`
and Prog8 `f5981a9817b8c855ebb82478cee968001b3aa4cd`.

Alternating Debug subprocess measurements retain raw dispersion. Static examples
range -0.60% to -0.26%; spreadsheet/game controls are +0.34% / -1.04%; leaf and
expression stack controls -0.04% / -0.52%. Branching stack costs 69.255 → 80.889 ms
(+16.80%), nested stack 92.016 → 103.123 ms (+12.07%) and the ABI nested fixture
73.883 → 83.109 ms (+12.49%) from the additional analysis. These exclude 64tass,
are local wall-clock samples and are not target CPU timings or statistical
claims. Future pass sharing must retain immutable-input certificate validity.

Frozen compiler SHA-256:
`768fec652dc734861056581e619ba452107870a1d8102b87ad3160373cba0bca`.
Immutable snapshots, implementation patch, native/VICE/calibration/host-cost
and page-penalty evidence are `AgentWorking/optimization/round165-*`.
Raw compilers, commands, artifacts and logs remain `build/opt-after/round165/`.

Next inspect remaining nested SP/FP arithmetic packets. Proved constant pointer
updates can use immediate byte stores while retaining every pointer store and
all demanded A/C/N/Z/V. Require actual-context agreement and binary-mode flag
proofs; unknown/mixed callers retain the original arithmetic. The now-unused
canonical trap remains a separate helper-pruning opportunity.
