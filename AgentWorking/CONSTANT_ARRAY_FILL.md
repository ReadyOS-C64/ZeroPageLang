# Constant word-array fills

R98 compacts consecutive word initializers when both lanes contain the same
constant byte. The late pass checks X at entry, matches each emitted store
against its static object, and requires a single contiguous RAM span. Two
adjacent array fields can share a fill. Mixed values and runtime expressions
keep the normal lowering and validation. Each fill leaves the original A,
X, Y, status, stack and scratch word at its exit. The existing whole-image
guard covers address observers, module and placement layouts.

Short runs use straight-line stores. At six words the paired indexed loop
beats the original setup even with zero-page scratch and a crossing branch.
The loop uses a descending half-width index and stores twice per iteration,
so its signed branch covers up to 128 words. The native Peddle replay checks
256 old/new pairs across small and maximum spans, zero and nonzero bytes,
resident and zero-page scratch, carry and decimal modes, and sentinels on
both sides of a destination that crosses a page.

| Core layout | R97 PRG bytes | R98 PRG bytes | R97 Peddle cycles | R98 Peddle cycles |
| --- | ---: | ---: | ---: | ---: |
| Default | 3,882 | 3,603 | 468,418 | 465,590 |
| Scalar | 3,567 | 3,326 | 453,554 | 452,021 |
| Scratch | 3,893 | 3,652 | 465,298 | 464,720 |

Across 302 builds, seven PRGs shrink by 825 bytes in total. All seven run
faster, saving 5,017 Peddle cycles. The other 295 PRGs match. All 103 module
and placement controls are byte-identical. Every image retains its non-code
section sizes, zero-page allocation and existing label sequence. Three images
gain one fill-loop label apiece.

The separate VICE constructor probe shrinks from 664 to 505 bytes. It
executes the fill twice with a nonzero byte and checks the first and last
words plus the adjacent runtime field. The 97 standard and 47 prior focused
VICE inputs match their executed PRGs. All 980 compiler and runner tests,
849 host cases, 74 section-marker checks, 96 demos and both sample apps pass.
The saved multiply, reduction and copy calibration PRGs match R97. The
managed multiply retains its working RAM, zero-page restoration and peak
stack.

[Per-program measurements](optimization/round98-comparison.md) ·
[Original baseline](optimization/round3-before-to-round98.md) ·
[Native fill replay](optimization/round98-native-fill-proof.json) ·
[VICE constructor proof](optimization/round98-vice-array-fill.json)

## Next measured target

The tic-tac-toe `boardFull` and `winner` loops keep the counter in RAM and
stage a second copy for the source capture. Both bodies leave X available
in the prototype. Replacing the counter increment and reload with INX and
CPX and forwarding the index into A saves 14 bytes and 15,266–16,305 cycles
across the three layouts. The prototypes pass all 42 assertions per image.
Production selection still needs proofs for each entry, call, exit and
capture use, including original carry and N/Z consumers.

A separate prototype indexes the two nine-byte fills that remain in the
constructor path. It saves 22–34 bytes and costs 3,788–9,538 cycles across
the three core layouts. Keep the straight-line stores for these hot runs.

[Register counter prototype](optimization/round98-index-prototype.json) ·
[Byte-fill tradeoff](optimization/round98-byte-fill-prototype.json)
