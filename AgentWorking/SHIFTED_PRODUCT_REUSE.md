# Reuse a shifted operand across constant products

R91 keeps a shifted word across adjacent constant products that
use the same source and compiler scratch. TAX saves the shifted
low byte in X. The existing scratch byte holds the high part.
The next product retrieves the low byte with TXA and runs only
any additional shifts. A chain with a longer shift publishes the
extended low byte in X before its product arithmetic so the
following product can reuse it.

The matcher checks the repeated loads, shift pairs and carry setup.
The straight-line interval must keep X, the source word and the
scratch word stable. Fixed indexed stores must stay in external RAM
and use Y. Direct resident writes require a disjoint cell. Labels,
calls, unknown aliases and address-observing layouts prevent the
rewrite. The first ADC or SBC establishes the same flags before
they can be read. At the end of the chain, the compiler reloads the
original high operand into X when any path could observe it.

| Matched odd constant multiply | R90 PRG bytes | R91 PRG bytes | R90 Peddle cycles | R91 Peddle cycles |
| --- | ---: | ---: | ---: | ---: |
| Default | 364 | 345 | 143,052 | 134,668 |
| Managed scratch | 402 | 375 | 132,572 | 119,734 |

The default image shares `8*x` between the 7x and 9x products.
The managed image carries `4*x` from 5x to 7x, extends it to
`8*x`, and carries that word into 9x. Choosing just the first
managed pair saved 12 bytes and 5,502 cycles. The full chain saves
27 bytes and 12,838 cycles across the same 262 cases. Resident
working RAM, zero-page use and peak stack match R90. All managed
cases restore the same ten borrowed zero-page bytes.

The exact emitted routines pass 393,216 paired native runs across
the default, managed and VICE inputs. The sweep covers every word
input in both decimal modes and compares A/X/Y/P/SP, mapped data,
RAM outside the images and ordered external RAM reads and writes.
The default profile saves 32 cycles per call and both managed
profiles save 49. The matched bounded reduction and page-crossing
copy reproduce R90. All 302 corpus PRGs match R90, including the
103 module and placement controls.

All 967 build tests, 849 host cases, 74 assembler section checks,
96 demos and both sample apps pass. VICE passes 50 fresh steps,
including the managed chain and eight affected prior probes.
The 97 standard and 33 other focused inputs match earlier runs.

[Calibration](optimization/round91-calibration.json) ·
[Managed calibration](optimization/round91-managed-calibration.json) ·
[Native checks](optimization/round91-native-verification.json) ·
[VICE checks](optimization/round91-vice-verification.json) ·
[Build verification](optimization/round91-build-verification.json)

## Matched compiler measurements

| Workload | ZeroPage R91 bytes / cycles | Oscar64 -Os bytes / cycles | Stock Prog8 bytes / cycles |
| --- | ---: | ---: | ---: |
| Odd constant multiply | 345 / 134,668 | 349 / 91,383 | 522 / 183,662 |
| Bounded reduction | 639 / 128,493 | 463 / 138,045 | 743 / 396,345 |
| Page-crossing copy | 509 / 48,989 | 226 / 105,630 | 373 / 203,431 |

The same frozen workload inputs and output oracle apply to each
compiler. Timing covers the benchmark routine and its internal
calls. PRG bytes include the launcher and load address.
[Frozen comparator measurements](../build/compiler-calibration-agent/competitor-measurements.json)

## Reuse the shifted high register

The first product in the same multiply workload already leaves
the high byte of `2*x` in X. The next product can load the
original low byte and shift it once, then reuse X for the high
byte. The managed variant copies X to its existing high scratch
for the next rotate. No extra temporary store is needed.

This hand-assembled variant changes the default profile from
345 to 338 bytes and 134,668 to 131,524 cycles. The managed
profile changes from 375 to 370 bytes and 119,734 to 117,376
cycles. Both pass 262 source-oracle cases and 131,072 paired
native runs. Integration needs proof that the first product
preserves the reaching X and that the second packet's suffix
overwrites any flag changed by recomputing the low byte.
[Prototype evidence](optimization/round91-shift-bridge-prototype.json)
