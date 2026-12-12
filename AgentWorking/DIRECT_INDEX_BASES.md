# Direct bases in wide indexed addressing

Round 48 removes the initial copy of a known direct pointer base into the
compiler's zero-page pointer pair. The addition consumes the original base
word directly, stages the same index bytes, and writes the final effective
address to the same pair. A, X, Y, SP and the physical flags agree before the
following indirect load or store. The final indirect addressing mode preserves
the pointee bus addresses. A resident base saves eight bytes and 12 cycles per
setup relative to round 47.

The rewrite recognizes a complete adjacent sequence with canonical operands.
Both base and index must resolve to complete owned words in visible static
storage. Their ranges must be disjoint from the scratch word. The code and
storage must belong to the same monotonic image, and the mandatory pointer
pair must be uniquely owned by the selected source policy. Inline assembly,
loaders, DLLs and explicit placements retain the previous path. The tests
cover forced operand modes, duplicate labels, RAM beneath ROM, a second
overlapping origin, and a tight custom zero-page pool. This applies the same
value-forwarding discipline as Oscar64's machine pass and Prog8's pointer
index optimizations. [Oscar64](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/NativeCodeGenerator.cpp#L3791) ·
[Prog8](https://github.com/irmen/prog8/blob/f5981a9817b8c855ebb82478cee968001b3aa4cd/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L480)

| Workload | R47 → R48 PRG bytes | R47 → R48 Peddle cycles |
| --- | ---: | ---: |
| Matched page-crossing copy, 18 calls | 370 → 354 | 374,247 → 318,735 |
| Default page-crossing copy fixture | 818 → 770 | 663,528 → 579,261 |
| Default wide-index rebase fixture | 1,196 → 1,113 | 667,702 → 587,574 |
| Pointer indexing demo | 1,314 → 1,298 | 11,755 → 11,611 |

The matched copy saves 14.8% of its cycles. Its 257-byte case drops from
40,968 to 34,800 cycles, exactly 24 cycles per byte. Both timed builds touch
two zero-page bytes and have a five-byte additional hardware-stack peak.
The pinned stock Prog8 and Oscar64 `-Os` copy results are 203,431 and 105,630
cycles respectively. The new ZeroPage PRG is 354 bytes, compared with 373
for stock Prog8 and 226 for Oscar64 `-Os` on these cases.

Of 291 same-source builds, seven shrink by 403 PRG bytes combined. Those
seven run faster and all other recorded timings match. All source label
sequences, zero-page policy records and 103 saved module/placement PRGs
reproduce round 47. The original 239 builds now total 266,812 bytes, saving
30,156 bytes from their original baseline.

The assembled native matrix covers 535,808 paired calls including 262,144
decimal-mode setup calls. It compares complete CPU state and all 64 KiB of
RAM with both the default and remapped pointer pairs. Following load/store
probes check aliases, wrap, and port and CIA access. The full run passed 826
unit tests, 838 host cases, 74 section fixtures, 96 demos, two sample app
builds and eight report tests. The changed pointer-indexing demo passed a
fresh VICE run and 96 plans and binary inputs reproduce prior successful runs.

[Round comparison](optimization/round48-comparison.md) ·
[Cumulative comparison](optimization/round3-before-to-round48.md) ·
[Calibration](optimization/round48-calibration.json) ·
[Verification](optimization/round48-build-verification.json)
