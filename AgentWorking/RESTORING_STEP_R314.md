# R314 • Carry a dividend bit straight into the remainder

[Measured results](optimization/round314-restoring-step.json) use
[R313](PRIVATE_SHIFTS_R313.md) at `e9708e9` as the baseline. Each
benchmark calls the same static division engine twice, through a wrapper
that passes two runtime words by the indicated convention. The wrapper
adds one to the quotient, wrapping to zero on division by zero.

| Parameter convention | PRG bytes | Peddle cycles on 5,687 inputs | Cycles saved | Working RAM | Hardware stack peak | Software write high water |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Static | 439 → 385 | 36,276,563 → 24,574,322 | 32.26% | 25 | 8 | 0 |
| Stack | 508 → 454 | 37,112,552 → 25,410,311 | 31.53% | 23 | 8 | 4 |

All 11,374 division cases improved. The other 5,712 timed comparisons
across the 26 profiles remained unchanged. The changes since R311
reduce division cycles by 38.71% static and 38.12% stack. PRGs are
16.49% and 17.90% smaller respectively. Neither the stack peaks nor
working RAM or zero-page usage changed.

## Implementation and source study

[Oscar64's word division](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/include/crt.c#L576-L602)
chains shifts with carry and uses a bottom-tested loop.
[Prog8's unsigned division](https://github.com/irmen/prog8/blob/e3e7ab57a03561d92c0123267afaf3eb4fe2b941/compiler/res/prog8lib/math.asm#L487-L539)
increments a shifted result when subtraction succeeds. Both routines
reuse the dividend as result storage. The ZeroPage source has separate
private objects with distinct final values. Keep them separate and
borrow the carry propagation and low-byte increment techniques.

The [selector](../src/codegen/tass64/restoring_step.zig) runs after
private word shifts. It binds five operands, two scratch words, and
eight control labels to the original private static routine. It requires
the exact input loop, including the first positive count, no other
entry, disjoint ordinary RAM, unobserved code and hardware stack, and
valid branch displacements without page crossings in the result. It
does not depend on the function, variable or label names of the example.
The first ASL and ROL leave the incoming bit in C. Two more rotates
consume that bit and carry the low remainder into the high remainder.
AND preserves C and reproduces the first hardware stack payload. The
second payload still holds the shifted high byte. After shifting the
quotient, bit zero is clear, so INC cannot overflow the low byte.
A successful unsigned comparison already sets carry for SBC. Keep
the comparison before subtracting so decimal-mode behavior remains
the same. The counter uses the original SEC/SBC semantics with an
immediate one. CMP on exit restores the original carry. The result
loads restore AX and N/Z. Saved Y and both scratch words retain the
same final values.

The standalone Spreadsheet assembly uses a different PHA/PLA form.
Its 70 inline assembly blocks and 264 lines of indirect Y addressing
still need a stronger observer analysis. The fixed-address experiment
in R313 remains separate. No Spreadsheet or full game gain is claimed.

## Same-algorithm comparison

The [C](../examples/comparison/arithmetic/divide.c) and
[Prog8](../examples/comparison/arithmetic/divide.p8) counterparts use
the original 16-step source recurrence, identical inputs at $c100 and
$c102, reversed second call and four result bytes at $c110. No compiler
was given a division operator or a precomputed answer. The Peddle
runner measures entry through return of benchmark. Startup and
teardown are separate. PRG bytes include the two-byte load address
and launcher. Zero-page counts below are distinct bytes touched while
timed, excluding the CPU port. Stack peak is the additional hardware
stack depth across the lifecycle.

| Build | PRG bytes | Timed cycles | Timed zero-page bytes | Hardware stack peak |
| --- | ---: | ---: | ---: | ---: |
| Oscar64 1.32.273 -Os | 279 | 13,441,234 | 10 | 6 |
| Oscar64 1.32.273 -O3 | 325 | 12,913,291 | 11 | 4 |
| ZeroPage static | 385 | 24,574,322 | 2 | 8 |
| ZeroPage stack | 454 | 25,410,311 | 4 | 8 |
| Prog8 12.3.5 basicsafe | 472 | 27,223,115 | 10 | 8 |
| Prog8 12.3.5 basicsafe with no_sysinit | 399 | 27,223,115 | 10 | 8 |

Each build passed the same 5,687 independent input/output checks. The
two ZeroPage builds reproduce the compiler comparison images exactly.
Static ZeroPage used 9.73% fewer cycles than Prog8 and 1.90 times
Oscar64 -O3 cycles. Oscar64 -Os kept one worker and inlined the inner
call. Its -O3 output inlined both calls into benchmark. Both use X
for count, Y for remainder low and zero-page temporaries. Prog8 kept
the nested calls. Internal calling patterns and startup policies differ.
These figures apply to this workload. The reference sources above
describe techniques. Versions and SHA-256 digests in the result record
identify the actual comparison binaries.

## Verification

* [Native replay](../scripts/verify_restoring_step.py) pairs the original
  and rotated loop at each iteration and checks the return state.
  It checks 11,886 whole-program pairs, 377,280 iterations, 1,800,729
  paired steps outside the loop, 59,430 calls and 118,860 hardware
  return bytes per side. It checks old/new writes on memory shifts and
  increment, both push payloads, all mapped objects, live flags and
  registers, and independent binary arithmetic. Decimal mode is a
  differential check. Additional cases vary status, operands and SP
  including wraparound. Eight intentional faults were rejected.
* Static replay covered 147,834 pairs. The 362-input host corpus
  retained 356 timings and 853 module sidecars. Against the 319
  matching R137 inputs the savings remain 10,267 bytes and 136,532
  cycles. All 552 production controls and 45 installed builds match.
* The full run includes 1,808 Zig tests, 46 Python tests, report
  checks, 96 demos, 74 section checks and both Spreadsheet builds.
  Normal IRQ VICE passed 26 plans, 52 steps and 234 cases.
  [Replay instructions](../docs/testing.md) cover Peddle and the
  counterpart builds.

## Measured next opportunity

A [separate experiment](optimization/round314-exit-probe.py) uses Y
as counter and reconstructs scratch and final Y once at the exit.
An initial version grew both images by three bytes. Reusing the final
high load and comparing the even quotient with the final quotient
instead saves three bytes per image. Both save 767 to 982 cycles per
input in the revised trial. Static reached 20,027,209 cycles and 382
bytes. Stack reached 20,863,198 and 451. This output-only trial still
needs per-iteration checks for live state, proof of unobserved
intermediate stores, and verification of the exit across both
subtraction outcomes and decimal states.
