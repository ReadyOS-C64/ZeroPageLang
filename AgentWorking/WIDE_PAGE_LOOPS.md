# Wide indexed page loops

Round 54 replaces the per-element address setup, word increment, and
comparison in two-store byte loops over complete pages. The compiler
matches the finalized immediate initializer, unsigned comparison, two
store sequences, and unit backedge. The source replay supplies the fixed
pointer bases and unsigned index spans. The physical storage check proves
the index and base words disjoint from the scratch being reused.

The single-page form uses two absolute,Y stores. The multi-page form
keeps the high index in X and advances two pointer highs when Y wraps.
It uses the allocated index scratch for the first pointer when that word
is in zero page. Otherwise it borrows the string pointer and preserves
its previous bytes in resident index scratch. The second destination uses
the existing indirect pointer. The body keeps the original store order,
including when both pointers overlap or are equal.

The proof bounds the indexed dummy reads as well as the effective writes.
It rejects alternate control entries and relative branches that cross the
rewrite, and preserves the original source labels. The exit restores the
final index, the last effective pointer, the captured last index, the
original A/X/Y and status flags, and the original final pending stack byte.
The rewrite allocates no new memory and uses the same peak hardware-stack
depth. Partial pages, unknown bases, and other loop shapes use the existing
code. The single-page form also handles the emitted low and high index
byte expressions.

| Wide-index fixture | R53 → R54 PRG bytes | R53 → R54 Peddle cycles |
| --- | ---: | ---: |
| Aligned default | 1,018 → 945 | 516,154 → 345,860 |
| Aligned KERNAL scratch or scalars | 1,068 → 966 | 508,549 → 338,727 |
| Unequal unaligned default | 1,032 → 963 | 525,882 → 350,992 |
| Unequal unaligned KERNAL scratch or scalars | 1,082 → 984 | 518,021 → 344,884 |

The first two rows cover the three corpus builds. They save 277 bytes
of PRG and loaded RAM in total. The other two rows are independent
variants using `$60fd` and `$68fe`. The matched copy, bounded reduction,
and constant multiplication calibrations reproduce R53 across 313 cases.
The standalone repeated three-page and one-page test has no host hooks.
It shrinks from 423 to 388 PRG bytes and falls from 244,674 to 42,732
cycles through normal return under the default policy.

The independent Peddle matrix covers 41 same-source compiler pairs.
All 28 changed builds shrink, and the 13 controls reproduce their previous
PRG, assembly, and map contents apart from the output path. The 70 paired
normal entries and 12 additional seeded scratch runs match 156 loop exits
and 147,456 ordered stores against the source oracle. A separate
microcycle trace checks 53,248 writes per compiler and verifies that all
20,566 changed dummy reads stay within the proved RAM pages.

The focused VICE run checks a whole-page absolute store pair and a
two-page indirect pair with remapped scratch. The launch and 16 memory
assertions pass. The R53 focused probe also passes on R54 with the
multipage loop's partial final page. All 97 standard VICE plans and
input binaries reproduce their previous verified inputs.

[Round comparison](optimization/round54-comparison.md) ·
[Verification](optimization/round54-build-verification.json)
