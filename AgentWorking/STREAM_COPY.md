# Guarded page-indexed byte copy

Round 50 recognizes a private forward copy loop with byte-pointer formals, an
unsigned word count, and a word index that starts at zero. It uses Y as the
byte offset and advances the two pointer high bytes when Y wraps. This avoids
rebuilding both 16-bit effective addresses on every iteration. Oscar64 uses
the same page loop for larger native copies. [Oscar64 native copy lowering](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/NativeCodeGenerator.cpp#L9135)

The guard requires at least two bytes. For each span, the base page must lie
beyond the page containing the last byte of the final image, including the
managed zero-page lifecycle data. Adding the count high byte plus one bounds
the highest page the copy and its NMOS dummy reads can touch. The guard rejects
carry and pages at or above `$8000`. Both effective and dummy addresses are
therefore in ordinary RAM outside the image, frame storage, and hardware
stack. Forward reads and writes retain their order, including overlapping
spans. The old loop handles small counts, unknown banks, image aliases, wrap,
and device space. Public functions, volatile operands, loaders, DLLs, explicit
placements, software stack and retained inline assembly keep their old path.

The fast path saves the existing string-pointer pair and restores it before
returning. It reconstructs the final source index, the last effective target,
the last index scratch and the equal-count loop exit registers and flags.
The final compiler also guards against user functions whose static frame names
can collide with the generated labels. A focused assembler regression reproduces
the original collision and verifies the final PRG matches round 49.

| Matched copy over 18 cases | PRG bytes | Peddle cycles |
| --- | ---: | ---: |
| ZeroPage R49 | 344 | 284,070 |
| ZeroPage R50 | 509 | 48,989 |
| Stock Prog8 | 373 | 203,431 |
| Oscar64 `-Os` | 226 | 105,630 |

Round 50 cuts 82.8% of the matched copy's cycles and adds 165 PRG bytes.
The `$60fe` to `$68fd` 257-byte case takes 4,895 cycles, down from 30,950.
Zero- and one-byte calls add 19 cycles each. The timed routine touches four
zero-page bytes, up from two, by using both existing pointer pairs. The
additional hardware stack peak rises from five to six bytes.

Three of 291 corpus builds grow by 491 PRG bytes combined and run faster.
The default copy fixture grows 760 → 925 bytes and falls from 567,706 to
489,598 cycles. Both managed variants grow 799 → 962 bytes and fall from
553,877 to 478,841 cycles. The other 288 programs and timings match round 49.
All physical zero-page layouts match, with the scratch benefit score growing
by two in each managed copy map. All 103 module and placement controls and
the original 239-build cohort match round 49.

The final build passes 832 unit tests, 838 host cases, 74 section fixtures,
96 demos, two sample apps, and eight report tests. Independent native checks
cover 450 complete paired returns across nine zero-page configurations,
including remapped pointers and formals placed in zero page. They check
ordered effective and dummy accesses, overlap, protected image and stack
aliases, CIA and ROM, the 6510 CPU ports, wrap, and guard boundaries. Eleven
source controls match their old PRGs. All 97 standard VICE inputs reproduce
prior runs. A fresh real-ROM VICE run also checks a 257-byte copy across page
boundaries using remapped pointers, including the returned address and both
destination canaries.

[Round comparison](optimization/round50-comparison.md) ·
[Calibration](optimization/round50-calibration.json) ·
[Verification](optimization/round50-build-verification.json)
