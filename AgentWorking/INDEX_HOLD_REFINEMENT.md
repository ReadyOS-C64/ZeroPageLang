# Index hold refinement

Round 42 uses the emitter's actual field resolution to identify many-pointer
index expressions that can reuse the normal address path. A direct field or
constant length leaves the base scratch intact. Indirect field reads and calls
retain the holds from the round 41 repair. Valid unsigned casts inherit the
effect of their operand. With managed scratch or scalar allocation, the word
value keeps its stack hold to avoid enrolling a new `math_tmp` claim.

| Workload | PRG bytes before → after | Peddle cycles before → after |
| --- | ---: | ---: |
| Cast demo | 1,201 → 1,141 | 10,703 → 10,571 |
| Scalar cast fixture | 657 → 637 | 727 → 683 |
| Cold pointer word cast, scratch and scalar policies | 198 → 190 each | 338 → 318 each |

The two corpus cases recover their exact round 40 artifacts. The other 288
PRGs and measurements match round 41. All 290 label sequences and zero-page
policy records match, and all 103 saved module and placement controls retain
identical PRGs. The original 239 same-source builds now total 268,600 bytes,
down 28,368 bytes (9.6%) from the saved baseline.

The cold targeted controls preserve the physical claims and restored spans.
The rejected version added a two-byte scratch claim and took 76 more cycles
from a normal entry. A separate default-policy local word cast grows five
bytes and saves four direct-call cycles. The core's measured image and
zero-page footprint are identical to round 40. Whole-program stack peaks
remain unmeasured.

772 unit tests, the full host suite, 74 section fixtures, 96 demo builds, and
eight report tests passed. The integrated compiler reproduces the targeted
PRG, assembly, and label triples for all 96 original repair matrix cases,
14 independent controls, the changed-class and cold controls, and four
negative diagnostics. The targeted changed-class Peddle runs cover 240 paired
cases. The full VICE batch passed all 97 plans and 512 steps, including both
Tic Tac Toe apps and the module loading demos.

See [round 42 measurements](optimization/round42-comparison.md),
[verification](optimization/round42-build-verification.json), and
[memory breakdown](optimization/overall-memory-through-round40.md).
