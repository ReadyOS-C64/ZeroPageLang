# Rotate the high byte in private scratch during word multiplication

R75 uses the memory-rotate form seen in Oscar64's matched
multiplication listing. A holds the low byte across consecutive
ASLs and a private RAM byte holds the high byte across ROLs. The
final ADC or SBC loads that high byte directly after saving the low
result. The original ALU instructions, carry setup and final
stack transfer preserve A/X/Y/P/SP in binary and decimal modes.

The pass requires a terminal, contiguous instruction sequence,
a proved ordinary two-byte input and a distinct compiler scratch
word. A scratch byte qualifies only when every existing read
follows a write in the same straight-line block. A label, call,
branch or scope boundary invalidates that proof. The original
packet has no later scratch read before return, and the source
and image guards exclude opaque code and address observers.
The pass reuses a resident byte or an existing allocator claim.

With resident scratch, three consecutive shifts pay for the spill
and high-byte reload and save 13 cycles. With an allocated zero-page
byte, two shifts save two bytes and 10 cycles, and three shifts save
five bytes and 18 cycles. The application keeps its existing
allocation, reservations and restore snapshot.

| Workload | PRG R74 → R75 | Peddle cycles R74 → R75 |
| --- | ---: | ---: |
| Matched odd multiplication, default | 486 → 486 B | 224,010 → 217,198 |
| Matched odd multiplication, declared KERNAL scratch | 526 → 512 B | 215,102 → 200,430 |
| Private leaf coalescing fixture | 265 → 265 B | 5,060 → 4,644 |
| All 301 same-source builds | 339,481 → 339,453 B | 1,382 fewer across 295 timed builds |

Two corpus programs shrink and two retain their size with faster
code. The other 297 PRGs match, including all 103 module and
placement controls. All 301 label sequences, physical zero-page
layouts and policy records match. The original 239-program
comparison remains at 266,322 bytes versus 296,968 before
optimization because the four changed programs joined the corpus
after that baseline.

The default calibration keeps eight resident working bytes, two
touched zero-page bytes and seven peak hardware-stack bytes.
The managed calibration keeps 12 resident working bytes,
eight zero-page bytes touched in the timed routine and nine peak
hardware-stack bytes. Both managed builds claim and restore the same
10 bytes. All 262 seeded workspace checks pass on normal return in
each build. Startup and teardown cycles match across the two managed
builds. Bounded reduction and page-crossing copy keep their exact
calibration binaries.

Native verification reassembles the exact PRGs with byte-neutral
labels and checks 2,752,512 paired runs across 21 emitted sites,
half in decimal mode. It checks registers, flags, input reads,
stack state, write destinations and per-site cycle savings.
All 925 build tests, 848 host cases, 74 assembler section fixtures,
96 small demos and both sample apps pass. VICE passes 12 fresh
steps across the managed multiply and refreshed private-leaf
probes. The other 23 prior probes and 97 standard inputs match
previously executed binaries.

[Corpus comparison](optimization/round75-comparison.md) ·
[Native verification](optimization/round75-native-verification.json) ·
[Default calibration](optimization/round75-calibration.json) ·
[Managed calibration](optimization/round75-managed-calibration.json) ·
[VICE verification](optimization/round75-vice-verification.json)

## Next measurement

Oscar64 inlines the private arithmetic helpers in the matched
multiplication workload. A prototype removes six single-call leaf
boundaries from both ZeroPage calibration images. The default
image falls 486 → 462 bytes and 217,198 → 198,334 cycles. The
managed image falls 512 → 488 bytes and 200,430 → 181,566 cycles.
All 262 cases per profile match outputs, port operations and
endpoint state. Across the wider corpus, 33 trial images assemble
with 360 bytes saved, and 30 paired runs save 8,508 cycles.
Three pairs require a runner that can resolve relocated zero-page
pointers or finish a program without a test pass hook. Production needs private
entry, stack and branch-span proofs.
