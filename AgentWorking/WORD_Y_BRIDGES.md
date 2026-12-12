# Use Y for the pending low byte of a word operation

R77 replaces PHA/PLA with TAY/TYA around selected high-byte
arithmetic, logical operations, shifts and immediate X loads.
The high operation retains its operands. The first high-byte load
or transfer overwrites the N/Z flags set by TAY, and TYA restores
the same low byte and N/Z as PLA. Carry, overflow and decimal
behavior follow the original instructions. Each bridge saves three
cycles and releases its temporary hardware-stack byte.

The pass requires a straight-line Y overwrite before any read of
Y. Labels, control transfers and unknown operands stop the proof.
Memory operands in the bridge must resolve to ordinary storage or
an allocated zero-page byte. The image and source checks also
reject stack observers. Pinned 64tass encoding tests distinguish
literal zero-page indexed operations, which wrap within page zero,
from forced absolute modes and absolute-only Y modes.

| Workload | PRG R76 → R77 | Peddle cycles R76 → R77 |
| --- | ---: | ---: |
| Matched odd multiplication, default | 462 → 462 B | 198,334 → 183,400 |
| Matched odd multiplication, declared KERNAL scratch | 488 → 488 B | 181,566 → 169,776 |
| Oscar64-inspired SoA fixture | 1,446 → 1,446 B | 11,061 → 10,917 |
| All 301 same-source builds | 339,105 → 339,105 B | 999 fewer across 295 timed builds |

Forty-three bridges change across 13 corpus programs. Every changed
program runs faster. All 301 linked maps and physical label addresses
match after normalizing output paths. The other 288 PRGs match,
including all 103 module and placement controls. Bounded reduction
and page-crossing copy keep their exact calibration binaries.

Default multiplication keeps eight resident working bytes and two
touched zero-page bytes. Its peak additional hardware stack falls
from five to four bytes. The managed build keeps 12 resident
working bytes and eight zero-page bytes touched in the timed
routine. Its peak falls from seven to six bytes. The same ten
borrowed bytes are restored in all 262 seeded checks for both
builds. Managed startup and teardown timings match.

Exact reassembled native windows pass 24,117,248 paired executions
at 92 emitted sites. Every seed runs with both incoming carry
values and both decimal settings. The check covers A/X/P/SP,
ordered operand reads, the Y value at the end of each packet and
the three-cycle difference. The old packet writes one private
stack byte and the new packet writes zero. An independent scan
checks each later Y overwrite. All 13 changed corpus programs
also match in the independent whole-program runner.

All 931 build tests, 848 host cases, 74 assembler section fixtures,
96 demos and both sample apps pass. VICE passes 61 fresh steps
across the new managed probe and eight changed prior probes.
Eighteen other focused probes and 97 standard inputs match
previously executed binaries.

[Corpus comparison](optimization/round77-comparison.md) ·
[Native verification](optimization/round77-native-verification.json) ·
[Default calibration](optimization/round77-calibration.json) ·
[Managed calibration](optimization/round77-managed-calibration.json) ·
[VICE verification](optimization/round77-vice-verification.json)

## Next measurements

Moving an immediate X load ahead of an A-producing instruction
removes the save when the producer refreshes N/Z and reads no X.
The same prototype replaces adjacent PHA/PLA with ORA #0. It
saves 66 bytes across 24 corpus trial images and 17,777 cycles
in 23 completed pairs. Each of three Tic Tac Toe core policies
saves 5,670 cycles with the same PRG size. The matched multiplier
saves six bytes and 4,454 cycles with either policy.

The separate word arithmetic/store fusion now accepts both
stack and Y transfers. It saves 16 bytes and 8,384 cycles on
the default matched multiplier, and 12 bytes and 7,336 cycles
on the managed build. Both pairs preserve all 6,812 logged
volatile port operations, including the indexed dummy reads.
Production still needs the high-byte operand and output alias
proof. Combining the two prototypes produces 440 bytes and
170,562 cycles by default, and 470 bytes and 157,986 cycles
with managed scratch. [Follow-up prototypes](optimization/round77-follow-up-prototypes.json)
