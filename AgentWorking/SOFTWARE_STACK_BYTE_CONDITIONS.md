# Direct software-stack byte conditions

Round 129 branches directly on comparisons of private `u8` frame slots
against another `u8` slot or a byte literal. The six unsigned relations
work in `if` and `while` conditions. Value-producing comparisons keep
boolean materialization. The private-stack check protects external
entries, module boundaries, and observers of frame storage and flags.

Each optimized condition branches to the nearby body and uses a `JMP`
for the other path. This supports a large statement body without exceeding
the 6502 branch displacement. Software-stack `while` now uses its own
existing start and end labels for `continue` and `break`. A host fixture
exercises both paths in a loop whose body exceeds the relative branch range.

The matched branching accumulator improves from 335 to 303 PRG bytes
and from 22,039 to 19,033 Peddle cycles. The other five matched variants
keep their PRG hashes and counters. The software-stack reservation and
measured write extent remain 256 and four bytes respectively. The
assembled prototype reached 297 bytes and 18,807 cycles using short
branches. The integrated branch keeps the jump because the general
branch shortener rejects the image's `BRK` overflow trap.

Nine of 313 common PRGs shrink, saving 243 bytes and 3,893 Peddle cycles.
All 103 module and placement controls match the previous binaries.
[Round 128 to Round 129 comparison](optimization/round129-comparison.md)

Native Peddle checked all 65,536 ordered input pairs for each of the six
relations. Another 5,120 differential executions of the branching
worker matched return registers and flags, live pointers and parameters.
[Native replay](optimization/round129-native-conditions.json)

The full Peddle suite, 1,006 Zig tests, 14 report tests, and 74 assembler
section checks pass. The four changed standard demos and the focused
comparison program pass VICE. The other 93 standard inputs match
previously verified PRG and plan hashes.
[Corpus and VICE evidence](optimization/round129-stack-direct-conditions.json)

A follow-up assembled prototype publishes the checked end pointer at the
static-to-stack bridge and removes the redundant addition before `JSR`.
It takes the branching benchmark from 303 to 294 bytes and from 19,033
to 18,073 cycles. The integrated change needs argument evaluation and
call-entry state proofs.
[Reservation prototype](optimization/round129-next-reservation-prototype.json)
