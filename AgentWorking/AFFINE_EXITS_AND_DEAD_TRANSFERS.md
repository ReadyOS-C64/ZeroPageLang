# Shorter affine exits and dead register transfers

R89 restores the grouped affine index directly from X, which holds
the unconsumed remainder. The exit comparison guarantees C=0 and
X below three. Adding the complemented remainder to the original
count gives the original multiplication capture, `count-X-1`, and
sets carry because an entered group consumed at least three terms.
`ADC #0` then publishes the consumed index. When no capture is
needed, setting carry before the first add produces the index
directly. The generated code subsequently rebuilds the failed loop
header and restores the same flags, Y, stack and frame contents.

The standalone late CFG pass now removes TAX, TAY, TSX, TXA and TYA
when every path kills both the destination and N/Z before reading
them. Calls, exits, unresolved control flow, address observers and
nonlinear layouts keep their existing conservative treatment. TXS
remains outside the candidate set. The early CFG pass stays limited
to its previous candidates. The word multiply ABI unit now checks
actual exported return paths with observable A/X results.

| Workload | R88 PRG bytes | R89 PRG bytes | R88 Peddle cycles | R89 Peddle cycles |
| --- | ---: | ---: | ---: | ---: |
| Rolled reduction fixture | 372 | 370 | 21,980 | 21,970 |
| Grouped reduction fixture | 674 | 664 | 14,184 | 14,144 |
| Counted struct byte copy | 442 | 441 | 3,261 | 3,197 |
| Matched bounded reduction, 33 cases | 648 | 642 | 128,910 | 128,691 |

Sixteen corpus binaries shrink by 50 bytes and save 366 Peddle
cycles. They contain 40 removed transfers and two shortened grouped
exits. The other 286 binaries match, including the 103 module and
placement controls. All 302 label sequences, physical zero-page
layouts and non-code section shapes match. The three other
calibration profiles reproduce their previous binaries and timings.
The bounded reduction uses six fewer loaded bytes and the same
working RAM, zero page and peak hardware stack.

The exact reduction routines pass 508,000 paired native calls over
nine profiles. The tested entered groups save 7–8 cycles and the
tested entered rolled kernels save two. On the grouped calibration,
counts below three take an extra cycle from a relocated branch
crossing a page. The previous six-cycle cost for a zero-low-bias
one-trip rolled loop is now four cycles against R87. A separate
131,072-call sweep checks the exact emitted word-store routine at
all word inputs in both decimal modes. It saves six cycles per
call with identical registers, flags, RAM and all 1,966,080 reads
and writes in the external RAM window.

All 959 build tests, 849 host cases, 74 section-marker checks, 96
small demos and both sample apps pass. Fresh VICE executes 65 steps
across eight affected input images. The 97 standard and 32 focused
input images match earlier runs. The final compiler reproduces the
VICE artifacts after the ABI unit test correction.

[Corpus comparison](optimization/round89-comparison.md) ·
[Reduction checks](optimization/round89-native-verification.json) ·
[Transfer checks](optimization/round89-native-transfers.json) ·
[VICE checks](optimization/round89-vice-verification.json) ·
[Build verification](optimization/round89-build-verification.json)

## Fixed-store prototype

With Y=1, `STA base-1,Y` has the same effective address and dummy
read as `STA base,Y` with Y=0 when the low address byte is nonzero.
A fixed-store packet can establish Y=1 before its low store and
remove INY. If Y is already one and the original N/Z are dead,
the packet can also omit LDY. Leave the high store unchanged.
The hand-assembled prototype checks the address relation over
65,280 addresses and replays both 262-case multiplication profiles.

| Odd constant multiply profile | R89 PRG bytes | Prototype bytes | R89 Peddle cycles | Prototype cycles |
| --- | ---: | ---: | ---: | ---: |
| Default | 374 | 364 | 147,244 | 143,052 |
| Managed scratch | 414 | 402 | 137,288 | 132,572 |

Across 262,144 paired calls from SYS to RTS, all word inputs and
both decimal modes agree on registers, flags, stack, RAM and the
ordered reads and writes in `$c000–$cfff`, including dummy reads.
The prototype leaves the arithmetic and high-store page crossing
unchanged. [Prototype evidence](optimization/round89-fixed-store-prototype.json)
