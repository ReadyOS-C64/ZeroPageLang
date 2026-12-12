# Allocate software-frame math scratch for selected operations

Round 141 reserves zero, one or two math scratch bytes in private software
frames. The planner and emitter share direct operand and condition selectors.
Byte arithmetic with selected direct operands and word page literals need no
math scratch. General byte arithmetic/comparison and other selected direct
word operations need one byte; staged word operations retain two. Unknown
forms and observable/public layouts keep the original reservation.

After collecting user, hidden and argument slots, the planner walks supported
statements with the same expected widths used by emission: declarations,
assignments, casts, return expressions, test assertions and callee parameters.
A direct condition can omit scratch while a materialized boolean still needs
one byte. Nested word expressions retain their full two-byte staging even
when their literals fit a byte. Word scratch stores check their selected slot
width. The old main reservation counter is retained for stable guard IDs.
Unsupported syntax remains rejected; no source flag or new language feature
is introduced. The allocation proof is documented in
[the design](SOFTWARE_STACK_SCRATCH_LIVENESS_PLAN.md).

| ABI workload | Greatest committed live SP above base | Highest written byte + 1 | Declared capacity |
| --- | ---: | ---: | ---: |
| Branch, stack | 5 → 4 | 4 → 4 | 256 → 256 |
| Leaf, stack | 8 → 7 | 7 → 7 | 256 → 256 |
| Nested, stack | 22 → 20 | 21 → 20 | 256 → 256 |

All static counterparts retain zero software-stack use. Both variants' PRG
sizes, timings, static storage and hardware-stack peaks match R140. The live
SP metric samples complete two-byte pointer publication, avoiding intermediate
values during page-crossing updates. Written high-water marks and declared
capacity are separate measurements.
[Benchmark memory evidence](optimization/round141-native-benchmark-stacks.json)

The four stack demos retain PRG size, cycles, border result and hardware stack
depth while reducing live software-stack peaks: main loop 5→3, static caller
5→3, nested stack call 12→10, recursive call 38→28 bytes. Their 1,024-byte
application-owned reservations are unchanged. Users can choose a smaller region
explicitly after verifying their application's worst case.
[Demo evidence](optimization/round141-native-demo-stacks.json)

Across 325 matched artifacts, PRG size is unchanged. Twenty-one binaries have
changed contents; six run faster and save 164 Peddle cycles in total, with no
measured corpus slowdown. The new width fixture has a fresh R140 baseline.
The newly fitting page-limit fixture is an additional after-only artifact and
is excluded from deltas, bringing the after corpus to 326 builds, 320 timed.
All paired source/import hashes match. All 103 module/placement control PRGs,
818 DLL sidecars/disk payloads, non-code section sizes, zero-page records and
source/guard label sequences match.
[Full size and timing comparison](optimization/round141-comparison.md)

The old page-limit runtime-fail case reserved five bytes for a six-byte frame.
The selected frame now needs five and correctly fits. Preserve that original
capacity as the new passing `stack_compact_word_exact_page_fit.zp64` fixture.
The failure fixture now reserves four bytes at `$C8FC`, preserving its `$C900`
limit and testing a true one-byte overflow. Eighteen native boundary cases
cover six bases, page crossings, exact/spare capacities and real overflow;
canaries beyond each reservation remain intact. No timing ratio is claimed
against a baseline that traps.
[Boundary proof](optimization/round141-native-boundaries.json)

The full nested workload also succeeds with an explicit 20-byte region where
R140 traps; 19 bytes still traps and 22 bytes permits both versions. In the
22-byte variant, the smaller frame changes the guard's equal/less branch and
adds 96 cycles (38,891→38,987). That dedicated tight-capacity case is a measured
tradeoff beyond the canonical 256-byte benchmark. It motivates folding known
SP/FP states next. A fresh VICE replay confirms the 20-byte program's result.
[Tight-region evidence](optimization/round141-native-tight-nested.json)

Verification passes: 1,030 Zig tests, 14 report tests, 74 assembler section
checks, 211 host language-pass cases, 566 compile-fail, nine runtime-fail and
109 smoke cases. Native replay checks 396,800 width/arithmetic cases with
frame-end canaries, all word values and every byte value at aligned and
page-crossing bases. It verifies independent results, A/X/P/SP and pointer
restoration. All four changed standard demos, a five-byte exact-fit program
and the 20-byte nested workload pass VICE.
[Native scratch evidence](optimization/round141-native-scratch.json),
[hashes, fixture correction and VICE manifests](optimization/round141-math-scratch.json).

Across the same 321 programs measured before R137, R137–141 save 757 PRG bytes
and 4,195 Peddle cycles. Five added fixtures are excluded from that cumulative
comparison. Saved pre-optimization and prior-round baselines remain intact.
[Controlled cumulative comparison](optimization/rounds137-141-comparison.md)

The next measured prototypes fold a fitting bridge when the static caller's
SP and FP are known to equal the configured base. Each of the three stack
benchmarks saves 31 PRG bytes; branching saves 2,560 cycles, leaf 2,048 and
nested 1,537, with complete results and hook state unchanged. Dynamic nested
checks remain in those prototypes. Integration needs retained call-graph state
proofs, unknown-effect barriers, non-default bases and ZP pairs, and unchanged
failure paths. See [the next design](SOFTWARE_STACK_KNOWN_BASE_PLAN.md) and
[prototype results](optimization/round141-next-known-base-prototype.json).
