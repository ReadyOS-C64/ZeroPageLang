# Inline private functions with one direct call site

R76 replaces the sole direct call to an eligible private leaf with
its existing straight-line body. The caller keeps its argument
publication, and the callee's static-frame storage keeps its owner
and program lifetime. Assembly comments identify the source
function at the inlined site. The private entry, JSR, and RTS are
removed. Other label sequences stay in order.

Eligibility requires a closed image, a unique direct JSR, no
fallthrough into the original entry, and a straight-line body with
balanced private stack operations. The proof excludes stack-page
operands, stack-pointer instructions, indirect accesses, opaque
assembly and observed code addresses. Public exports, configured
ABI roots, software-stack programs, DLLs and loader or placement
images retain their callable entries. Each insertion consumes the
remaining byte budget of every relative branch it crosses.
The budget accounts for all earlier accepted insertions.

| Workload | PRG R75 → R76 | Peddle cycles R75 → R76 |
| --- | ---: | ---: |
| Matched odd multiplication, default | 486 → 462 B | 217,198 → 198,334 |
| Matched odd multiplication, declared KERNAL scratch | 512 → 488 B | 200,430 → 181,566 |
| Stack cleanup fixture | 438 → 426 B | 38,957 → 32,717 |
| All 301 same-source builds | 339,453 → 339,105 B | 8,731 fewer across 295 timed builds |

All 31 changed programs shrink and run faster. The pass removes 87
private call sites, and the other 270 PRGs match, including all 103
module and placement controls. Non-code section shapes, zero-page
layouts and claims match throughout the corpus. The original 239
programs total 296,968 → 266,142 bytes, a 10.4% reduction. None of
the 233 timed cases are slower than that original baseline.
Of the 90 prototype leaves, one has a configured ABI and two
follow trailing labels that the fallthrough proof declines.

Peak additional hardware stack falls from seven to five bytes for
default multiplication and from nine to seven for its managed
variant. Both configurations keep the same resident working data
and zero-page use. The managed image restores the same ten
borrowed bytes in all 262 seeded checks. Startup and teardown timing
match. Bounded reduction and page-crossing copy keep their exact
calibration binaries.

Reassembled exact emitted windows match across 13,762,560 paired
native runs at 105 sites, half with decimal mode set. The check
compares A/X/Y/P/SP, ordered data transfers and the 12-cycle
JSR/RTS saving. Stack writes stay within the original or inlined
temporary footprint. The independent small whole-program runner
matches 29 of 31 changed programs. The official suite covers both
cases that leave relocated addresses in zero-page pointer scratch.

All 928 build tests, 848 host cases, 74 assembler section fixtures,
96 demos and both sample apps pass. VICE passes 68 fresh steps
across the new managed multiplication probe and nine prior probes
whose code changed. Sixteen other focused probes and 97 standard
inputs match previously executed binaries. Earlier optimization
tests that require a real call use the pre-inlining checkpoint.

[Corpus comparison](optimization/round76-comparison.md) ·
[Native verification](optimization/round76-native-verification.json) ·
[Matched compiler measurements](optimization/matched-calibration-through-round76.md) ·
[VICE verification](optimization/round76-vice-verification.json)

## Next measurements

A local prototype holds the low byte in Y when an LDY or TAY
overwrites it before any read. It keeps PRG size and saves 14,934
cycles on default multiplication and 11,790 on the managed build.
It assembles in 25 corpus images. The 19 completed pairs save 3,348
cycles. Six pairs require the full runner or a more detailed
scratch comparison.

A second prototype streams the low and high results into their
existing volatile stores. It retains the indexed dummy reads and
the final high-byte scratch publication. On matched multiplication
it saves 16 bytes and 11,528 cycles with resident scratch, and 12
bytes and 10,480 cycles with managed scratch. The literal packet
appears in the matched benchmarks. The production version needs
proof that the delayed high-byte read is ordinary and disjoint
from the volatile destination.

Applying the store fusion first and the Y bridge to the remaining
packets gives 446 bytes and 175,016 cycles by default, and 476
bytes and 162,440 cycles with managed scratch. Both are prototypes.
[Follow-up measurements](optimization/round76-follow-up-prototypes.json)
