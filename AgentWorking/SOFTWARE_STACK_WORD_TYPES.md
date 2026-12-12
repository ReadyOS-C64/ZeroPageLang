# Correct word comparisons and declared return widths

Round 146 repairs the preexisting defects saved by R145. Stack comparisons
now validate the supported operand types and compare both bytes for word
operands. Returns use the declared function type, matching the static path.
The frame planner uses those same widths. Explicit byte arithmetic still
wraps before widening, byte-returning calls clear X when widened, and signed
ordering remains explicitly rejected. No source syntax or compiler flag is
added.

A known-FP word comparison uses CPX on the staged high byte, then CMP on
the low byte only when highs match. The general path preserves the low byte
with one balanced PHA/PLA while comparing highs through `(FP),Y`. On unequal
highs, `ORA #1` restores Z=0 after PLA without changing carry. CMP works with
either decimal flag setting. An SBC-based implementation would introduce an
unnecessary decimal-mode dependency. Internal joins reuse the comparison ID;
source if/while label numbering remains stable.

The 331 existing paired builds retain their source/import hashes. One grows
two PRG bytes; aggregate measured cycles stay unchanged. All six canonical
ABI examples remain byte-identical to R145:

| Workload | Stack PRG / Peddle cycles | Static PRG / Peddle cycles |
| --- | ---: | ---: |
| Branching | 192 / 10,914 | 170 / 9,412 |
| Leaf | 195 / 12,237 | 168 / 10,045 |
| Nested | 457 / 27,725 | 290 / 16,046 |

Live/written stack peaks remain 4/7/20 bytes, reserved capacity 256, and
hardware peaks 4/4/6. Static variants use zero software-stack bytes and
hardware peaks 5/3/5. Static frames, non-code sections and physical ZP symbols
match across the paired corpus. The 103 module/placement PRGs and 818 saved
module sidecars/disk payloads are identical. Tight nested capacities 19/20/22
retain the trap/fit behavior, 20-byte live peak and prior timings.

Correctness has a measurable cost in previously wrong programs. A private
word comparison needs two staging bytes rather than one, growing its example
frame 5 → 6. U8 arithmetic returned in a declared word context grows example
frames 1 → 3 and 2 → 4. The exact-fit increment image grows 86 → 114 bytes
and takes 85 → 136 stepped cycles; word equality grows 106 → 123 bytes and
108 → 129 cycles. Their old versions return the wrong result. Undersized
frames now trap instead of silently executing incorrect operations. The
general comparison adds one transient hardware byte; known-FP comparisons
add none. Simple implicit widening adds `LDX #0` without frame growth.
Public eq/implicit/add_byte frame sizes stay 6/1/4; names, ordinals, parameter
offsets and return types match. Public code grows as required for correctness.

Verification passes: 1,054 Zig tests, 14 report tests, 218 host language-pass,
571 compile-fail, nine runtime-fail, 109 smoke cases and 74 section round
trips. Three focused VICE plans pass six steps, including exact frames ending
at $CFFF. No standard demo changes in this round.

Independent Peddle oracles cover 3,001,917 case inputs: 1,585,152 word
comparisons, 1,405,491 return/type/mixed-width cases and 11,274 boundary/public
cases. Tests include all 65,536 left-word values with mapped partner families,
complete byte addition pairs, boundary pairs in both decimal modes,
variable unknown FP offsets, enum/signed/pointer storage, explicit narrowing,
whole-main overflow guards and canaries. Old mismatches remain in the report;
all new/static oracles pass. Arithmetic uses the existing binary-mode ABI.
Direct-function cycle counts stop before the outer RTS. Canonical host cycles
exclude intercepted test/KERNAL calls; direct benchmark traces additionally
count the six-cycle assertion-hook JSR. These totals must not be mixed.

Across the same 321 original programs, R137–146 save 2,070 PRG bytes and
26,569 cycles. Twelve later fixtures are excluded. This round itself claims
no performance gain. [Paired report](optimization/round146-comparison.md),
[verification and costs](optimization/round146-word-types.json),
[implementation patch](optimization/round146-implementation.patch),
[cumulative history](optimization/rounds137-146-comparison.md).
The [supplementary ZP audit](optimization/round146-physical-zp-audit.json)
independently checks 252 resolved low-page symbols across all 331 pairs using
64tass label syntax; it corrects an empty-match check in the original recorder.

Next, remove staging for private stable word comparison operands, using the
correct R146 compiler as baseline. Share selection with frame planning,
preserve generic/public and effectful fallbacks, and verify every supported
operator against static oracles before measuring frame reductions. Then
specialize remaining arithmetic operands and high-byte page-literal loads
with proven FP addresses. Keep external compiler calibration separate from
same-source compiler improvements.
