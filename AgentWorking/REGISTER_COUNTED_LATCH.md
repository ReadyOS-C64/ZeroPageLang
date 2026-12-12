# X register counted loops

R99 keeps the index of eligible counted loops in X. TXA supplies the
original body value. INX and CPX replace the memory increment, reload
and compare. The loop continues to use the original labels and carries
the same compare flags through its backedge and normal exit.

The pass verifies the closed loop and its entry, checks that instructions
in the body leave X available, and checks whether the original N/Z flags
are observed before a kill. The normal exit must kill the old A and X
values. A private byte-returning function can return early with a different
X under its existing ABI. The removed capture write must have no other
use. The counter and capture slots still occupy their original storage.

| Core layout | R98 PRG bytes | R99 PRG bytes | R98 Peddle cycles | R99 Peddle cycles |
| --- | ---: | ---: | ---: | ---: |
| Default | 3,603 | 3,582 | 465,590 | 449,210 |
| Scalar | 3,326 | 3,305 | 452,021 | 436,650 |
| Scratch | 3,652 | 3,631 | 464,720 | 448,298 |

Three of 302 PRGs changed. The corpus saves 63 bytes and 48,173 Peddle
cycles, with the other 299 PRGs byte-identical. All 103 module and placement
controls match, and every build retains its label sequence, non-code
section sizes and zero-page allocation. The saved calibration PRGs match R98.

All 981 compiler and runner tests, 849 host cases, 74 section checks, 96 demos
and both sample apps passed. The 97 standard and 48 focused VICE inputs match
their prior executions. A fresh VICE run of the optimized tic-tac-toe fixture
passed five steps, including assertions on the final outcome, move count and
both histories. The same PRG passed all 42 assertions under Peddle.

[Per-program measurements](optimization/round99-comparison.md) ·
[Original baseline](optimization/round3-before-to-round99.md) ·
[Build verification](optimization/round99-build-verification.json) ·
[VICE verification](optimization/round99-vice-verification.json)

## Next measured target

The `winner` loop still reads three board cells and stores all three before
checking for a mismatch. A hand-assembled short-circuit sequence passes all
42 Peddle assertions and saves nine bytes and 25,915–27,005 cycles across
the three core layouts. It can skip reads, so implementation needs an
ordinary RAM and alias proof for the board argument, as well as proof for
capture stores and surviving flags. Use all-cell and early-mismatch cases.

[Cell comparison prototype](optimization/round99-winner-cell-prototype.json)
