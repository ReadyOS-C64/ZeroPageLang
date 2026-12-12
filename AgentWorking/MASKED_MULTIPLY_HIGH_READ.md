# Remove overwritten high-byte loads from masked word products

The final mask/capture packet contains a direct high-byte LDX, a
low-byte LDA, a literal AND, and a stack bridge that clears X. The LDA
overwrites N/Z before any consumer. The bridge overwrites X before
the two original capture writes. The compiler can drop the first LDX
when both bytes resolve to one ordinary resident object or to a
verified two-byte zero-page parameter claim.

The read removal runs after both the range-specific multiply pass
and the general stack-bridge fold. The first integration ran inside
the range pass and missed three builds whose bridge is simplified
later. The final pass keeps the low read, PHA/PLA, both capture writes,
and every original label. It declines unclaimed aliases and uses the
existing image and ABI guards. The volatile access that may have
initialized an eligible local remains at its original width.

| Same-source workload | PRG bytes R70 → R71 | Peddle cycles R70 → R71 |
| --- | ---: | ---: |
| Masked ranges | 513 → 495 | 2,372 → 2,288 |
| Private leaf coalescing | 272 → 266 | 5,132 → 5,124 |
| Odd multiplication fixture | 1,591 → 1,582 | 7,770 → 7,746 |
| Odd multiplication, scalars | 1,493 → 1,487 | 7,773 → 7,755 |
| Odd multiplication, scratch | 1,532 → 1,523 | 7,631 → 7,607 |
| Standalone odd multiplication | 500 → 491 | 229,774 → 226,630 |

Five of 301 corpus builds shrink and run faster, saving 48 bytes and
158 cycles across the measured runs. The other 296 images match,
including all 103 module and placement controls. All label sequences
and physical zero-page layouts match. The standalone odd multiplication
saves 12 cycles per input over 262 cases. Its loaded image drops
from 498 to 489 bytes. The eight resident working bytes, two touched
zero-page bytes and seven added hardware-stack bytes match. The
other two calibration binaries match exactly.

The direct Peddle callback proof covers 26 actual emitted sites with
106,496 paired windows, half with D set. It checks full RAM and
endpoint registers, and verifies that exactly one high-byte read
disappears while every remaining data/stack transfer matches. The
scalar VICE probe retains both cross-page volatile reads and checks
the two outputs. The earlier scratch and private-leaf probes also
pass on refreshed binaries. All 914 build tests and 848 host cases
pass.

[Corpus measurements](optimization/round71-comparison.md) ·
[Native bus proof](optimization/round71-native-verification.json) ·
[Calibration](optimization/round71-calibration.json) ·
[VICE proof](optimization/round71-vice-verification.json)
