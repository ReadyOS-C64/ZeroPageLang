# Register-held byte multiplier

R86 keeps the remaining bits of the proved-byte right operand in
A. SEC and ROR seed a sentinel that shifts out after eight rounds.
On the add path X holds the remainder while A forms the two result
bytes. This removes the memory shift of the right operand and the
loop-counter decrement from every iteration. The tail clears both
scratch operands and recovers the original carry. The result loads
restore N/Z.

SEC takes one byte less than the old LDX immediate. The padding
conditions and fill use the counter helper's virtual PC. They
therefore emit the same jump and number of padding bytes. The
prefix before the new loop branch is long enough to put the
repeated branches on the same page, including when a padded
helper starts at the last byte of the preceding page.

An exhaustive 64tass check covers every page offset with all eight
resident and zero-page scratch combinations. All 2,048 pairs retain
the padding width and on-page branch targets. Growth is exactly
four bytes when the right operand is in zero page and five with a
resident right operand. The compiler can select the counter helper
when the image limit or the new private label prevents the rewrite.

| Dense byte multiply fixture | R85 | R86 | Difference |
| --- | ---: | ---: | ---: |
| PRG bytes | 627 | 632 | +5 |
| Host Peddle cycles | 869,336 | 818,136 | −51,200 |
| Full-entry Peddle cycles | 891,014 | 839,814 | −51,200 |

The other 301 corpus binaries match, including all 103 module and
placement controls. All prior source labels, zero-page layouts and
non-code section shapes match. One private loop label is added in the
changed fixture. All four matched calibration builds reproduce the
previous PRGs and 575 case measurements.

The exact emitted helpers pass 1,048,576 paired native executions.
The checks cover all left operands, four factor sweeps, both decimal
modes and all stack-pointer values. Each call saves 6–38 cycles with
resident scratch and 0–32 cycles with managed scratch, depending on
the number of set bits in the factor. Registers, flags, stack and
scratch contents match at return. The fresh managed VICE probe and
the rebound prior probe pass ten steps. The 97 standard and 35 other
focused inputs match previously executed binaries. All 954 build
tests, 849 host cases, 74 assembler section fixtures, 96 demos and
both sample apps pass.

[Corpus comparison](optimization/round86-comparison.md) ·
[Native verification](optimization/round86-native-verification.json) ·
[Padding matrix](optimization/round86-padding-matrix.json) ·
[VICE verification](optimization/round86-vice-verification.json)

## Next measurement

The two-phase sentinel prototype processes the right operand one
byte at a time. It skips the second phase when the high byte is
zero and reuses consumed right scratch to recover the original
carry. Three actual word fixtures save 5,239–24,096 full-entry
cycles for 30 additional PRG bytes each. All 655,360 paired native
calls agree at return. Sampled byte factors save 283–315 cycles and
word factors save 73–133 cycles with resident scratch.
Production needs a measured size budget and a padding bound for
the longer setup and second phase.
[Prototype evidence](optimization/round86-word-register-prototype.json)
