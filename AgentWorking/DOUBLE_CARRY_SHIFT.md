# Form a two-bit high byte from consecutive carries

R95 recognizes two consecutive word-shift bridges when the original
high byte in X is zero. The first carry sets bit 1 by loading X with
two. The second carry sets bit 0 with INX. A holds the low result
throughout. The pass proves carry, N/Z and Y dead after the second
bridge. When that proof fails, the original single-bridge optimization
can still apply.

| Matched odd constant multiply | R94 PRG bytes | R95 PRG bytes | R94 Peddle cycles | R95 Peddle cycles |
| --- | ---: | ---: | ---: | ---: |
| Default | 322 | 321 | 122,616 | 120,913 |
| Managed scratch | 358 | 357 | 109,516 | 107,813 |

Both emitted PRGs match their earlier prototypes exactly. Resident
working RAM, zero-page use and peak stack match R94. All 262 managed
cases restore the same ten borrowed bytes. The bounded reduction
and page-crossing copy calibrations reproduce R94.

The assembler matrix checks both relative branches at all 256 page
offsets and computes the 5–7 cycle local saving over all four carry
combinations. The exact emitted default, managed and VICE profiles
pass 393,216 paired native runs. These cover all word inputs in both
decimal settings and compare A/X/Y/P/SP, memory and ordered external
RAM accesses. Each measured native call saves 6–7 cycles. The managed
VICE plan checks two inputs that set opposite combinations of the
two carry bits.

All 302 corpus binaries match R94, including the 103 module and
placement controls. All 977 build tests, 849 host cases, 74 section
checks, 96 demos and both sample apps pass. VICE passes 126 fresh
steps, including the new managed plan. The 97 standard and 31 focused
inputs match prior executions.

[Calibration](optimization/round95-calibration.json) ·
[Managed calibration](optimization/round95-managed-calibration.json) ·
[Native checks](optimization/round95-native-verification.json) ·
[Branch placement](optimization/round95-branch-matrix.json) ·
[VICE checks](optimization/round95-vice-verification.json) ·
[Build verification](optimization/round95-build-verification.json)

## Shorter copy bounds check

The dynamic copy fast path currently rejects each base on or below
the last loaded page with two branches. Comparing with the first
page after the image and taking only BCC expresses the same test.
The hand-assembled version shrinks the matched page-crossing copy
from 509 to 505 bytes and saves 48 cycles across 18 calibration
cases. Compiler integration needs to account for the page threshold
when the layout moves, handle high-page arithmetic at the edge of
the address space and test the fallback for image aliases and
I/O addresses. The fast path must retain forward-copy behavior
for source and destination ranges that overlap in ordinary RAM. [Prototype results](optimization/round95-copy-guard-prototype.json)
