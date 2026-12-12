# Remove redundant stack and register saves

R78 removes an adjacent PHA/PLA when the preceding instruction
already sets N/Z from A. In other cases it replaces the pair with
ORA #0, keeping the flag refresh and saving five cycles. This
distinction matters after NMOS decimal ADC or SBC.

When a save and restore surround an immediate LDX, the pass
moves LDX ahead of a proved A producer that reads neither X nor
N/Z. The producer restores N/Z itself or the pass adds ORA #0
after decimal-capable arithmetic. A TAY/TYA pair also needs a
later Y overwrite before any read. The stack observer and closed
image checks reject opaque code, public interfaces and programs
that can observe the removed stack byte.

| Same-source workload | PRG R77 → R78 | Peddle cycles R77 → R78 |
| --- | ---: | ---: |
| Tic Tac Toe core, default | 3,974 → 3,972 B | 478,592 → 470,773 |
| Tic Tac Toe core, scalar allocation | 3,659 → 3,657 B | 465,065 → 457,086 |
| Tic Tac Toe core, scratch allocation | 3,985 → 3,983 B | 477,416 → 469,478 |
| Matched odd multiplication, default | 462 → 456 B | 183,400 → 178,946 |
| Matched odd multiplication, managed | 488 → 482 B | 169,776 → 165,322 |
| Matched bounded reduction | 674 → 670 B | 141,708 → 141,435 |
| All 301 same-source builds | 339,105 → 338,991 B | 24,645 fewer across 295 timed builds |

All 19 changed programs shrink and run faster. The other 282
PRGs match, including all 103 module and placement controls.
The 301 label sequences, zero-page claims and non-code section
shapes match. The original 239 programs now total 296,968 →
266,094 bytes. The default Tic Tac Toe core takes 50.4% fewer
cycles than its original baseline.

The removed push/pull executes 1,134 times in each game core
configuration, saving 7,938 instruction cycles. A relocated
taken branch adds 119 cycles in the default image, and the
managed scalar initialization branch saves another 41. The
scratch profile has no layout timing change. Each profile
uses two fewer loaded bytes, with the same working storage
and peak hardware-stack depth.

The matched multiplication and reduction runs keep the same
resident working data, zero-page use and measured peak hardware
stack. The managed multiplier restores all ten borrowed bytes in
262 seeded checks. Page-crossing copy keeps its exact binary.

Exact reassembled windows match across 19,398,656 paired
executions at 74 sites, half with decimal mode set. The native
check varies incoming carry independently and verifies A/X/P/SP,
the applicable Y result, ordered operand reads and stack writes.
The independent whole-program runner matches 18 changed fixtures.
The official host suite covers the remaining fixture with
relocated zero-page pointer values.

All 934 build tests, 848 host cases, 74 assembler section
fixtures, 96 small demos and both sample apps pass. VICE
passes 74 fresh steps across 11 probes. The other 17 focused
inputs and 97 standard inputs match prior verified binaries.
The copied-array assertion was rebound from the PRG that
actually ran its previous plan.

[Corpus comparison](optimization/round78-comparison.md) ·
[Core memory](optimization/round78-core-memory.json) ·
[Core layout effects](optimization/round78-core-layout.json) ·
[Native verification](optimization/round78-native-verification.json) ·
[VICE verification](optimization/round78-vice-verification.json)

## Next measurement

The word-store prototype streams low/high results through
their existing volatile stores for all six matched outputs.
It covers paired ADC/SBC, a final ASL/ROL, and the final masked
sum. The default image moves from 456 to 429 bytes and
178,946 to 165,846 cycles. The managed image moves from 482
to 462 bytes and 165,322 to 154,056 cycles. Both preserve
ordered indexed port transfers, including dummy reads. The
12 exact emitted prototype sites pass 3,145,728 paired native
executions, half in decimal mode. Production still needs to
prove the output and its dummy-read addresses are disjoint
from the high operands and scratch. [Prototype measurements](optimization/round78-word-store-prototype.json) ·
[Prototype native verification](optimization/round78-word-store-prototype-native.json)
