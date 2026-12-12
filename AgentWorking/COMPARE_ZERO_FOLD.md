# Fold redundant accumulator comparisons against zero

An immediately preceding LDA, AND, ORA, EOR, PLA, TXA or TYA
sets N/Z from the resulting accumulator byte. An adjacent CMP #0
leaves A and those two flags as they were and sets C. The late
pass replaces CMP #0 with SEC when carry may be observed. It
removes the comparison when the control-flow query proves carry
overwritten before any read. The query includes deletions already
selected later in the same image.

The producer's instruction and original access remain. The matcher
requires an adjacent instruction in code, which prevents an entry
label from bypassing the producer. The shared layout and typed
address-observation checks guard shrinking. The pass runs after
counted-copy rewriting and preserves the existing module, loader,
placement, export and ABI paths.

ADC and SBC are excluded from the producer set. In NMOS decimal
mode they can leave N/Z based on an intermediate value. For example,
decimal $99 + 1 yields an accumulator of $00 while CMP #0 and a
naive SEC still produce different N/Z. The independent CPU matrix
checks 229,376 instruction-packet pairs, half with decimal mode set,
with explicit failure checks for complete endpoint state and data
and stack access order. See
[counterfactual and CPU evidence](../build/r68-bool-latch-agent/README.md).

| Same-source workload | PRG bytes R67 → R68 | Peddle cycles R67 → R68 |
| --- | ---: | ---: |
| Tic Tac Toe core default | 4,045 → 4,013 | 502,005 → 494,286 |
| Tic Tac Toe core scalars | 3,730 → 3,698 | 489,100 → 480,911 |
| Tic Tac Toe core scratch | 4,056 → 4,024 | 499,947 → 493,156 |

The three standalone calibration images remain byte-identical.
The remapped VICE probe shrinks from 192 to 189 bytes. Its five
steps check both literal return paths through the carry-preserving
fold and a branch through the carry-dead deletion.

Across 301 builds, 51 shrink by 322 bytes combined and save
23,142 Peddle cycles across their measured runs. Twenty-three
run faster and 26 have the same timing. Two smaller images
take slightly longer because relocation puts taken branches
across a page boundary. The far REU range test takes one extra
cycle and the switch scalar test takes two. In the other 250
builds the binaries match exactly, including all 103 saved
module and placement controls. Label sequences and physical
zero-page layouts match throughout.

All 904 build tests, 848 host cases, 74 section fixtures, 96
demos, two sample apps and eight report tests pass. The existing
literal-pointer test now checks the retained initializer load
before SEC and its branch. A fresh VICE run of the changed R66
probe passes all 11 steps.
Independent Peddle replay covers all 51 changed images and 3,072 machine
windows, including 1,536 with decimal mode set. Fresh stack measurements
show the same peaks as R67 on all three Tic Tac Toe core profiles.
[Corpus measurements](optimization/round68-comparison.md) ·
[VICE results](optimization/round68-vice-verification.json) ·
[Cumulative size and memory](optimization/overall-memory-through-round68.md)
