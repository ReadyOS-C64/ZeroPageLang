# R289 · Share display prefixes and unroll screen clearing

Compared with [R288](DISPLAY_RUNS_R288.md) at `4a23f79`, the seven
existing demos below use 156 fewer PRG bytes (3.87%) and run in 3,054
fewer Peddle cycles (6.01%). Every row improves on both measures.
Numbers cover one invocation of each program, including screen clear.
The small demos spend most of their time clearing the screen.

| Demo | PRG bytes | Host cycles | Static and scratch bytes | Clear iterations per branch |
|---|---:|---:|---:|---:|
| Flow | 453 → 403 | 7,088 → 6,468 | 4 → 4 | 4 |
| Functions | 613 → 530 | 7,062 → 6,668 | 11 → 11 | 2 |
| Types | 1,005 → 1,001 | 8,180 → 7,757 | 12 → 12 | 2 |
| Struct fields | 439 → 438 | 7,025 → 6,625 | 8 → 8 | 2 |
| Source module import | 494 → 490 | 7,044 → 6,647 | 8 → 8 | 2 |
| Loop control | 573 → 564 | 7,400 → 6,980 | 5 → 5 | 2 |
| Assignment math | 450 → 445 | 6,997 → 6,597 | 8 → 7 | 2 |
| Total | 4,027 → 3,871 | 50,796 → 47,742 | 56 → 55 | |

Against R287, the same programs save 488 of 4,359 bytes (11.20%) and
3,313 of 51,055 cycles (6.49%). Six programs still pay the one-byte
scratch cost introduced in R288. The hardware stack peak stays at two
bytes below main entry. Zero-page use is unchanged.

## How the compiler pays for unrolling

Oscar64 [looks for equivalent code in both successors](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L34717-L34777)
and checks entry counts, live registers and whether the sequence can
move. ZeroPage moves identical initial display writes ahead of a
private RAM load, immediate comparison and branch. Each arm must
replace A and N/Z. No other control transfer may enter either arm.
The load cannot observe the private save or the display. Calls and
the order of ordinary and display writes are preserved.

The pass follows [Prog8's index reload checks](https://github.com/irmen/prog8/blob/e3e7ab57a03561d92c0123267afaf3eb4fe2b941/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L467-L492)
by stopping at intervening definitions, labels and unknown calls.
A straight-line leaf that preserves X can carry the result of clearScreen
to another run. With X known zero, INX and DEX replace a save, constant
load and restore. A previous immediate X value can also be reloaded.
The final color may come from X if the next instruction replaces A
and N/Z. For indexed output the pass keeps the RAM spill and loads
the index directly into X when the next load kills N/Z. Unreachable
return padding and jumps to the next label can also be removed.

Oscar64 [bounds loop duplication by trip count and body cost](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L22814-L22897).
For the exact 256-iteration runtime loop, the compiler tries four
copies, two copies, then one. Each extra copy costs 13 bytes. X wraps
after the same final INX. This saves 576 or 384 cycles by executing
fewer taken branches. Retain all 1,024 stores, including the overlapping
last two ranges. A candidate must beat the R288 image size including
alignment and scratch and introduce no new branch page penalty. The
two-copy fixture starts its loop at $08cf. Four copies would put its
branch on the next page.

## Validation and limits

The [record](optimization/round289-display-compaction.json) includes
individual program hashes, cycle totals, memory, control workloads,
historical baselines and VICE manifests. The two stress fixtures are
excluded from the table. The [prefix fixture](../tests/fixtures/optimization/display_shared_prefix.zp64)
executes both outcomes and drops from 342 to 238 bytes with 384 fewer
cycles. The shared-tail fixture stays byte-identical at 205 bytes.

[Full-image replay](../docs/testing.md#replaying-r289-display-compaction)
compares 2,880 Peddle runs per compiler, 2,892,160 ordered writes and
20,160 calls per side. All 16 damaged images were rejected. The installed
executable reproduced 54 image, assembly, label and normalized map sets.
VICE passed 27 steps across the seven changed programs.

Of 362 host images, 356 are timed and seven changed. No regressions
were observed. All 853 module sidecars match. Across the 319 sources
also matching the saved R137 baseline, the cumulative development
delta is −7,571 bytes and −133,845 cycles. Keep R274 provisional.
The 41 benchmark images, including both games and the spreadsheet,
are identical. All eight static and stack pairs match their prior
per-input timings across 14,708 inputs. The direct image restrictions
from R288 remain in force. The proposed indirect layout for the games
still needs a proof of the move count bound.

ReleaseSafe passed 1,757 compiler and 15 runner tests. The host suite
passed 247 language cases, 571 expected compile failures, nine expected
runtime failures and 109 smoke cases. All 96 small demos, 74 section
fixtures, 46 Python tests and five optimization report steps passed.
The D64 and D81 spreadsheet images built with test fixtures.
