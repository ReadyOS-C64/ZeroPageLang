# Paired indexed stores

Round 53 removes address setup from the first of two adjacent generated
wide-index byte stores. The second setup writes both compiler pointer
scratch pairs before any code reads the first setup's scratch. The pass
accepts an immediate pending byte or the emitted high-byte extraction
between the stores. A label, call, branch, or unproved memory operation
breaks the pair. The second store keeps its full setup, including when a
third store follows.

The bounded source replay from round 52 proves the first base and unsigned
index range. The finalized assembly proves that the compiler scratch pairs
are disjoint from the source words used by the stores and their intervening
value computation. This covers both resident storage and numeric zero-page
aliases after allocation.

The first store loads the low index into Y. With a fixed index high byte,
it uses `STA absolute,Y` on the rebased address. Across multiple index
pages, it initializes the pointer low byte to the fixed base low byte and
adds only the index high byte to the pointer high byte. The indexed
instruction handles the low-byte carry. Both paths retain the original
pending byte on the hardware stack until the same PLA. The second store
reestablishes X, Y, carry, overflow, and both scratch pairs before they can
be observed. The effective write addresses, byte values, and ordering
are preserved, including overlapping destinations. NMOS indexed-store
dummy reads can land on a different page, so the proof bounds those
addresses in ordinary RAM above the resident image as well.

| Fixture | R52 → R53 PRG bytes | R52 → R53 Peddle cycles |
| --- | ---: | ---: |
| Default wide index | 1,059 → 1,018 | 541,755 → 516,154 |
| KERNAL scratch | 1,103 → 1,068 | 530,309 → 508,549 |
| KERNAL scalars | 1,103 → 1,068 | 530,309 → 508,549 |

The three builds save 111 bytes of PRG and loaded RAM. The pass introduces
no zero-page claims and leaves hardware-stack use in the rewritten windows
unchanged. The copy, bounded reduction, and constant multiplication
calibrations reproduce round 52 across 313 matched cases.

Independent Peddle runs cover 18 changed images including both overlap
directions, equal destinations, remapped scratch, distinct indices, and a
three-store sequence. A bus trace on 16 of those images compares 10,814
first-store and second-store pairs per compiler. All writes and second-store
reads match. The 5,347 changed first-store dummy reads remain on the proved
RAM pages. Eighteen guard and control images reproduce the prior PRG,
assembly, and map contents apart from the output path.

The VICE plan checks the direct and multipage stores in one build with
remapped scratch at `$24` and `$28`. It waits for the final witness store,
then checks each page crossing, both witness outputs and surrounding
canaries. The launch and 16 memory assertions passed.

[Round comparison](optimization/round53-comparison.md) ·
[Verification](optimization/round53-build-verification.json)
