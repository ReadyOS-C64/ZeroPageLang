# Direct I/O through literal pointers

Round 60 lowers proved scalar dereferences through immutable literal
pointers to absolute,Y. The pointer base stays fixed for the low and high
access, and Y still takes the original values zero and one. This preserves
the target address, the low-before-high order, and the NMOS indexed dummy
read at a page edge. It also preserves byte stores' dummy reads when the
dummy and effective address coincide.

The pass starts from the typed declaration and matches actual initialized
storage and access packets. It proves the initializer dominates the uses
and checks the entire retained image for memory effects and address
observers. Numeric accesses and their possible dummy addresses must lie
outside movable storage. Other indirect accesses, pointer escapes,
unresolved effects, and module or placement boundaries keep their
existing lowering. Managed zero-page snapshots are admitted through the
exact counted loops and their declared extent.

The rewrite deletes the private pointer word and its initializer stores.
It retains any initializer register value used later, including X on
a branch that skips the access. The original scratch words, final CPU
state and word-read stack behavior are preserved. For a word store, the
captured low byte stays in A through pointer setup. The high-byte load
overwrites the intermediate N/Z before either flag is consumed.

| Workload | R59 → R60 PRG bytes | R59 → R60 Peddle cycles |
| --- | ---: | ---: |
| Page-edge transfer, host fixture | 318 → 260 | 423 → 317 |
| Immediate-arithmetic host fixture | 680 → 665 | 36,690 → 36,663 |
| Default standalone word transfer | 101 → 74 | 126 → 86 |
| Remapped standalone word transfer | 166 → 140 | 417 → 378 |
| Odd constant multiplication, 262 cases | 768 → 669 | 332,478 → 294,226 |
| Bounded reduction, 33 cases | 859 → 791 | 421,470 → 418,203 |

The standalone transfers include normal entry and return. The arithmetic
timings measure the benchmark routines with their I/O. Bounded reduction
retains one live initializer load before the call, accounting for two
bytes above the original counterfactual.

Independent Peddle QA covers 94 sources and 6,279 paired normal returns.
Forty-one images shrink, 52 retain exact output, and one retains its
original compile diagnostic. Direct callbacks match the address, value
and order of 25,265 effective target accesses and 18,026 target dummy
reads. The tests include an effective span above the image whose
wrong-page dummy address still lands inside the image. That access
keeps its existing lowering. A remapped VICE word transfer shrinks
from 319 to 252 bytes and passes all eight steps. The earlier
overlapping page-clone fixture now uses direct accesses for the
canaries and completion marker. Its regenerated VICE plan passes
all 24 steps. The 97 standard VICE plans and binaries match.

Across 294 same-source builds, the two changed PRGs save 73 bytes
combined. The other 292 PRGs, including 103 module and placement
controls, match byte for byte.

[Round comparison](optimization/round60-comparison.md) ·
[Verification](optimization/round60-build-verification.json)
