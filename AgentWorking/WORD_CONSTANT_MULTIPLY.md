# Word constant multiplication

Round 47 uses the cheaper of binary and signed-digit shift, add and subtract
sequences for small 16-bit literal factors. Oscar64's native backend uses the
same arithmetic identities for factors such as three, five, seven and nine.
The planner caps each emitted recipe at 35 bytes, including any operand capture.
Stable nonvolatile scalar bindings supply the original word directly. Computed,
volatile and indexed operands are evaluated once and captured in the existing
multiply left-hand word. Indexed updates retain their prepared address. The
shared multiply helper and its other scratch cells leave the image when the
last reference disappears. Explicit assembly references, DLLs and explicit
placements retain their prior lowering.

The 291 same-source builds save 454 PRG bytes in total. Eleven shrink and
279 match. `scalars_typed_calls` grows from 808 to 816 bytes and saves 8,000
cycles. All 12 changed programs run faster. Of the original 239 builds, 122
are smaller, 110 match and seven are larger. Total PRG size is 266,828 bytes,
down 30,140 bytes (10.1%). All 103 module and placement control PRGs match
round 46.

| Matched native workload | Cases | ZeroPage R46 PRG / cycles | ZeroPage R47 PRG / cycles | Prog8 stock PRG / cycles | Oscar64 `-Os` PRG / cycles |
| --- | ---: | ---: | ---: | ---: | ---: |
| Odd constant multiplication | 262 | 822 / 1,545,276 | 768 / 332,478 | 522 / 183,662 | 349 / 91,383 |
| Bounded reduction | 33 | 963 / 2,230,833 | 859 / 421,470 | 743 / 396,345 | 463 / 138,045 |
| Page-crossing copy | 18 | 370 / 374,247 | 370 / 374,247 | 373 / 203,431 | 226 / 105,630 |

The two arithmetic workloads save 78.5% and 81.1% of their timed cycles.
Reduction takes 6.3% more cycles and 116 more PRG bytes than stock Prog8 in
this calibration. The ZeroPage routines touch two zero-page bytes across
each workload's timed calls in both rounds. The launcher is included in the
PRG sizes. The routine timings include normal return and use the same RAM
inputs and result checks.

Both managed allocation policies release four claimed zero-page bytes in
each corpus arithmetic fixture. The focused direct factor-three probe releases
six borrowed bytes and shrinks its loaded image plus claimed zero page from
177 to 55 bytes. The indexed probe releases four and shrinks the same measure
from 209 to 171 bytes. The image counts include any save/restore snapshot.
The three Tic Tac Toe core images and measurements match round 46.

821 unit tests, 838 host cases, 74 section fixtures, 96 demo builds, two app
builds and eight report tests pass. Six normal-entry probes verify the result,
normal return, stack balance and caller and BASIC canaries. Independent Peddle
QA checks 408,576 paired native calls, including all word inputs for six
factors, volatile bus accesses and balanced indexed updates. The loss of the
generic multiply helper makes the existing stride-by-four helper profitable
in REU materialization, so the two assembly tests now check that call.
The changed REU range demo passed a fresh VICE run, and the other 96 VICE
plans and binary inputs reproduce previously executed runs.

[Round comparison](optimization/round47-comparison.md) ·
[Cumulative comparison](optimization/round3-before-to-round47.md) ·
[Calibration](optimization/round47-calibration.json) ·
[Corpus invariants](optimization/round47-corpus-invariants.json) ·
[Tic Tac Toe memory](optimization/round47-tictactoe-memory.json) ·
[Verification](optimization/round47-build-verification.json)
