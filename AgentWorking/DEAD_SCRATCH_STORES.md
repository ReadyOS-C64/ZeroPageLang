# Overwritten pointer and multiply scratch stores

R84 tracks both bytes of `zeropage_ptr_tmp`, the high byte of
`zeropage_ptr_value`, and the high byte of `zeropage_mul_lhs`.
The reverse walk keeps the last store to each byte in a block.
It resolves compiler-owned resident objects, the compatibility
pointer pair and managed zero-page claims. Numeric and named aliases
clear the proof for the affected byte. Indirect accesses, control
transfers and alternate entries stop the overwrite proof.

When a store is removed, the final liveness pass removes any dead
initializer loads. Its literal LDX absolute,Y model reads Y and
writes X and N/Z. The original loads and stores to application
addresses keep their bus access order and page-crossing reads.

| Matched calibration | PRG R83 → R84 | Peddle cycles R83 → R84 |
| --- | ---: | ---: |
| Odd multiplication, default | 388 → 374 B | 151,960 → 147,244 |
| Odd multiplication, managed scratch | 426 → 414 B | 141,480 → 137,288 |
| Bounded reduction | 664 → 656 B | 141,054 → 140,724 |
| Page-crossing copy | 509 → 509 B | 48,989 → 48,989 |

Six of 302 corpus images shrink and run faster. They lose 24
stores and 18 register or flag instructions, saving 90 bytes and
162 cycles. The remaining 296 binaries match, including all 103
module and placement controls. All 302 label sequences, zero-page
layouts and non-code section shapes match.

The three actual multiplier profiles pass 393,216 paired native
calls, half with decimal mode set. Registers, flags, relocated
resident data, RAM outside the loaded image and ordered external
bus accesses agree. The crossing input and output retain both
dummy reads. The managed profile restores ten borrowed bytes in
all 262 seeded runs and retains the same peak stack.

All 951 build tests, 849 host cases, 74 assembler section fixtures,
96 demos and both sample apps pass. The fresh VICE probe and 18
changed prior probes pass 119 steps. The 97 standard inputs and
16 other focused inputs match previously executed binaries.

[Corpus comparison](optimization/round84-comparison.md) ·
[Removed instructions](optimization/round84-dead-scratch-sites.json) ·
[Native verification](optimization/round84-native-verification.json) ·
[VICE verification](optimization/round84-vice-verification.json)

## Next measurement

Run eight rounds of the generic multiply loop when the right
operand is proved to fit in a byte. Eight left shifts leave the
original low byte in the high scratch cell. LSR on that cell
reconstructs the original 16-round carry, then the tail clears
the cell. This preserves both scratch operands and all flags.

The exact dense-byte fixture has two eligible transfer sites
and executes 2,048 helper calls. Its full-entry Peddle replay
goes from 1,493,126 to 895,110 cycles and adds five PRG bytes.
Native checks cover 131,072 paired calls in binary and decimal
modes and save 292 cycles per call. The production proof must
verify the zero high byte at every helper entry, retain the
word path in mixed programs, and enforce a code-size tradeoff.
[Prototype evidence](optimization/round84-byte-multiply-prototype.json)
