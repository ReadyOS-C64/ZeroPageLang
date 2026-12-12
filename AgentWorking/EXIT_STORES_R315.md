# R315 • Keep the division count in Y and publish scratch values at exit

[Measurements and image hashes](optimization/round315-exit-stores.json)
use [R314](RESTORING_STEP_R314.md) at `0ea15df` as the baseline.
Both PRGs match the prior experiment byte for byte. Each timed case
runs two 16-bit divisions and adjusts each result. Both wrappers call
the same private static engine.

| Parameter passing | PRG bytes | Peddle cycles for 5,687 inputs | Fewer cycles | Working RAM | Peak hardware stack | Software stack write high water |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Static | 385 → 382 | 24,574,322 → 20,027,209 | 18.50% | 25 | 8 | 0 |
| Stack | 454 → 451 | 25,410,311 → 20,863,198 | 17.89% | 23 | 8 | 4 |

Each division case saves 767 to 982 cycles. The other 5,712 timed
pairs in the 26-profile grid are unchanged. Against R311 the same
examples use 50.05% and 49.19% fewer cycles and save 79 and 102 PRG
bytes respectively. No stack peak, working RAM or zero-page footprint
changed this round. The software write high water measures traffic
within the reserved arena, whose capacity remains unchanged.

## Why four bytes can wait

Oscar64 uses a register for the loop counter. In the
[ZeroPage selector](../src/codegen/tass64/restoring_step.zig) Y held
the shifted quotient low byte. The loop never consumes it before the
next shift. The final quotient recovers that value with bit zero
cleared. Keep the count in Y instead, preserving SEC and SBC so that
decimal and overflow behavior match the original. DEY would change
the countdown with decimal mode enabled.

The last quotient bit is one exactly when the last subtraction ran.
In that case the scratch word must contain the divisor. Otherwise
the incoming bit is still in the low bit of the remainder and the
scratch high byte must be zero. Comparing the masked low byte with
the final low byte selects the correct path. The high result load
also supplies the last high shift byte. Store the zero count before
restoring Y. Set carry before returning and leave N and Z from the
final low result load. The push payloads and locations are unchanged.

The selector requires the closed private loop, disjoint ordinary RAM,
no alternate entries or observers and no collision with either
generated label. It rechecks ownership and all final branch spans
and pages. Public interfaces and the frame layout stay unchanged.

## Matched compiler runs

The [R314 protocol](RESTORING_STEP_R314.md#same-algorithm-comparison)
uses the same source algorithm and independent expected results for
all six builds. PRG size includes the launcher and load address.
Cycles cover the benchmark entry through return, excluding startup
and teardown. Zero-page counts include distinct timed bytes.

| Compiler | PRG bytes | Cycles | Zero-page bytes | Hardware stack peak |
| --- | ---: | ---: | ---: | ---: |
| Oscar64 1.32.273 -Os | 279 | 13,441,234 | 10 | 6 |
| Oscar64 1.32.273 -O3 | 325 | 12,913,291 | 11 | 4 |
| ZeroPage static | 382 | 20,027,209 | 2 | 8 |
| ZeroPage stack | 451 | 20,863,198 | 4 | 8 |
| Prog8 12.3.5 | 472 | 27,223,115 | 10 | 8 |
| Prog8 12.3.5 no_sysinit | 399 | 27,223,115 | 10 | 8 |

Static and stack use 26.43% and 23.36% fewer cycles than Prog8.
The static build still takes 1.55 times the cycles of Oscar64 -O3
and occupies 103 bytes more than Oscar64 -Os. The 147-cycle gap
between the ZeroPage wrappers is constant across inputs. Even
eliminating that cost leaves most of the Oscar64 gap in place.
The full Spreadsheet still has a different loop and opaque effects.

## Verification

* The [Peddle checker](../scripts/verify_restoring_step.py) also
  replayed R313 to R314. For R315 it paired 11,886 program executions,
  377,280 iterations and 59,430 calls. It checked 118,860 hardware
  return bytes per side, live state on each back edge, and all mapped
  objects except the four deferred bytes inside the loop. At RTS it
  required the complete mapped state and CPU state, including Y and
  status. All 16 deliberate faults were rejected.
* Static replay covered 147,834 pairs. All 362 host images, 356 host
  timings, 853 module sidecars, 552 production controls and 45
  installed outputs matched. Across 319 unchanged sources since R137,
  the older corpus retains its savings of 10,267 bytes and 136,532
  cycles. That corpus excludes the new division timing claim.
* The full checks cover 1,808 Zig tests, 46 Python tests, 96 demo
  builds, 74 section checks and both Spreadsheet builds. Normal IRQ
  VICE passed 26 plans with 52 steps and 234 cases.
  [Replay instructions](../docs/testing.md) include the experiment.

## Separate word-call experiment

The [assembly probe](optimization/round315-frame-probe.py) forwards
the first argument while AX holds it, keeps the original parameter
writes and reuses the second argument in AX at the next entry.
On each workload 208 inputs improved and 16 zero-count cases tied.

| Workload | Calling convention | PRG bytes | Cycles on 224 inputs |
| --- | --- | ---: | ---: |
| Word sum | Static | 303 → 293 | 3,127,648 → 2,978,464 |
| Word sum | Stack | 350 → 338 | 3,698,240 → 3,527,744 |
| Word expression | Static | 340 → 330 | 4,917,856 → 4,768,672 |
| Word expression | Stack | 381 → 369 | 5,424,512 → 5,254,016 |

These numbers are experimental. The earlier stores cross a call
boundary. Prove a unique entry, no observation or alias of the
destination during the interval, and a valid allocation in each
context before using this schedule in the compiler. An access beyond
the current software stack top needs explicit justification.
