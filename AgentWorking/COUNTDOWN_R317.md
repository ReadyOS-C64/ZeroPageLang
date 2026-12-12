# R317 • Normalize the division trip count once

The [measurements](optimization/round317-countdown.json) compare
[R316](REGISTER_REMAINDER_R316.md) at `dbc07ec` to the compiler with
the shorter countdown. The generated PRGs match the previous trial
byte for byte. Each case calls the private static engine twice via a
wrapper with the specified calling convention.

| Parameters | PRG bytes | Cycles on 5,687 inputs | Fewer cycles | Working RAM | Hardware stack peak | Software stack write high water |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Static | 369 → 367 | 15,260,477 → 14,214,069 | 6.86% | 25 | 6 | 0 |
| Stack | 438 → 436 | 16,096,466 → 15,050,058 | 6.50% | 23 | 6 | 4 |

All 11,374 division pairs saved exactly 184 cycles. The other 5,712
timed pairs were unchanged. Across R311 to R317 the static build
saved 64.55% of cycles and 20.39% of PRG bytes. The stack build
saved 63.35% and 21.16%. All memory footprints except the loaded
program extent stayed unchanged this round.

## Why the count works

Oscar64 uses DEX in the compiled comparison and DEY in its
[division helper](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/include/crt.c#L576-L602).
The [ZeroPage selector](../src/codegen/tass64/restoring_step.zig)
must also preserve the previous countdown when the decimal flag is
set. The first subtraction of one from $10 produces $0f in binary
mode and $09 in decimal mode. INY makes the corresponding trip
counts 16 and 10. The remaining countdown values agree with binary
decrement, so a single DEY at the latch replaces the repeated
subtraction and count test. The first shift overwrites carry.
CLV replaces the old countdown's overflow result on every iteration.
If the subtraction runs, its high byte still determines V at exit.

An immediately preceding STX to the high remainder establishes X
without another load. An intervening instruction, a label or a
different register retains the R316 sequence or prevents selection.
The private ownership, observer checks, branch spans, page checks,
return state and generated label rules remain in force. The change
uses no extra zero-page or stack bytes and alters no public ABI.

## Same-algorithm comparison

The [R314 protocol](RESTORING_STEP_R314.md#same-algorithm-comparison)
includes launcher and load address in PRG size. Benchmark cycles
exclude startup and teardown. Both runtime operand orders are tested.

| Compiler | PRG bytes | Cycles | Timed zero-page bytes | Hardware stack peak |
| --- | ---: | ---: | ---: | ---: |
| Oscar64 1.32.273 -Os | 279 | 13,441,234 | 10 | 6 |
| Oscar64 1.32.273 -O3 | 325 | 12,913,291 | 11 | 4 |
| ZeroPage static | 367 | 14,214,069 | 2 | 6 |
| ZeroPage stack | 436 | 15,050,058 | 4 | 6 |
| Prog8 12.3.5 | 472 | 27,223,115 | 10 | 8 |
| Prog8 12.3.5 no_sysinit | 399 | 27,223,115 | 10 | 8 |

Static uses 10.07% more cycles than Oscar64 -O3 and 47.79% fewer
than Prog8. Stack uses 16.55% more and 44.72% fewer respectively.
The static PRG still exceeds Oscar64 -Os by 88 bytes. This measures
the division workload. The standalone Spreadsheet has a different
loop and remains unchanged.

## Verification

* The [native replay](../scripts/verify_restoring_step.py) checked
  11,886 pairs, 377,280 iterations, 59,430 calls and 118,860 hardware
  return bytes per side. Every mapped byte compares at each iteration.
  X and Y compare at each back edge. Complete CPU state compares at
  return. Decimal cases use the R316 machine as reference, with an
  additional independent check on the trip count. The CLV check
  also verifies the opcode directly. The grid alone cannot prove V
  was cleared on a path that already had it clear. The checker
  rejected all 32 deliberate faults and replayed R314 through R316.
* The unchanged static call checker covered 147,834 pairs. All 362
  host inputs, 356 timings and 853 module sidecars matched. Savings
  on the separate 319-source R137 intersection remain 10,267 bytes
  and 136,532 cycles. All 552 production controls and 45 installed
  builds matched their expected images.
* The full run covers 1,808 Zig tests, 46 Python tests, report
  checks, 96 demo builds, 74 section checks and two Spreadsheet
  builds. Normal IRQ VICE passed 26 plans, 52 steps and 234 cases.
  [Replay commands](../docs/testing.md) include the separate trial.

## Private argument trial

The [new trial](optimization/round317-argument-probe.py) reuses the
second argument in registers while copying the first. In static code
Y holds the low byte, and X retains the high byte. TYA restores A
and N/Z. In stack code Y copies the first word and then returns to
its known incoming value. A and X retain the second word. The
subsequent frame setup defines N/Z. Each store remains in the
wrapper. This avoids the earlier [R315 experiment](EXIT_STORES_R315.md#separate-word-call-experiment)'s
write into a future frame.

| Workload | Parameters | PRG bytes | Cycles on 224 inputs |
| --- | --- | ---: | ---: |
| Word sum | Static | 303 → 298 | 3,127,648 → 3,063,712 |
| Word sum | Stack | 350 → 346 | 3,698,240 → 3,634,304 |
| Word expression | Static | 340 → 335 | 4,917,856 → 4,853,920 |
| Word expression | Stack | 381 → 377 | 5,424,512 → 5,360,576 |

Each trial saved six cycles per iteration with 208 faster inputs
and 16 zero-trip ties. These results are experimental. A compiler
pass still needs to prove the incoming registers at every call,
exclude other entries, bind the frame bytes and compare nested calls.
