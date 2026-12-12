# Reuse Y to publish the fixed copy count

Round 112 uses Y for the low byte of the completed count. The short
loop increments Y once per byte. A 256-byte copy wraps Y to zero,
and the 257th write advances it to one. The zero-count path still
publishes zero via X. TYA supplies the same low-byte N/Z as the
previous reload. The scratch stores and final pointer calculation
remain in the same order.

| Layout | R111 → R112 PRG bytes | R111 → R112 Peddle cycles |
| --- | ---: | ---: |
| Default | 766 → 765 | 486,639 → 486,631 |
| KERNAL scalar allocation | 807 → 806 | 475,884 → 475,876 |
| KERNAL scratch allocation | 807 → 806 | 475,884 → 475,876 |

All three PRGs reproduce the measured prototype. The native matrix
checks 308 paired calls, 52 whole-program returns and 12 specialization
controls. The 1-, 2-, 255- and 256-byte cases save two cycles. The 257-byte
case spends those two cycles advancing Y after its last store. The
matched dynamic copy, multiply and reduction reproduce Round 111.

Three of 302 corpus builds shrink by three bytes and save 24 cycles
in total. The other 299 binaries are identical, including all 103
module and placement controls. Zero-page allocations and label
sequences match. Verification passed 992 compiler and runner tests,
849 host cases, 74 section checks, 96 demos, two sample apps and
eight report tests. VICE passed 27 fresh steps across three
fixed-copy checks. The 97 standard and 59 other focused inputs
matched saved runs.

[Per-program deltas](optimization/round112-comparison.md) ·
[Native fixed-copy replay](optimization/round112-native-fixed-copy.json) ·
[Build verification](optimization/round112-build-verification.json)

The next prototype writes Y directly to the low index slot. CPY #1
sets borrow for a zero low byte and DEY computes the low last index.
It saves one byte and ten cycles in each of three layouts. CPY and DEY
use binary arithmetic even when the decimal flag is set, so the
production rewrite should verify the binary identity under the existing
D-clear source ABI and keep machine-level decimal behavior outside
that proof. See the ordinary arithmetic contract in [ABI](../docs/abi.md).
[Last-index prototype](optimization/round112-fixed-exit-prototype.json)
