# Check nested software-stack reservations together

Round 124 checks `SP + 2 + callee frame size` once for standalone
stack-to-stack calls. The bridge still evaluates and stages arguments
first. It writes the caller's frame-pointer link and installs the
callee frame after the combined check succeeds. The frame layout,
argument slots, return registers and caller restoration are the same.
A 255-byte frame and its link require adding 257, which the guard
handles with a high-byte immediate. The module, loader, and placement
paths retain their previous bridges.

An exact fit succeeds. An overflow traps before the failing bridge
writes its frame-pointer link. The old bridge could already have
written that link when its second check failed. The trap remains
terminal and has no register or stack-state contract.

| Workload | PRG bytes before → after | Peddle cycles before → after |
| --- | ---: | ---: |
| Nested ABI benchmark | 725 → 700 | 54,367 → 53,359 |
| Stack recursion | 1,550 → 1,350 | 5,978 → 5,517 |
| Stack-to-stack bridge | 1,954 → 1,729 | 2,891 → 2,703 |
| Pending index values | 2,120 → 2,059 | 5,475 → 5,367 |
| Stack-to-stack demo | 322 → 297 | 409 → 388 |
| Recursive border demo | 446 → 396 | 1,408 → 1,303 |

All six affected PRGs shrink and run faster, saving 586 bytes and 1,891
cycles across 309 common artifacts. The nested benchmark still uses
six hardware-stack bytes at peak and writes through byte 26 of its
256-byte software-stack reservation. The static ABI benchmarks, the
other two stack ABI benchmarks, and all 103 module and placement
controls are byte-identical. The 239 artifacts in common with the
original Round 3 baseline are 32,496 bytes smaller.
[Prior-round comparison](optimization/round124-comparison.md) ·
[Original baseline comparison](optimization/round3-before-to-round124.md)

The 32 paired Peddle boundary cases used two-byte and 255-byte callee
frames at four starting addresses. The 16 successful pairs matched the
result, registers, flags, software-stack bytes, and restored pointers.
The 16 overflow pairs reached the same trap, and the failing bridge
left its link unwritten in the optimized images. The host suite passed
195 language cases, 546 compile failures, nine runtime failures, and
109 smoke cases. The 1,002 Zig tests, 12 report tests, 74 section checks,
96 demos, and both sample apps passed. VICE passed four fresh steps on
the two changed standard inputs. The other 95 standard PRGs and plans
match the saved runs.
[Boundary replay](optimization/round124-native-reservation.json) ·
[Corpus and VICE evidence](optimization/round124-nested-stack-reservation.json)
