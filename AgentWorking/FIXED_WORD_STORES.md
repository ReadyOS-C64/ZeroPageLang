# Fixed indexed word stores

R90 makes both bytes of eligible fixed word stores use Y=1. When
the low-byte address has a nonzero low byte, decrementing its
absolute indexed operand stays on the same page. The effective
address and the NMOS 6510's dummy read both match the original
store with Y=0. The high store keeps its original operand and
page-crossing behavior. The rewrite preserves A, X, Y, carry
and overflow at the packet exit.

When a straight-line reaching value proves Y is already one,
the compiler omits LDY only if the late CFG proves the original
N/Z are dead. The backwards proof accounts for index setup
already removed from later packets. Labels and calls reset the
reaching value. Page starts, MMIO, alternate entries and layouts
whose addresses are observable keep the existing lowering.

| Workload | R89 PRG bytes | R90 PRG bytes | R89 Peddle cycles | R90 Peddle cycles |
| --- | ---: | ---: | ---: | ---: |
| Odd constant multiply, default | 374 | 364 | 147,244 | 143,052 |
| Odd constant multiply, managed | 414 | 402 | 137,288 | 132,572 |
| Bounded reduction | 642 | 639 | 128,691 | 128,493 |
| Page-crossing copy | 509 | 509 | 48,989 | 48,989 |

The two multiply calibrations each include 262 inputs. Both PRGs
match the hand-assembled R89 prototype exactly. The new code
uses the same resident working RAM, zero-page bytes and peak
stack. All 262 managed cases restore the ten borrowed bytes and
reproduce the prior startup and teardown timings. The reduction
calibration also retains its working RAM, zero-page use and stack
depth across all 33 cases.

Three other corpus builds shrink by seven bytes and save 14
cycles in total. The other 299 binaries match, including all
103 module and placement controls. All 302 label sequences,
physical zero-page layouts and non-code section shapes match.

The exact default, managed and boundary builds pass 393,216
paired native runs. Each sweep covers every word input in both
decimal modes and compares A/X/Y/P/SP, non-code sections, RAM
outside the images, and ordered reads and writes in
`$c000–$cfff`. The boundary build checks the low dummy read at
`$c1ff`, the high dummy read at `$c100` before writing `$c200`,
and both dummy reads of the word that starts at `$c300`.

All 965 build tests, 849 host cases, 74 assembler section checks,
96 demos and both sample apps pass. VICE passes 153 fresh steps,
including the new managed boundary probe and 21 affected prior
probes. The 97 standard and 19 other focused inputs match
previously executed images.

[Corpus comparison](optimization/round90-comparison.md) ·
[Default calibration](optimization/round90-calibration.json) ·
[Managed calibration](optimization/round90-managed-calibration.json) ·
[Native checks](optimization/round90-native-verification.json) ·
[VICE checks](optimization/round90-vice-verification.json) ·
[Build verification](optimization/round90-build-verification.json)

## Shared shifted operand prototype

The odd-multiply calibration emits the same three left shifts for
the adjacent `7*x` and `9*x` products. Both already hold the
shifted high byte in the same scratch cell. The hand-assembled
prototype holds the shifted low byte in X during the first pair
of stores and takes it back with TXA for the second product.
It removes the second load, scratch initialization and three
rotates. The next product overwrites X before reading it.

| Profile | R90 PRG bytes | Prototype bytes | R90 Peddle cycles | Prototype cycles |
| --- | ---: | ---: | ---: | ---: |
| Default | 364 | 345 | 143,052 | 134,668 |
| Managed scratch | 402 | 387 | 132,572 | 125,236 |

The prototype agrees with the independent result oracle in 524
calibration cases. It also matches the registers, flags, RAM and
external bus traces in 262,144 paired native calls. At 345 bytes,
the default prototype is four bytes smaller than the frozen
Oscar64 build for this workload. It still uses 43,285 more
cycles. Integration must recognize equivalent generated packets,
prove X dead after the second one, and prove that the source and
scratch remain stable across the first packet's output stores.

[Prototype evidence](optimization/round90-rotate-share-prototype.json) ·
[Frozen Oscar64 measurement](../build/compiler-calibration-agent/competitor-measurements.json)
