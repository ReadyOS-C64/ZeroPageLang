# R316 • Keep the high remainder in X

[Timing, footprint and proof record](optimization/round316-register-remainder.json)
uses [R315](EXIT_STORES_R315.md) at `2d5052b` as the baseline.
Both parameter wrappers call the same private static engine twice
per case. There are 5,687 runtime inputs in each build.

| Wrapper | PRG bytes | Benchmark cycles | Fewer cycles | Hardware stack peak | Working RAM | Software write high water |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Static | 382 → 369 | 20,027,209 → 15,260,477 | 23.80% | 8 → 6 | 25 | 0 |
| Stack | 451 → 438 | 20,863,198 → 16,096,466 | 22.85% | 8 → 6 | 23 | 4 |

All 11,374 division measurements saved 820 to 944 cycles. The
other 5,712 timings in the 26-profile grid stayed unchanged. Across
R311 to R316 the static division build saved 61.94% of cycles and
19.96% of PRG bytes. The stack build saved 60.80% and 20.80%.
The reservation for the software stack remains unchanged.

## Selection and safety

The [selector](../src/codegen/tass64/restoring_step.zig) keeps the
high remainder in X across the loop. A memory rotate of the low byte
feeds the high byte through carry. TXA preserves that carry. TAX keeps
the updated high byte available for comparison, subtraction and the
next iteration. STX publishes it once at exit. The high remainder
still occupies a byte of its original frame. The two temporary pushes
and their matching pulls disappear. The call graph, frames and return
registers stay intact.

The low rotate makes two bus writes on an NMOS 6510. The ownership
checks admit disjoint private RAM only. The exact loop has no
intervening call, label entry or reader of the stale high byte.
Both layouts go through the existing code and hardware-stack observer
checks. Accesses to either end of page one reject the change. TSX
alone observes the stack pointer, which is identical across the
rewrite at every external entry and exit. The eliminated spills
change free hardware stack memory. All active returns must retain
their own addresses even across SP wraparound.

## Matched comparison

The [same algorithm and timing protocol](RESTORING_STEP_R314.md#same-algorithm-comparison)
use complete loadable images and time benchmark entry through return.
The hardware peak counts additional bytes below the entry SP.
Startup and teardown are separate from timed cycles.

| Compiler | PRG bytes | Cycles | Timed zero-page bytes | Hardware stack peak |
| --- | ---: | ---: | ---: | ---: |
| Oscar64 1.32.273 -Os | 279 | 13,441,234 | 10 | 6 |
| Oscar64 1.32.273 -O3 | 325 | 12,913,291 | 11 | 4 |
| ZeroPage static | 369 | 15,260,477 | 2 | 6 |
| ZeroPage stack | 438 | 16,096,466 | 4 | 6 |
| Prog8 12.3.5 | 472 | 27,223,115 | 10 | 8 |
| Prog8 12.3.5 no_sysinit | 399 | 27,223,115 | 10 | 8 |

ZeroPage static takes 18.18% more cycles than Oscar64 -O3 and
43.94% fewer than Prog8. The stack figures are 24.65% more and
40.87% fewer respectively. The static program is 44 bytes larger
than Oscar64 -O3 and 90 bytes larger than -Os. ZeroPage stack uses
39 bytes more than Prog8 with system initialization disabled.
The applications in the control set have unchanged performance.

The actual Oscar64 -O3 output inlines the calls, uses X for the
count and Y for the low remainder, and operates on zero-page words.
Its loop ends in DEX and BNE. Its [runtime implementation](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/include/crt.c#L576-L602)
also uses a register countdown and feeds quotient bits into the
dividend. That reuse depends on the trip count and the visibility
of both final words. Decimal-mode executions here can stop after
ten iterations. Destructive reuse needs a separate proof.

## Verification

* [Paired native execution](../scripts/verify_restoring_step.py)
  compared 11,886 pairs, 377,280 iterations and 1,753,185 paired
  steps outside the loop. Each side made 59,430 calls and wrote
  118,860 return bytes. Each back edge checks X against the old
  high byte, Y against Y, SP, live flags and all other mapped data.
  Exit checks the entire mapped state and CPU registers. The harness
  verifies both writes of the low rotate, two original push payloads
  and zero candidate pushes per iteration. All 24 deliberate faults
  failed. Both earlier selector transitions also replayed successfully.
* The original static call verifier correctly detected the missing
  temporary pushes. The new optional division mode binds both original
  PHA addresses to their instruction bytes, checks each payload against
  the remainder, and requires 64 removed pushes per case. All other
  pushes still compare exactly. Each image retains its own hardware
  journal. The 147,834 static pairs passed, including both SP wrap
  and status cases. This verifier includes the outer harness JSR,
  so its peaks are 10 and 8 bytes.
* The 362 host inputs, 356 timings, 853 module sidecars, 552 production
  controls and 45 installed builds matched. Cumulative savings on
  the 319 R137 sources with identical hashes remain 10,267 bytes
  and 136,532 cycles. This separate set excludes the division series.
* The checks cover 1,808 Zig tests, 46 Python tests, optimization
  report checks, 96 demo builds, 74 section checks and both Spreadsheet
  builds. VICE passed 26 normal IRQ plans, 52 steps and 234 cases.
  See the [replay commands](../docs/testing.md).

## Next measured opportunity

A [separate countdown trial](optimization/round316-count-probe.py)
uses the old first SEC/SBC to map the count to 15 or 9, then INY
prepares 16 or 10 iterations. DEY can now count down in either mode.
CLV reproduces the overflow flag from the original decrement before
the optional subtraction. The high remainder comes from a matching
STX immediately before the loop setup.

This saves two bytes and 184 cycles per input on both images.
Static reached 367 bytes and 14,214,069 cycles. Stack reached
436 bytes and 15,050,058 cycles. A separate paired run checked all
11,886 inputs and status variants. Before promotion require the
incoming X proof, adverse mutations and layout checks. Keep the
[R315 word-call experiment](EXIT_STORES_R315.md#separate-word-call-experiment)
as the next independent target.
