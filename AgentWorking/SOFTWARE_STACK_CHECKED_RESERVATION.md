# Reuse the checked software-stack reservation

Round 130 reuses the end pointer already calculated by the static-to-stack
overflow check. A contains the high byte and X contains the low byte. A
successful bridge publishes that pair before evaluating ordinary scalar
arguments. FP still names the parameter area. This removes the repeated
16-bit addition at the call site.

The rewrite requires a private standalone stack and scalar arguments made
from literal values, static identifiers and addition or subtraction.
Calls, dereferences, and arguments with other effects retain late
publication. The observer audit protects module and placement boundaries,
external entry points, raw frame and pointer access, and explicit register
observers. The success path can present different scratch registers or
flags at a private callee entry.

| Matched workload | Stack PRG bytes | Stack Peddle cycles |
| --- | ---: | ---: |
| Leaf accumulator | 284 → 275 | 20,687 → 19,919 |
| Nested update | 581 → 572 | 40,399 → 39,823 |
| Branching accumulator | 303 → 294 | 19,033 → 18,073 |

All three static variants keep their binary and cycle counts. Hardware
stack peak, software-stack write extent, and the configured software-stack
reservation match Round 129 for all six variants.
Ten of 314 common artifacts shrink, saving 225 PRG bytes and 2,569
Peddle cycles. All 103 module and placement controls match byte for byte.
[Round 129 to Round 130 comparison](optimization/round130-comparison.md)

The native replay compares 18 cases across six stack bases, including
page-crossing and page-aligned limits. Successful calls publish the same
end and parameter bytes, return the same result, and save 12 cycles.
Failed reservations match the prior trap timing and leave parameters
unwritten. Both paths match the expected hardware SP and software pointers.
[Boundary replay](optimization/round130-native-reservations.json)

The full host suite, 1,007 Zig tests, 14 report tests, and 74 assembler
section checks pass. VICE passes the changed standard bridge demo and
a focused exact-fit program. The remaining 96 standard inputs match
previously verified PRG and plan hashes.
[Corpus and VICE evidence](optimization/round130-checked-stack-reservation.json)

The follow-up prototype uses Y to hold the low scalar return byte while
restoring the software SP. X retains the high result. The prototypes save
12 bytes and 960 cycles on branch, 12 bytes and 768 cycles on leaf, and 10
bytes and 576 cycles on nested. Integration needs a register-observer proof
and return-cell liveness across bridge types.
[Register return prototype](optimization/round130-next-return-prototype.json)
