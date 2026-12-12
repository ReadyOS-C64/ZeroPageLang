# Literal increments in static RAM

Round 49 lowers eligible byte and word `+= 1` operations to NMOS `INC`.
A byte can use `INC` alone when A dies. When A remains live and C and V die,
the pass reloads the new byte so A, N and Z agree with the old sequence.
A word increments the low byte and branches over the high-byte increment
unless the low byte wraps. Oscar64 uses the same in-place increment and
carry-branch shape in its native backend. [Oscar64 source](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/NativeCodeGenerator.cpp#L12083)

The pass checks that the entire operand is owned by the same function and
resolves to visible static RAM. NMOS `INC` writes the old byte before the new
one. That extra bus write requires ordinary RAM. The word recipe also skips
the old high-byte write when there is no carry. Both recipes depend on the
existing D-clear source arithmetic ABI. The liveness proof follows both
successors of conditional branches and keeps outputs live at opaque calls and
returns. When several sites qualify, later proofs treat already rewritten
entries as barriers. Module, placement, retained assembly and RAM-under-ROM
cases use the prior lowering.

| Workload | R48 → R49 PRG bytes | R48 → R49 Peddle cycles |
| --- | ---: | ---: |
| Matched page-crossing copy, 18 calls | 354 → 344 | 318,735 → 284,070 |
| Default page-crossing copy fixture | 770 → 760 | 579,261 → 567,706 |
| Default wide-index rebase fixture | 1,113 → 1,103 | 587,574 → 583,739 |
| Immediate arithmetic fixture | 690 → 680 | 40,525 → 36,690 |

The matched copy uses 10.9% fewer cycles. Its 257-byte case drops from
34,800 to 30,950 cycles. Timed zero-page touches remain two bytes and
additional hardware stack peaks at five bytes. The two matched arithmetic
PRGs reproduce round 48 byte for byte. The pinned copy results for Prog8 and
Oscar64 `-Os` are 203,431 and 105,630 cycles respectively.

Fourteen of 291 same-source builds shrink by 136 PRG bytes in total, and all
14 run faster. The other 277 PRGs and recorded timings match. All 291 source
label sequences and zero-page records and all 103 module/placement control
PRGs reproduce round 48. The original 239-build cohort saves 30,172 bytes
from the original 296,968-byte baseline.

Independent Peddle checks run 243,200 paired function returns with the actual
emitted instructions. They cover every word and byte input, physical flag
edges, carry, overflow, wrap, both control-flow successors, and live-output
guards. The byte variants save six cycles without the reload and two cycles
with it. The word saves 15 cycles on the usual path and 10 on low-byte wrap in
these probes. Five decimal-mode counterexamples establish the D-clear
requirement. Another 1,024 paired whole entries preserve the volatile CIA
access sequence. All 829 unit tests, 838 host cases, 74 section fixtures,
96 demo builds, two app builds and eight report tests pass. The 97 VICE plans
and inputs reproduce previously executed runs byte for byte.

[Round comparison](optimization/round49-comparison.md) ·
[Cumulative comparison](optimization/round3-before-to-round49.md) ·
[Calibration](optimization/round49-calibration.json) ·
[Verification](optimization/round49-build-verification.json)
