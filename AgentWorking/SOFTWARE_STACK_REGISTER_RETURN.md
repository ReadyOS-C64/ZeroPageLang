# Restore the software stack pointer through Y

Round 131 restores the two software SP bytes with LDY/STY in private
static-to-stack bridges. The scalar result stays in A or A/X throughout
cleanup. The implementation uses fewer instructions than the prototype
that moved the result into Y and back. Y and N/Z are caller-clobbered.

The optimization is limited to private standalone stacks. The emitter
also checks for observers of resident storage before allowing code shrinkage
or removing the return cells. Explicit register and memory observers keep
the cell-based path. Nested and module bridges still request the cells when
they use them. Void calls keep their existing cleanup.

| Matched workload | Stack PRG bytes | Stack Peddle cycles |
| --- | ---: | ---: |
| Leaf accumulator | 275 → 261 | 19,919 → 18,895 |
| Nested update | 572 → 560 | 39,823 → 39,055 |
| Branching accumulator | 294 → 280 | 18,073 → 16,793 |

The three static variants, measured stack usage, and software-stack
reservations match Round 130. Leaf and branch remove both return cells.
Nested still uses them to release the inner frame.
Ten of 314 common PRGs shrink, saving 245 bytes and 3,332 Peddle cycles.
All 103 module and placement controls match byte for byte.
[Round 130 to Round 131 comparison](optimization/round131-comparison.md)

The native replay checks every word and byte result at three frame bases,
along with void calls. Across 198,144 paired executions the return registers,
software SP/FP and hardware stack agree. Only caller-clobbered Y and N/Z
can differ. Word and byte cleanup save 16 and eight cycles respectively.
[Native return replay](optimization/round131-native-register-returns.json)

The full host suite, 1,008 Zig tests, 14 report tests, and 74 assembler
section checks pass. VICE passes the changed bridge demo and a focused
program with byte and word returns. The remaining 96 standard inputs
match previously verified PRG and plan hashes.
[Corpus and VICE evidence](optimization/round131-static-stack-register-return.json)

The next assembled prototype holds low A on the hardware stack while a
nested bridge releases its frame link. It takes the nested benchmark from
560 to 548 bytes and from 39,055 to 38,623 cycles. Its measured hardware
stack peak stays at six bytes. The transient push needs additional checks
at recursive call depths.
[Nested return prototype](optimization/round131-next-nested-return-prototype.json)
