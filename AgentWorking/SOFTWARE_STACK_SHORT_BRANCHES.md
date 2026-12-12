# Short branches in software-stack programs

Round 134 lets the final branch shortening pass recognize the compiler's
software-stack overflow trap. The sole exception is the dedicated runtime
section containing the trap label, a bare `BRK`, and a jump back to the
same label. Other passes and other BRK/RTI instructions keep the existing
control-flow restrictions. The normal named-target, section, and signed
branch displacement checks still apply.

The pipeline enables the exception for private standalone stacks. It checks
for observers of the resident image, the stack, and the hardware stack
page. Fixed screen and color writes also contribute to the private-stack
address audit. The pass runs after the other layout rewrites, so none of
those rewrites can lengthen a newly shortened branch.

| Matched workload | Stack PRG bytes | Stack Peddle cycles |
| --- | ---: | ---: |
| Branching accumulator | 280 → 271 | 16,793 → 16,485 |
| Nested update | 547 → 544 | 38,431 → 38,382 |
| Leaf accumulator | 261 | 18,895 |

All three static variants match Round 133. Hardware-stack peaks,
software-stack writes, and reservations match for all six variants.
The leaf exit has a measured displacement of 112 bytes. The conservative
bound treats every stack pointer operand as three bytes and keeps the
long jump. Recognizing the two compiler-owned zero-page pointer pairs would
recover the prototype's three-byte and 66-cycle savings on that workload.
[Matched benchmark comparison](optimization/round134-comparison.md)

The unit tests exercise the exact signed displacement limit and malformed
trap variants. Native Peddle checks 18 paired reservations, including
exact-fit and one-byte-short cases. It checks the successful word result,
the stack pointers and parameter bytes, and identical timing up to the
overflow trap in the failing cases.
[Reservation replay](optimization/round134-native-overflow.json)

Ten of 315 common builds shrink, saving 66 PRG bytes and 434 Peddle
cycles. All 103 module and placement control PRGs and 759 DLL sidecars
and disk payloads match. The full host suite, 1,015 Zig tests, 14 report
tests, and 74 assembler checks pass. The five changed demos and a focused
short-branch program pass VICE.
[Corpus and VICE evidence](optimization/round134-stack-short-branches.json)
