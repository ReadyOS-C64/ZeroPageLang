# Compact software-stack argument scratch

Round 127 allocates argument scratch according to the largest staged call in
each private software-stack frame. A call can skip staging when all arguments
name matching scalar slots in the caller frame. The frame planner and emitter
use the same forwarding predicate. Computed arguments still use scratch, and
later compiler scratch slots move down when argument scratch is removed.

The layout change applies to standalone stacks in `$C000–$CFFF`. Public entry
points, module and placement boundaries, retained inline assembly, and
potential observers of the reserved stack or its zero-page pointers keep the
original layout. Register test hooks also keep the original layout. The
observer audit follows the retained source call graph in both validation and
emission.

The matched nested benchmark stays at 658 PRG bytes and 49,567 Peddle cycles.
Software-stack writes reach 22 bytes, down from 26 of the same 256-byte
reservation. The resulting PRG matches the Round 126 assembly prototype.
The leaf and branching pairs and all three static variants match Round 126.
Of the 310 common PRGs, only the nested benchmark and the existing
exact-fit fixture change bytes. The exact-fit fixture stays at 374 bytes
and takes 513 → 515 cycles because the reservation now takes the
below-limit branch instead of the equality branch. All 103 module and
placement controls have identical binaries.
[Round 126 to Round 127 comparison](optimization/round127-comparison.md)

The mixed-width native replay checks 36 paired builds at six stack bases,
including cases where frames cross a page boundary. Twelve pairs return the
same result with matching final registers. Eighteen reservations now fit.
Six smaller reservations still trap before publishing the nested frame.
The checks inspect the software stack and frame pointers at callee entry and
verify their restoration on return. A recursive probe with eight recursive
calls now fits a 96-byte reservation. It reaches nine callee entries with a
10-byte stride and returns the expected checksum.
[Boundary replay](optimization/round127-native-frame-boundaries.json)

The full Peddle suite, 1,004 Zig tests, 14 report tests, and 74 section
checks pass. The focused VICE program passes its border assertion. All
97 standard VICE inputs bind to previously verified PRG and plan hashes.
[Corpus and VICE evidence](optimization/round127-stack-argument-scratch.json)

An assembled follow-up replaces five word-add scratch round trips in the
nested benchmark. It takes 658 → 568 PRG bytes and 49,567 → 40,399 cycles.
The prototype holds the low result on the hardware stack during high-byte
addition. The integrated pass needs typed frame-slot selection, a RAM-range
proof, and coverage for flags and hardware-stack pressure.
[Word operand prototype](optimization/round127-next-direct-word-prototype.json)
