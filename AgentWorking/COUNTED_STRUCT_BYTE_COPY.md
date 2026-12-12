# Counted struct byte copy

R67 keeps the index in Y for a bounded copy from a nonvolatile
struct pointer to a resident byte array. It establishes the compiler
pointer pair once, then retains the indexed read, indexed write, capture
publication, counter INC and PHA/PLA on each iteration. The last DEY,
counter load and compare reconstruct A, Y, N/Z and carry at the original
done label. The other registers, flags and stack depth are preserved.

The pass requires a constant count from one to 255, a canonical
zero initializer, the exact generated capture and one-byte read
markers, and a complete body with no other effects. The copy extent
must fit a proved resident byte definition and must be disjoint from
the counter, capture and source pointer slots. The shared layout
check pins observable addresses. Alternate entries, configured
placements, exported helpers, module and loader images, and opaque
assembly stay on the existing path.

When scalar allocation promotes a pointer parameter, the pass resolves
both the parameter and the compiler pointer pair from matching emitted
equates and claims. The mixed frame still has independently bounded
resident objects. Ordinary pointee aliasing is allowed because both
indexed accesses, including their NMOS dummy reads, stay in the original
order. The intended physical change is the elimination of repeated
compiler-pointer publication.

| Same-source workload | PRG bytes R66 → R67 | Peddle cycles R66 → R67 |
| --- | ---: | ---: |
| Tic Tac Toe core default | 4,050 → 4,045 | 533,380 → 502,005 |
| Tic Tac Toe core scalars | 3,735 → 3,730 | 519,593 → 489,100 |
| Tic Tac Toe core scratch | 4,061 → 4,056 | 532,203 → 499,947 |
| Remapped copy regression | 450 → 445 | 4,437 → 3,565 |

The remapped VICE image shrinks from 477 to 472 bytes. All five
steps pass, including both copy results and all 16 destination bytes
after the second copy. The three standalone calibration images remain
byte-identical. The initial VICE plan used a contiguous hex string.
The monitor harness requires space-separated bytes for a memory span,
and the corrected plan passes on the same compiled image.

The private fixed-address Peddle matrix checks 15,360 pairs including
7,680 decimal-mode cases. It compares exact endpoint CPU and memory,
ordered indexed and indirect dummy reads, stack transfers, the original
INC bus accesses and the terminal pointer pair. It allows only the
proved change in the multiplicity of writes to that pair. See
[prototype and native proof](../build/r67-core-loop-agent/README.md).

All 902 build tests, 848 host cases, 74 section fixtures, 96 demos,
two sample apps and eight report tests pass. Four of the 301 measured
builds shrink by 20 bytes combined and save 94,996 Peddle cycles
across their measured runs. The other 297 PRGs match the baseline,
including the 103 saved module and placement controls. All 301 label
sequences and physical zero-page layouts match.
[Corpus results](optimization/round67-comparison.md)

Independent recompiles reproduce eight frozen binary pairs and four
additional copy lengths. On eight actual image pairs, 2,048 native
loop runs preserve exit state, source and destination bus ordering,
counter RMW and stack operations. The proof checks remapped and
promoted zero-page words, overlap guards and alternate entries.
[Final native verification](optimization/round67-native-verification.json)
