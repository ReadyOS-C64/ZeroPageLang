# Direct high-byte loads for word addition and subtraction

R74 extends the direct-load shift pass to paired word ADC and SBC.
The former sequence loads the high byte into X and transfers it into
A after the low operation. The new sequence loads the high byte
into A at that point, saving one byte and two cycles per execution.
The original CLC or SEC and both arithmetic operations remain in
place. Carry, borrow, overflow, and the pending stack byte have the
same results in binary and decimal mode.

The matcher needs one ordinary two-byte object on the left and
proves each right operand independently. It accepts byte immediates,
resident objects and verified parameter claims. A mixed direct low
operand and immediate high operand therefore qualifies. The moved
read crosses an ordinary operand read and the original stack push.
The closed-image guard and contiguous packet requirement protect
alternate entries, placement, external addresses and public ABIs.

| Workload | PRG R73 → R74 | Peddle cycles R73 → R74 |
| --- | ---: | ---: |
| Word math fixture | 1,017 → 1,003 B | 1,421 → 1,387 |
| Bounded reduction fixture | 1,108 → 1,105 B | 30,623 → 30,363 |
| Matched bounded reduction | 675 → 674 B | 141,756 → 141,708 |
| All 301 same-source builds | 339,543 → 339,481 B | 1,008 fewer across 295 timed builds |

All 25 smaller programs run faster. The other 276 PRGs match,
including all 103 module and placement controls. Label sequences,
zero-page policy records and physical claims match in all 301 builds.
The 239 original programs total 296,968 → 266,322 bytes, a 10.3%
reduction. Odd multiplication and page-crossing copy keep their
exact calibration binaries. The three calibrations retain the
same working storage, zero-page use and measured peak stack.

The exact native test reassembles all changed images with byte-neutral
packet labels, then compares 8,650,752 pairs across 66 actual sites.
Half run with decimal mode set. It checks A/X/Y/P/SP, stack data,
operand transfers and the two-cycle difference. The separate small
whole-program runner matches 23 changed fixtures. The main host suite
covers the string hook and the fixture that leaves a relocated
zero-page pointer, which the small runner cannot compare directly.

All 922 build tests, 848 host cases, 74 assembler section fixtures,
96 small demos and both sample apps passed. VICE passed 24 fresh
steps across the new arithmetic probe and two changed prior probes.
The other 21 prior probes and 97 standard VICE inputs match their
previously executed binaries.

[Corpus measurements](optimization/round74-comparison.md) ·
[Original baseline comparison](optimization/round3-before-to-round74.md) ·
[Native verification](optimization/round74-native-verification.json) ·
[Calibration](optimization/round74-calibration.json) ·
[VICE verification](optimization/round74-vice-verification.json)

## Next measurement

Oscar64's matched multiplication listing rotates the high byte in
memory while A holds the low byte. In a prototype on the frozen
ZeroPage benchmark, reusing an existing private resident byte for two
three-shift leaves keeps the PRG at 486 bytes and lowers cycles from
224,010 to 217,198. Using one additional zero-page byte for four
leaves brings it to 472 bytes and 209,338 cycles. Both runs match the
262 output cases and volatile port traces. The zero-page trial used
an isolated address and needs a real allocator claim before shipping.
The terminal-leaf census finds 17 literal matches. A separate census
finds only four direct word logical bridges. [Prototype results](../build/opt-after/round74/next-shift-memory/replay.json)
