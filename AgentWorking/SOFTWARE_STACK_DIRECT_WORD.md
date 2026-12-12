# Direct software-stack word arithmetic

Round 128 uses numeric word frame slots and literals directly as operands
for addition and subtraction, including compound assignments. The private
stack layout check limits the rewrite to standalone RAM and preserves the
original staging path for module boundaries and potential stack observers.
Computed operands and mixed-width slot reads retain their existing lowering.

The low result stays in the existing scratch byte across high-byte
arithmetic. This keeps the hardware-stack depth and frame size fixed. The
high scratch byte is no longer written by these operations. Final Y, N/Z,
carry and overflow match the original sequence.

| Matched workload | Stack PRG bytes | Stack Peddle cycles | Software stack write extent |
| --- | ---: | ---: | ---: |
| Leaf accumulator | 309 → 284 | 24,655 → 20,687 | 8 → 7 |
| Nested update | 658 → 581 | 49,567 → 40,399 | 22 → 21 |
| Branching accumulator | 371 → 335 | 24,439 → 22,039 | 5 → 4 |

All three static variants produce identical binaries and counters. The
software-stack reservation remains 256 bytes for each stack benchmark.
Across 312 common artifacts, nine shrink by 227 PRG bytes and save 15,820
Peddle cycles. A tenth PRG changes bytes with the same size and cycle count.
No common artifact grows or slows down. All 103 module and placement
controls produce identical PRGs.
[Round 127 to Round 128 comparison](optimization/round128-comparison.md)

The native replay executes 27,744 before/after cases covering add, subtract,
compound assignment and same-slot arithmetic, including page crossings and
entry status with decimal mode set. It compares result registers, flags, the
live stack pointers, parameters and hardware-stack depth. Binary-mode results
also match an independent arithmetic oracle. A host fixture checks carry,
borrow, word wrap and compound assignment through normal call bridges.
[Native replay](optimization/round128-native-direct-word.json)

The full Peddle suite, 1,005 Zig tests, 14 report tests, and 74 assembler
section checks pass. The focused VICE program passes a border assertion
driven by the word result. All 97 standard VICE inputs match previously
verified PRG and plan hashes.
[Corpus and VICE evidence](optimization/round128-stack-direct-word.json)

The next assembled prototype replaces two materialized byte comparisons
with direct conditional branches. The branching benchmark takes 335 → 297
bytes and 22,039 → 18,807 cycles. The native replay covers all 256 sample
values at four frame bases with five incoming totals. It checks registers,
flags, parameters and pointers at the worker return.
[Byte branch prototype](optimization/round128-next-byte-branch-prototype.json)
