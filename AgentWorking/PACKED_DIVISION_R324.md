# R324 · Share one word between dividend and quotient

The [compiler](../src/codegen/tass64/restoring_step.zig) now packs a
private restoring division loop when it can also prove the complete
initialization. [R323](QUOTIENT_CARRY_R323.md) is the baseline.
The [measurements](optimization/round324-packed-division.json) include
case timings, resource use, hashes and verification results.

| Parameters | PRG bytes | Cycles before | Cycles after | Reduction | Working RAM | Peak hardware stack | Software stack written |
|---|---:|---:|---:|---:|---:|---:|---:|
| Static | 364 → 375 | 14,024,859 | 11,988,913 | 14.52% | 25 | 6 | 0 |
| Stack | 433 → 444 | 14,860,848 | 12,824,902 | 13.70% | 23 | 6 | 4 |

Each of 5,687 inputs per convention saves 358 cycles across two calls.
Both wrappers call a private static engine. The extra 11 loaded bytes
buy a reduction of 179 cycles per division. Scratch, frame allocation,
zero-page usage and peak stack stay fixed. The remaining 5,712 timed
cases tie. Across all 26 profiles the sum drops from 62,252,003 to
58,180,111 cycles and grows from 10,304 to 10,326 PRG bytes. This
weights each input equally and adds the sizes of separate programs.

## Selection and verification

[Oscar64's word division](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/include/crt.c#L576-L602)
inserts the preceding decision bit while shifting out the next input
bit. ZeroPage keeps its compare-first subtraction and the high remainder
in X. The first carry is zero. DEY, BNE and CLV preserve each subsequent
decision. One final rotate incorporates the last decision.

The original counter runs ten times with decimal mode set. Store the
six unused dividend bits in their final positions before the loop.
Only the ten significant bits enter the packed word. Moving the split
to entry reduces the cost compared with the R323 exit-split experiment
(+22 bytes, 162 cycles saved per input). Reading the packed high byte
separately each iteration saved 194 cycles for eight extra bytes. The
[final probe](optimization/round324-split-probe.py) and compiler produce
[identical images](optimization/round324-split-trial.json).

Require an exact function entry sequence, typed, disjoint ordinary
RAM objects, a private program and closed control flow. Check final
addresses, branch spans and pages. Retry the previous schedule when
packing fails. Keep the original reload path for an unknown incoming X.

The [Peddle replay](../scripts/verify_restoring_step.py) checks the
packed word, deferred carry and remainder at loop boundaries. Both
machines must return with equal CPU state and all mapped data equal.
It covers 23,260 pairs and 604,760 iterations including decimal grids
and varied flags and stack positions. All 50 deliberately damaged
images are rejected. R323 replays with the changed checker. The
independent static replay covers 147,834 pairs.

## Same-algorithm comparison

The [protocol](RESTORING_STEP_R314.md#same-algorithm-comparison)
counts full PRGs and times just the benchmark. The paired comparisons
apply to this division workload only.

| Compiler | PRG bytes | Peddle cycles | Timed zero-page bytes | Peak hardware stack |
|---|---:|---:|---:|---:|
| ZeroPage static | 375 | 11,988,913 | 2 | 6 |
| ZeroPage stack | 444 | 12,824,902 | 4 | 6 |
| Oscar64 -O3 | 325 | 12,913,291 | 11 | 4 |
| Oscar64 -Os | 279 | 13,441,234 | 10 | 6 |
| Prog8 | 472 | 27,223,115 | 10 | 8 |
| Prog8 no_sysinit | 399 | 27,223,115 | 10 | 8 |

Static and stack take 7.16% and 0.68% fewer cycles than Oscar64 -O3.
They use 50 and 119 extra bytes. The gaps to -Os are 96 and 165 bytes.
No gain is attributed to Spreadsheet or any other complete application.

The 362 host images, 853 module sidecars and 552 production controls
are unchanged. Across 319 matched pre-R137 inputs the compiler still
saves 10,267 bytes and 136,532 cycles. All 45 installed images match.
The 46 Python tests, optimization reports, 96 demos, 74 section checks,
two Spreadsheet builds and 234 normal IRQ VICE cases over 52 steps pass.
All 1,817 Zig tests pass.
