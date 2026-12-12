# Late dead-value cleanup

R81 runs the existing control-flow liveness proof on finalized
standalone static images. Earlier passes expose dead immediate
register loads, carry setup and flag refreshes. In this final pass,
literal absolute indexed LDA and STA read the specified X or Y
register. LDA writes N/Z and STA leaves flags unchanged. The
original indexed memory operations and their bus accesses remain.

The liveness proof checks every successor, with a read checked
before a write. It still stops at calls, returns and unknown
instructions. A branch or PHP can keep ORA #0 live after decimal
ADC or SBC. Code-address observers, opaque assembly, nonlinear
layouts, exported entries, explicit stack ABIs and placed or
relocatable modules keep their existing paths. The final image
guard uses the same branch targets and resident-address proof as
the other shortening passes.

| Matched calibration | PRG R80 → R81 | Peddle cycles R80 → R81 |
| --- | ---: | ---: |
| Odd multiplication, default | 429 → 409 B | 165,846 → 160,606 |
| Odd multiplication, managed scratch | 462 → 442 B | 154,056 → 148,816 |
| Bounded reduction | 670 → 668 B | 141,435 → 141,417 |
| Page-crossing copy | 509 → 509 B | 48,989 → 48,989 |

The calibration keeps the same resident working data, timed zero-page
addresses and peak hardware stack. The managed multiplier restores
the same ten borrowed bytes in all 262 seeded return checks.

The 302-program corpus saves 59 bytes and 77 Peddle cycles.
Thirty instructions disappear across 16 programs. All 16 get
smaller and faster. All zero-page layouts and non-code section
shapes match, and the 103 module and placement control binaries
remain identical. All three Tic Tac Toe core profiles are exact.

The native proof runs 393,216 paired calls on the actual assembled
multiplier, half in decimal mode. It compares A/X/Y/P/SP, relocated
resident data, RAM outside the loaded image and ordered external bus
accesses. The high store to $C200 still dummy-reads $C100 first in
the cross-page image. The focused VICE probe checks all six products
and the original input. Twelve earlier probes pass 80 fresh VICE
steps. The other 19 focused and 97 standard inputs match previously
executed binaries. All 944 build tests, 849 host cases, 74 assembler
section fixtures, 96 demos and both sample apps pass.

[Corpus comparison](optimization/round81-comparison.md) ·
[Removed instructions](optimization/round81-dead-values-sites.json) ·
[Native verification](optimization/round81-native-verification.json) ·
[VICE verification](optimization/round81-vice-verification.json) ·
[Default calibration](optimization/round81-calibration.json) ·
[Managed calibration](optimization/round81-managed-calibration.json)

## Next measurement

Read fixed, same-page words into A and X with two absolute loads.
The original Y-indexed loads read the same two addresses without a
page penalty. Keep Y=1 when live and refresh N/Z from A when observed.
The exact assembled prototype saves six bytes and 3,406 timed cycles
in each multiplier profile. It saves four bytes and 363 cycles in
bounded reduction. All 393,216 paired native multiplication calls
match their original outputs, flags and external bus accesses.
The copy input uses a different lowering path and is unchanged.
Production must prove the fixed access, stack observers and the
absence of alternate entries into the removed stack sequence.
[Prototype evidence](optimization/round81-fixed-word-load-prototype.json)
