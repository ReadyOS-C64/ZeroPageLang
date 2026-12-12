# Eight-iteration multiply helper

R85 uses an eight-iteration helper when every incoming transfer
has a zero high byte in the right operand. The proof checks each
direct JSR and tail JMP in its source code section, with no alternate
entry into the operand setup. Mixed and unknown operands retain the
16-iteration helper. The pass also checks that all three scratch words
are disjoint, that no branch spans the edit, and that the loaded image
fits its declared bounds.

The eight-iteration helper shifts only the right low byte. After
eight iterations the left high byte holds the original left low
byte. LSR recovers the carry that the 16th shift would have
produced. STX clears that scratch byte using the loop counter,
which is already zero. The result loads leave A, X and flags in
the same state as the original. The helper uses no additional
hardware stack or scratch.

The replacement keeps the original padding test and its location.
The body grows by three bytes with resident scratch and two bytes
when both operands are in zero page. The code accounts for a maximum
of four bytes for mixed allocation.

| Dense byte multiply fixture | R84 | R85 | Difference |
| --- | ---: | ---: | ---: |
| PRG bytes | 624 | 627 | +3 |
| Host Peddle cycles | 1,471,448 | 869,336 | −602,112 |
| Full-entry Peddle cycles | 1,493,126 | 891,014 | −602,112 |

Two transfer sites account for 2,048 helper invocations in the
fixture. The other 301 corpus binaries match, including all 103
module and placement controls. All zero-page layouts, label sequences
and non-code section shapes match. The four matched calibration
builds reproduce their previous PRGs and 575 case measurements.

The exact resident and managed helpers pass 1,048,576 paired native
calls. The checks cover every left operand with four byte-factor
sweeps, both decimal modes, and all hardware stack-pointer values.
Each call saves 294 cycles with resident scratch and 256 cycles with
managed scratch. The managed VICE probe checks factors 255, 128 and
zero with a word input, including a page-crossing result store.
All 953 build tests, 849 host cases, 74 assembler section fixtures,
96 demos and both sample apps pass. The 97 standard and 35 previous
focused VICE inputs match previously executed binaries. Five fresh
VICE steps pass.

[Corpus comparison](optimization/round85-comparison.md) ·
[Exact fixture replay](optimization/round85-byte-multiply-sites.json) ·
[Native verification](optimization/round85-native-verification.json) ·
[VICE verification](optimization/round85-vice-verification.json)

## Next measurement

Oscar64's pinned runtime uses a register-held remainder and a sentinel
to count shifts. A prototype adapted to the ZeroPage ABI saves 6–38
cycles per resident helper call and 0–32 in managed zero page. It
adds five and four PRG bytes respectively on the measured builds.
The dense fixture's full-entry replay saves 51,200 more cycles.
The prototype passes 1,048,576 paired native calls and preserves
the same registers, flags and scratch words. Production still needs
to bound the padding change, verify branch spans and select a size
budget for the register variant.
[Pinned Oscar64 runtime](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/include/crt.c) ·
[Prototype evidence](optimization/round85-register-multiply-prototype.json)
