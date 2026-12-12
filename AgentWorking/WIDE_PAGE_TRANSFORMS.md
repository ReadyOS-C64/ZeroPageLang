# Complete-page read transforms

Round 57 keeps the 16-bit index in X/Y while a complete-page loop reads
a byte, optionally transforms it, and stores it. The pass matches the
existing unsigned loop header, initializer and unit backedge. It accepts
both the word-add and the generated INC backedges. A single page uses
absolute,Y for both accesses. Several pages advance the two biased
pointer highs when Y wraps.

The source proof supplies both fixed bases and covers the full effective
and dummy read addresses. The generated body retains the order of each
read, byte operation and write. It handles copies, add and subtract with
explicit carry initialization, and AND/OR/EOR. A direct operand must be
disjoint from the counter and any reused scratch. The low operation
already supplies the correct byte for AX bitwise expressions, so the
loop can keep X as the high counter and discard their high-byte cleanup.

The exit recreates the final counter, scratch, CPU state and original
pending hardware-stack byte. The multi-page loop reuses existing scratch
and restores the string pointer when it borrows it. A shared initial
pointer high uses one immediate load. No new zero-page claim or hardware
stack depth is required. Partial pages, intervening control effects and
counter-dependent operands keep their prior path.

| Workload | R56 → R57 PRG bytes | R56 → R57 Peddle cycles |
| --- | ---: | ---: |
| Five-page overlapping host transform | 517 → 516 | 149,009 → 30,124 |
| Existing two-output host transform | 1,003 → 1,012 | 424,409 → 315,741 |
| Standalone five-page transform, default | 164 → 161 | 152,397 → 29,670 |
| Standalone five-page transform, remapped | 231 → 208 | 150,132 → 29,935 |

The existing two-output fixture gains in its initial fill. Its fill uses
the previously unrecognized INC tail and saves 108,668 cycles at a cost
of nine PRG and loaded RAM bytes. The new overlap fixture has an exact
R56 baseline and catches read-after-write ordering errors after the loop.
The standalone measurements run through normal return with no hooks.

Independent Peddle verification covers 101 same-source pairs, including
52 exact controls. The normal and private-scratch runs match 147 loop
exits and 96,000 read/write pairs. A separate bus trace confirms 33,792
effective reads and ordered stores per compiler. All moved dummy reads
stay in the proved ordinary-RAM pages. Both fresh VICE probes pass with
remapped pointers. The 97 standard plan inputs and five other prior
focused inputs match their previously verified artifacts. The 313 matched
calibration inputs reproduce R56.

[Round comparison](optimization/round57-comparison.md) ·
[Standalone transform](optimization/round57-no-hook-transform.json) ·
[Verification](optimization/round57-build-verification.json)
