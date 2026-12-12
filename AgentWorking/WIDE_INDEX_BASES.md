# Wide indexed address setup

Round 52 reduces the cost of a 16-bit index into a fixed ordinary-RAM byte
buffer. The pass replays supported source effects from `main` through private
leaf functions, recording the base and observed unsigned index range for each
pointer and index pair. It matches the exact finalized indirect load/store
sequence before substituting immediate base bytes. A page-aligned base needs no
low-byte addition. A single known index high byte and carry allow an immediate
effective high byte.

The rewrite preserves both scratch pairs, the effective memory operation, the
hardware stack, and A, X, Y and status flags at the end of each matched window.
It claims no new zero page. Unknown control, aliases to the loaded image, raw
effects outside ordinary RAM, visible routine entries, incompatible storage,
and unsupported source effects prevent the proof. The finalized image bound
uses assembler sizes without interpreting directives as symbol references.
This avoids treating the managed snapshot's `.fill` as a reference to a
function named `fill`.

| Fixture | R51 → R52 PRG bytes | R51 → R52 Peddle cycles |
| --- | ---: | ---: |
| Default wide index | 1,103 → 1,059 | 583,739 → 541,755 |
| KERNAL scratch | 1,147 → 1,103 | 572,805 → 530,309 |
| KERNAL scalars | 1,147 → 1,103 | 572,805 → 530,309 |
| Default, unequal low base bytes | 1,103 → 1,079 | 583,739 → 555,323 |
| Managed, unequal low base bytes | 1,147 → 1,123 | 572,805 → 543,621 |

The first three rows use the permanent corpus inputs. The last two use the
independent variant with bases `$60fd` and `$68fe`. Each 44-byte or 24-byte
PRG reduction is an equal reduction in loaded RAM. The copy, bounded reduction,
and constant multiplication calibrations reproduce their R51 PRGs and timings.
The wide fixture follows the pointer and word-index cases in Oscar64's
[`loopindexrebasetest.c`](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/autotest/loopindexrebasetest.c).

### Typed replay correction

Independent tests found that a Boolean with source value 256 can arrive as
zero at a declaration, argument, or return boundary. An earlier R52 compiler
used the source value to select the store address. A pointer moved through a
byte local exposed the same missing representation check. Two counterexamples
also reproduced on R51 fixed copy. A Boolean local selected the wrong fixed
source, and an inferred byte return incorrectly carried a full word, hiding a
later count of 258.

Both proof modes now enforce storage and ABI boundaries. They truncate byte
values, reject noncanonical Boolean values and incompatible pointer shapes,
and apply the declared return width before using a call result. Six formerly
failing cases run correctly on the repaired compiler. A valid narrowing byte
argument still optimizes.

### Verification

The independent R52 matrix covers 20 source pairs, including eight exact
fallbacks, and 34 paired normal entries. Peddle matches 274,980 CPU, scratch
and memory-access observations. All 13 previously specialized fixed-copy
images reproduce exact R51 bytes, preserving their 308 paired call results.
Of the 12 former fixed-copy fallback controls, nine are byte-identical.
The three others keep their guarded copy and receive wide-index immediates
in its fallback loop. A separate Peddle trace checks those three images.

A fresh VICE run uses remapped pointer scratch at `$24` and `$28`, an
unaligned write spanning `$63ff` to `$6400`, and an aligned 513-byte
fill. All eight memory assertions and the launch pass. All 97 standard VICE
plans and binaries match the prior verified inputs.

[Round comparison](optimization/round52-comparison.md) ·
[Verification](optimization/round52-build-verification.json)
