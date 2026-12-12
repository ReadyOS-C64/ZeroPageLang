# Indexed reads followed by stores

Round 56 reuses the paired-store scratch proof for an indexed byte read
followed by a complete indexed store. The first read uses absolute,Y
when the index high byte is fixed. With a multipage span it prepares
the biased pointer and leaves the low index in Y. The following store
overwrites both compiler scratch words and restores the state its caller
can observe.

The intervening code can push the loaded byte directly, add or subtract
with explicit carry setup, or apply a bitwise operation. The matcher
keeps the emitted balanced AX stack transfers when byte bitwise results
use that path. Arithmetic and logical operands can be immediate or an
owned direct byte. The proof checks the byte and both source words
against the actual resident and zero-page scratch addresses. A call,
another memory access, or an unexpected instruction ends the match.

The source replay checks raw effects across the complete program. It
visits both operands of subtraction and bitwise operations without using
their result to prove an address or control value. The address proof
covers the effective load and the NMOS wrong-page read on carry. The
rewrite uses the same hardware-stack operations and zero-page claims.

| Workload | R55 → R56 PRG bytes | R55 → R56 Peddle cycles |
| --- | ---: | ---: |
| Host transform with checks after the loops | 1,021 → 1,003 | 452,594 → 424,409 |
| No-hook transform, default | 265 → 247 | 319,829 → 291,644 |
| No-hook transform, managed | 318 → 304 | 309,724 → 286,659 |

The new permanent host transform seeds two unaligned buffers, uses
ordinary source reads and stores in the hot loop, and checks boundary
values and canaries after it. Its exact R55 measurement is frozen in the
extended R56 baseline. The existing 291 R55 PRGs remain byte-identical.
The no-hook results run through normal return and independently check
all 2,560 output bytes under both memory policies.

Independent Peddle tests cover 52 same-source pairs, including 34
selected and 18 exact controls. The 102 paired normal entries compare
197,616 load, gap and store observations. The physical trace matches
15,430 effective loads and 15,430 ordered stores per compiler. All
15,232 extra wrong-page reads match the predicted ordinary RAM
addresses. The fresh remapped VICE run verifies both the single-page
absolute load and the multipage indirect load with 14 memory
assertions. All 97 standard plans and five prior focused inputs match
their previously verified artifacts. The 313 matched calibration
inputs reproduce R55.

[Round comparison](optimization/round56-comparison.md) ·
[No-hook transform](optimization/round56-no-hook-transform.json) ·
[Verification](optimization/round56-build-verification.json)
