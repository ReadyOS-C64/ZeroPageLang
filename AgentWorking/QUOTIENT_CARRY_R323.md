# R323 • Rotate the comparison result into the quotient

The [selector](../src/codegen/tass64/restoring_step.zig) produces
the same images as the [R322 trial](optimization/round322-quotient-trial.json).
Each row runs the same 5,687 inputs through both operand orders.
The private division engine uses static storage inside each wrapper.

| Parameters | PRG bytes | Peddle cycles | Fewer cycles | Working RAM | Hardware peak | Software write high water |
|---|---:|---:|---:|---:|---:|---:|
| Static | 367 → 364 | 14,214,069 → 14,024,859 | 1.33% | 25 | 6 | 0 |
| Stack | 436 → 433 | 15,050,058 → 14,860,848 | 1.26% | 23 | 6 | 4 |

All 11,374 binary pairs improve by 6–192 cycles. The other 5,712
timed cases tie. Loaded RAM falls by three bytes. Stack use, zero
page and working RAM stay fixed. The [record](optimization/round323-quotient-carry.json)
includes per-case deltas, native and VICE results and the six compiler
measurements.

## Why the carry is sufficient

[Oscar64 feeds the quotient through carry](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/include/crt.c#L576-L602).
ZeroPage can apply the same idea while retaining the existing unsigned
comparison. When BCC skips subtraction, C is zero. Otherwise the
partial remainder is at least the divisor, so subtracting the full
word finishes with no borrow. The high SBC sets C even when the low
byte borrowed. This holds for NMOS decimal SBC because carry follows
the binary borrow. TAX preserves it.

Move the quotient shift below both paths. ROL low inserts the decision
bit and ROL high propagates bit seven. The two instructions replace
the old shift and conditional INC. DEY sets the latch flags, the
next dividend shift overwrites carry and the exit comparison
reestablishes the original return flags. The change keeps the original
private ownership, alias, label, branch span and page checks.

## Same-algorithm comparison

The [protocol](RESTORING_STEP_R314.md#same-algorithm-comparison)
includes PRG headers and launchers in size. Cycles exclude startup
and teardown. Zero-page counts below refer to the timed interval.

| Compiler | PRG bytes | Cycles | Zero-page bytes | Hardware peak |
|---|---:|---:|---:|---:|
| Oscar64 -Os | 279 | 13,441,234 | 10 | 6 |
| Oscar64 -O3 | 325 | 12,913,291 | 11 | 4 |
| ZeroPage static | 364 | 14,024,859 | 2 | 6 |
| ZeroPage stack | 433 | 14,860,848 | 4 | 6 |
| Prog8 | 472 | 27,223,115 | 10 | 8 |
| Prog8 no_sysinit | 399 | 27,223,115 | 10 | 8 |

Static takes 8.61% more cycles than Oscar64 -O3 and uses 39 more
bytes. Stack takes 15.08% more cycles and uses 108 more bytes.
Against Oscar64 -Os the file differences are 85 and 154 bytes.
These results apply only to this division workload.

## Verification

* The [native replay](../scripts/verify_restoring_step.py) passes
  23,260 pairs and 604,760 iterations. Both parameter conventions
  cover the entire binary and decimal grids plus 256 varied flag
  and stack cases each. The checker compares the mapped storage at
  each loop boundary, X and Y at each back edge and complete CPU
  state at return. It checks six cycles saved per actual subtraction
  and rejects 36 damaged images. R314 through R317 replay with the
  updated checker. The separate static checker passes 147,834 pairs.
* All 1,817 Zig and 46 Python tests, the report checks, 96 demos,
  74 section checks, both Spreadsheet builds and 234 normal IRQ VICE
  cases over 52 steps pass. All 45 installed builds match. All 362
  host images, 853 module sidecars and 552 production controls remain
  exact. Against the 319 matching R137 sources, aggregate savings
  remain 10,267 bytes and 136,532 cycles. No application gain is
  attributed to these private loops.
* From [R318](ARGUMENT_COPY_R318.md) through R323 the same 26
  profiles total 63,653,399 → 62,252,003 cycles and 10,334 → 10,304
  PRG bytes. Six profiles change, 12,206 cases improve and 4,880 tie.
  These totals weight each input once and sum separate executables.

## Experimental storage sharing

The [probe](optimization/round323-packed-probe.py) keeps the remaining
dividend in the high bits of the quotient word. Each step reads the
next bit before rotating in the comparison result. Binary mode takes
16 steps. In decimal mode ten steps leave six dividend bits. The
exit must recover both original words and the final scratch state.

| Experiment | Extra bytes | Binary cycles saved per input |
|---|---:|---:|
| Pack into dividend, split at exit | 31 | 110 |
| Pack into quotient, recover remaining bits from numerator | 25 | 154 |
| Skip the recovery loads on the binary path | 22 | 162 |

The [last trial](optimization/round323-packed-trial.json) reaches
13,103,565 static cycles and 13,939,554 stack cycles. It also passes
the decimal grid, with the original machine as oracle. The static
file grows to 386 bytes, stack to 455. Keep it experimental. Target
the cost of the final split and of argument and scratch publication
before considering it for the compiler.
