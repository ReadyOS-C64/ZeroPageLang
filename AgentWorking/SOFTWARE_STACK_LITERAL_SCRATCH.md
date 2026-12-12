# Omit private word/literal scratch

R150 removes the private math slot for selected word/literal add/subtract
operations. R149 already keeps their low result in Y without depending on FP.
Planning now assigns zero scratch to that same literal selection. Emission
is unchanged. Word-slot RHS operations retain one byte even when currently
absolute: changing frame sizes can destroy numeric FP coincidences. General,
mixed-width and recursive staging keeps its full requirements. Public and
observer layouts retain their original slots.

The new two-byte region at $CFFE–$CFFF supports word add, subtract and local
compound assignment. The exact source traps under the old three-byte frame;
the new image passes all three independent assertions. A one-byte region still
traps. Boundary checks cover both SP/FP ZP configurations, exact fits and spare
bytes, guards before argument writes, canaries and balanced hardware SP.
[Exact source proof](optimization/round150-native-exact-fixture.json),
[boundary matrix](optimization/round150-native-boundaries-public.json).

| Application | Live software stack, R149 → R150 | Written high-water | Reservation |
| --- | ---: | ---: | ---: |
| Branching ABI benchmark | 4 → 3 | 3 → 3 | 256 |
| Word-type main trace | 7 → 6 | 6 → 6 | 128 |
| Mixed call/Y-result main trace | 11 → 10 | 10 → 10 | 128 |

The leaf and nested ABI workloads retain live peaks 7 and 20 and written peaks
6 and 19. All hardware peaks and static counterparts match. Configured regions
remain reserved; the smaller active frames can fit tighter application claims.
The three stack PRGs/cycles remain 186/10,653, 188/11,405 and 423/25,133, versus
static 170/9,412, 168/10,045 and 290/16,046. Tight nested capacities 19/20/22
remain byte-identical with unchanged trap/fit behavior.

Of 337 paired builds, nine images change. Eight changes are immediate frame
ends/offsets with no size or cycle delta. The word-page fixture saves four
bytes and five cycles. That later fixture is excluded from the original
321-program total, which remains 2,183 fewer bytes and 30,408 fewer cycles
through R137–150. Seventeen later fixtures are excluded. This is chiefly a
memory improvement, not a broad speed improvement.
[Paired report](optimization/round150-comparison.md),
[original-corpus history](optimization/rounds137-150-comparison.md).

All retained label sequences, non-code section shapes, static frames and
physical ZP symbols match. All 103 saved module/placement PRGs and 818 sidecars /
disk payloads match. Generated public arithmetic images, including a non-page
literal operation, retain complete export metadata and bytes. The observed
ALU probe also remains byte-identical. Context analysis is recomputed from the
final selected layouts, rather than borrowing old frame offsets.

Verification passes: 1,062 Zig tests, 14 report tests, 223 host language-pass,
571 compile-fail, nine runtime-fail, 109 smoke cases and 74 section round trips.
Three focused VICE plans pass six steps, including the new two-byte exact fit.
No standard demo changes. Independent Peddle checks cover 2,335,872 cases:
1,744,992 ALU inputs, 590,848 expression inputs, 30 boundary configurations
and two full exact-fixture executions. Phase-specific complete frame sizes,
variable FP, flags, pointers, active prefixes and canaries are checked.

The native matrices now initialize ordinary frame RAM through one existing
Peddle `load` call with a preallocated byte buffer, instead of hundreds of
Python/C writes per input. The API is bounded memcpy and does not execute CPU
instructions. Every case still resets RAM, CPU state, parameters and canaries.
MMIO tests keep real writes. Pure ALU cases compare both decimal modes exactly;
stack-call cases retain the binary pointer ABI. Result oracles are independent.
[Verification and pins](optimization/round150-literal-word-scratch.json),
[source/test delta](optimization/round150-implementation.patch).

Indicative Debug `asm` medians over twenty alternating pairs are 44.683 →
44.216 ms (branch), 41.642 → 41.603 (leaf), 49.096 → 48.912 (nested), and
97.492 → 98.401 (Y-result fixture). The small local differences have raw
dispersion recorded; they are not a claim of faster host compilation.

The frozen three-workload external calibration was also refreshed with 2,191
native calls. The R150, R149 and R118 images and timings match exactly for
those static sources. Competitor images were hash-verified and freshly
re-executed, not silently rebuilt with different flags. See
`CALIBRATION_REFRESH_R150.md` for current gaps and the next measurement scope.
