# Compact software-stack word traffic

Round 123 shortens standalone software-stack loads, stores, and guards.
A word load already has its high byte in X when the low byte reaches A.
The compiler now keeps that register pair and omits the push, transfers,
and pull that reproduced it. The low-byte load supplies the same N/Z
flags as the pull. Word stores and add/subtract sequences walk adjacent
offsets with INY/DEY. The pointer and memory access order stay the same.
A page-aligned stack limit keeps the exact-fit BEQ and omits the
unreachable BCC after CPX #0.

| Stack workload | PRG bytes before → after | Peddle cycles before → after | Cycle reduction | Hardware stack peak |
| --- | ---: | ---: | ---: | ---: |
| Leaf | 329 → 309 | 26,383 → 24,655 | 6.6% | 5 → 4 B |
| Nested | 809 → 725 | 61,279 → 54,367 | 11.3% | 7 → 6 B |
| Branching | 392 → 371 | 25,159 → 24,439 | 2.9% | 5 → 4 B |

The static counterparts have identical binaries and measurements. All
three stack variants retain the same software-stack write extent, 256-byte
reservation, resident frame size and zero-page allocation.

Across 308 common artifacts, 14 PRGs shrink by 368 bytes and nine timed
workloads save 9,691 Peddle cycles. The pending-index fixture changes
binary layout while retaining its size and timing. Six bytes removed
from three guards become six additional padding bytes before the
multiply loop at `$1000`. No measured PRG grows or slows. The 103 module
and placement controls retain identical PRGs. Label sequences and
zero-page aliases match across the common corpus. The 239 artifacts
shared with the original Round 3 baseline are 31,996 bytes smaller in
total. [Prior-round comparison](optimization/round123-comparison.md) ·
[Original baseline comparison](optimization/round3-before-to-round123.md)

The full Peddle suite passed 194 language cases, 546 compile failures,
eight runtime failures and 109 smoke cases. The exact-fit regression
checks 16-bit borrow and wraparound. The one-byte-over-limit regression
reaches the same overflow trap with untouched parameter storage.
Peddle replay of 1,125 word subtraction calls matches A/X/Y/P/SP, the
frame pointer, arguments, and arithmetic scratch across five frame
positions including page crossings. The worker saves 18 cycles per call.
The 1,000 Zig tests, 12 report tests, 74 section checks, 96 demos and both
sample apps pass. The five changed standard VICE PRGs pass ten fresh
steps. The other 92 standard VICE PRGs and regenerated plans match the
saved input hashes. [Native replay](optimization/round123-native-stack-word.json) ·
[Corpus and VICE evidence](optimization/round123-stack-word-traffic.json)
