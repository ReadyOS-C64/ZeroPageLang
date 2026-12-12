# Restore the caller stack directly from the callee frame

Round 125 subtracts the two-byte saved link directly from the callee
frame pointer on return from a standalone stack-to-stack call. The bridge
stores the resulting address to SP and reloads the caller frame pointer
from the link. This saves eight instruction bytes and twelve cycles per
executed cleanup before accounting for branch page placement. It
preserves the same subtraction, status effects, link reads, return
registers, and final pointers. Stack-to-static cleanup uses SP because
the static function can make another stack call. The module, loader,
and placement paths retain their previous sequences.

| Workload | PRG bytes before → after | Peddle cycles before → after |
| --- | ---: | ---: |
| Nested ABI benchmark | 700 → 692 | 53,359 → 52,783 |
| Stack recursion | 1,350 → 1,286 | 5,517 → 5,248 |
| Stack-to-stack bridge | 1,729 → 1,657 | 2,703 → 2,594 |
| Exact-fit nested stack | 407 → 391 | 571 → 547 |
| Pending index values | 2,059 → 2,051 | 5,367 → 5,307 |
| Stack-to-stack demo | 297 → 289 | 388 → 376 |
| Recursive border demo | 396 → 380 | 1,303 → 1,243 |

Seven of 310 matched PRGs save 192 bytes and 1,110 Peddle cycles.
The other ABI benchmarks and all 103 module and placement controls
are byte-identical. The nested benchmark still uses six hardware-stack
bytes at peak and writes through byte 26 of its 256-byte software stack.
[Prior-round comparison](optimization/round125-comparison.md) ·
[Original baseline comparison](optimization/round3-before-to-round125.md)

The 48 paired Peddle cases covered two- and 255-byte callee frames at
six starting addresses, including both sides of a page borrow. They
matched return results, flags, pointer restoration and stack bytes
on 24 successful calls, and matched trap state on 24 overflows. A
separate stack-to-static-to-stack case kept a caller word live across
the bridge and matched the expected result and both restored pointers.
The full Peddle suite, 1,002 Zig tests, 12 report tests, 74 section
checks, 96 demos and both sample apps passed. The two changed standard
VICE inputs passed four fresh steps. The other 95 PRGs and plans match
the saved inputs. [Verification record](optimization/round125-nested-stack-return.json)

A hand-assembled follow-up loads two existing word arguments directly
from the caller frame after the reservation check. It preserves the
caller frame layout and reduces the nested benchmark from 692 to 658
bytes and 52,783 to 49,567 cycles. Compiler selection needs to prove
that the source slots remain readable through the check and link push,
with matching overflow and argument-evaluation behavior.
[Argument forwarding prototype](optimization/round125-next-argument-prototype.json)
