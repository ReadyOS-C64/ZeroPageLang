# Fixed-address word loads

R82 replaces the closed fixed word-load sequence with an absolute
LDA for the low byte and a direct LDX for the high byte. When the
word crosses a page, LDX uses the original absolute,Y base with
Y=1. It makes the same dummy read before reading the high byte.
The rewrite keeps Y=1 when needed and uses ORA #0 when later code
observes the original low-byte N/Z.

The pass requires a contiguous packet within one code section and
uses the closed-image and private-stack checks. The fixed word and
any dummy-read address must be visible ordinary RAM outside the
resident image. Each replacement removes the transient PHA/PLA.
It saves 2–6 bytes and 9–13 cycles per execution, depending on the
live outputs and the addressing mode. The pass blocks earlier
liveness queries from depending on the original instructions in a
packet it has replaced.

| Matched calibration | PRG R81 → R82 | Peddle cycles R81 → R82 |
| --- | ---: | ---: |
| Odd multiplication, default | 409 → 403 B | 160,606 → 157,200 |
| Odd multiplication, managed scratch | 442 → 436 B | 148,816 → 145,410 |
| Bounded reduction | 668 → 664 B | 141,417 → 141,054 |
| Page-crossing copy | 509 → 509 B | 48,989 → 48,989 |

Six loads across three of 302 corpus images save 22 bytes and 64
cycles. Four loads cross a page. Each changed image shrinks and
runs faster. The 103 module and placement controls match exactly.
All non-code section shapes and zero-page layouts match. The
calibrations retain the same peak stack and resident working data.
The managed multiplier restores the same ten borrowed zero-page
bytes in 262 seeded return checks.

Native Peddle runs 393,216 paired calls on exact full benchmarks.
The crossing input reads $C2FF, dummy-reads $C200 and reads $C300.
The crossing output still dummy-reads $C100 before writing $C200.
An independent 131,072-pair packet test verifies the live-flag
variant. It uses byte-neutral labels and a stop immediately after
the real packet. It verifies physical A/X/Y/P/SP, all RAM outside
the image except the single inactive spill byte, and ordered bus
accesses. The same flags hold in both decimal modes.

The focused VICE probe verifies six products and the preserved
page-crossing input. Twelve earlier probes pass 72 fresh steps.
Twenty other focused probes and 97 standard inputs match previously
executed binaries. All 947 build tests, 849 host cases, 74 assembler
section fixtures, 96 demos and both sample apps pass.

[Corpus comparison](optimization/round82-comparison.md) ·
[Rewritten loads](optimization/round82-fixed-word-load-sites.json) ·
[Native verification](optimization/round82-native-verification.json) ·
[Live flags proof](optimization/round82-live-flags-native.json) ·
[VICE verification](optimization/round82-vice-verification.json)

## Next measurement

Remove earlier writes to the high byte of private pointer-value
scratch when a later store overwrites it before any possible read.
The exact assembled prototype keeps all external stores and the
terminal scratch value. Five stores are dead in each multiplication
profile. The default profile saves 15 bytes and 5,240 cycles. The
managed profile saves 10 bytes and 3,930 cycles. All 393,216 paired
native calls reproduce the final data, flags and bus accesses.
The production proof needs the physical scratch address, disjoint
memory operands and an unconditional later overwrite.
[Prototype evidence](optimization/round82-dead-high-store-prototype.json)
