# Constant register transfers

Round 102 propagates literal bytes through TAX, TAY, TXA and TYA. It can
remove a transfer or immediate load when the destination already holds
the byte and any changed N/Z flags are dead. Calls, alternate entries
and section boundaries clear the facts. The original standalone layout
guard still applies.

The first candidate exposed a pass interaction. Removing LDA and TXA
left a shorter sequence that the uniform array-fill pass missed. The
revised matcher accepts either shape. The first word must establish A,
and each subsequent word must preserve that value. All three tic-tac-toe
layouts still use the paired indexed fill and save two further bytes.

| Core layout | R101 PRG bytes | R102 PRG bytes | R101 Peddle cycles | R102 Peddle cycles |
| --- | ---: | ---: | ---: | ---: |
| Default | 3,572 | 3,570 | 433,176 | 432,897 |
| Scalar | 3,295 | 3,293 | 419,567 | 419,549 |
| Scratch | 3,621 | 3,619 | 432,305 | 432,287 |

Across 302 builds, 32 PRGs shrink by 134 bytes in total. Thirty timed
cases get faster and two get slower, for a net saving of 675 Peddle
cycles. All 103 module and placement controls remain byte-identical.
Every build retains its zero-page allocation, non-code section sizes,
and label sequence.

The scratch bounded-relations fixture shrinks by nine bytes and adds
one cycle. The replay finds 11 additional taken branch page crossings
in the same copy loop and a net 10-cycle instruction saving.
The word-boundary comparison fixture shrinks by seven bytes and adds
ten cycles. Its replay shows 20 extra taken page crossings against a
10-cycle instruction saving.
All three matched calibration kernels and managed multiply reproduce R101.
The accepted compiler passed 985 compiler and runner tests, 849 host
cases, and 47 freshly executed VICE steps. The R103 baseline binds to
the accepted compiler and its measured corpus.

[Per-program deltas](optimization/round102-comparison.md) ·
[Branch replay](optimization/round102-bounded-relations-layout.json) ·
[Word-boundary replay](optimization/round102-word-boundaries-layout.json) ·
[Build verification](optimization/round102-build-verification.json)

## Multiply output stores

The matched odd-constant multiply still spends two instructions setting
and using a constant Y to store the two result bytes. A hand-assembled
times-ten tail uses direct absolute stores and saves two bytes and
1,048 cycles across 262 inputs. The production edit needs a dead-Y proof
and proof that the removed indexed dummy reads are harmless. The matched
output lies in RAM at $c118 and $c119. Keep indexed writes on I/O or
other addresses where a dummy read can be observed.

[Multiply-store prototype](optimization/round102-multiply-shift-prototype.json)
· [Round 103 implementation](FIXED_SHIFT_STORES.md)
