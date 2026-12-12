# Aligned page range selectors

Round 55 folds the finalized unsigned word comparisons for a half-open,
page-aligned range feeding a byte-literal selector. Both bounds must read
the same ordinary resident word. For a single page, one CPX compares the
word high byte to the page number. For several complete pages, both
comparisons share one load of the high byte. The low byte cannot affect
membership in either case.

The replacement preserves both literal loads and every existing label.
The final SEC preserves the carry set by the original Boolean retest
against zero. The selected LDA supplies the original A, N and Z, the
retained load supplies X, and the rest of the processor state is
unchanged. The rewrite claims no memory and touches no stack bytes.

The pass checks the finalized control graph, source image observations,
and physical ownership of the two-byte read. The placement scanner can
prove the absence of an image observer directly. For dynamic indices
that the placement scanner cannot bound, closed source replay may prove
that all raw accesses stay away from the image. An outside reference to
any relocated label, a partial boundary, incompatible operand storage,
or an unrecognized instruction sequence leaves the original path.

| Workload | R54 → R55 PRG bytes | R54 → R55 Peddle cycles |
| --- | ---: | ---: |
| Wide index, default | 945 → 887 | 345,860 → 302,853 |
| Wide index, KERNAL scratch or scalars | 966 → 908 | 338,727 → 296,743 |
| No-hook transform, default | 323 → 265 | 361,813 → 319,829 |
| No-hook transform, managed | 376 → 318 | 351,708 → 309,724 |

The first two rows account for all three corpus changes. Each saves 58
loaded bytes. The transform reads two 1,280-byte input buffers, applies
the selected literals and writes two output buffers. Its measurement runs
through normal return and checks all 2,560 output bytes. Both exact R55
PRGs reproduce the independently measured candidate images. The 313
matched copy, reduction and constant-multiplication cases reproduce R54.

Independent Peddle tests compare 46,272 selector exits across 570 paired
program runs. They match the CPU and stack state and check that the
selector leaves zero page and the input word untouched. Five compiled
leaf selectors match across 339,840 inputs and status combinations.
Ten fallback programs reproduce their prior PRG, assembly, and map
contents apart from the output path. Signed ordered comparisons retain
their existing diagnostic.

A fresh remapped VICE run checks both a one-page selector and a
three-page selector, including the bytes just inside and outside each
range. The launch and 12 memory assertions pass. The 97 standard VICE
plans and input binaries reproduce their previously verified inputs.

[Round comparison](optimization/round55-comparison.md) ·
[No-hook transform evidence](optimization/round55-no-hook-transform.json) ·
[Verification](optimization/round55-build-verification.json)
