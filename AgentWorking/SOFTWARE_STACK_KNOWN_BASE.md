# Fold fitting bridges with a known software-stack base state

Round 142 proves which retained static functions enter with both SP and FP at
the application-configured base. A fitting static-to-stack bridge can publish
its constant end directly, leaving unchanged pointer bytes alone. Its parameter
evaluation, frame offsets and return cleanup retain the existing order. A
page-crossing end writes both SP bytes. A zero-sized frame needs no setup.
Undersized frames and unknown contexts keep their original reservation code.
No source syntax, optimization flag or ABI feature is added.

`stack_states.zig` walks executable source to collect calls, including calls in
casts, arguments, initializers and branch expressions. Main's static entry
seeds reachability. Closed static cycles can retain base state. An incoming
active stack context or unproved retained caller invalidates the callee and
its static descendants. Opaque effects are a separate fact: they propagate
back to callers as well, preventing later calls from using stale state. Runtime
helpers without an SP/FP preservation proof, unresolved calls and retained
assembly remain barriers. The private stack/image observer proof protects
module/exported interfaces, placements and raw pointer/register observations.

Omitted checks still consume their old guard IDs. Later dynamic guards and
source labels retain their numbering. Early and late pointer publication
follow the existing argument classification. Call-containing bridge arguments
remain rejected. The graph and facts are host-only and owned by the emitter;
no target storage is added. [Design and boundaries](SOFTWARE_STACK_KNOWN_BASE_PLAN.md)

| Matched workload | Stack PRG bytes | Stack Peddle cycles | Static PRG / cycles |
| --- | ---: | ---: | ---: |
| Branching accumulator | 245 → 202 | 15,086 → 12,526 | 170 / 9,412 |
| Leaf accumulator | 244 → 207 | 17,357 → 15,309 | 168 / 10,045 |
| Nested update | 540 → 509 | 38,190 → 36,653 | 290 / 16,046 |

The stack variants use 17.0%, 11.8% and 4.0% fewer cycles respectively. All static
counterparts match R141. Live software-stack peaks remain 4/7/20 bytes, written
high-water marks remain 4/7/20, capacities stay 256 and hardware stack peaks
remain 4/4/6. All static storage and zero-page claims match.
[Paired size/performance comparison](optimization/round142-comparison.md),
[stack measurements](optimization/round142-native-benchmark-stacks.json).

The reservation rewrite saves 31 bytes in these three drivers. Removing the
sole overflow check also prunes its four-byte trap in branching/leaf. Existing
unreachable-instruction cleanup then removes eight more bytes in branching
and two in leaf. The nested dynamic guard remains, accounting for its smaller
size delta. No later dynamic guard is renumbered.

Sixteen of 327 matched programs shrink and run faster: 2,305 fewer PRG bytes
and 9,012 fewer Peddle cycles in total, with no measured regression. These are
corpus sums. The baseline is the frozen R141 compiler and snapshot plus a
fresh successful replay of the new mixed-entry fixture. All paired input
hashes match. The 103 module/placement control PRGs, 818 DLL sidecars/disk
payloads, non-code section sizes and retained source-label order match.

Verification passes: 1,038 Zig tests, 14 report tests, 74 assembler section
checks, 212 host language-pass cases, 566 compile-fail, nine runtime-fail and
109 smoke cases. The changed standard demo and a repeated exact-fit bridge
at `$C8FF..$C901` pass fresh VICE runs. The current compiler pin and all
artifact hashes are recorded in
[the verification report](optimization/round142-known-base.json).

Native replay checks 263,168 known/mixed-entry cases with full word domains,
repeated nested calls, early/late publication, an active stack caller and
non-base incoming pointers. Independent result oracles, balanced hardware
stack, software-pointer postconditions and memory canaries pass. Sixty-eight
boundary cases cover six bases, two ZP pair selections, page crossings,
exact/spare capacities and byte-identical undersized traps. Sixteen injected
runtime-effect cases change SP/FP behind an opaque source call: both compilers
retain the same general guard, result, active bytes and non-base pointer state.
Ordinary calls retain their documented register/status clobbers; this does not
promise arbitrary incoming C/V preservation for optimized private callees.
[Entry cases](optimization/round142-native-entry-states.json),
[boundary cases](optimization/round142-native-boundaries.json),
[opaque-effect cases](optimization/round142-native-opaque-effects.json).

The tight nested workload still requires a 20-byte region. With 22 bytes,
execution improves from 38,987 to 37,067 cycles; with 20, 38,891 to 36,971.
Its 19-byte reservation still traps at the dynamic nested check. The earlier
96-cycle branch-outcome cost remains visible between those capacities, while
this pass removes 1,920 cycles from each successful program. The two successful
PRGs shrink from 572 to 539 bytes. Low-byte-only publications are included in
live-SP tracking. [Tight-region replay](optimization/round142-native-tight-nested.json)

Across the same 321 programs measured before R137, R137–142 save 1,596 PRG
bytes and 11,060 Peddle cycles. Six added fixtures are excluded from that
cumulative comparison. Original pre-optimization and prior-round snapshots
remain intact. [Controlled cumulative history](optimization/rounds137-142-comparison.md)

The next measured prototype writes parameters directly to their known frame
addresses rather than using `(FP),Y`. It preserves low/high write order, typed
results, A/X/P/SP and pointer state at the benchmark hooks. Branching saves
three bytes and 1,120 cycles; leaf four bytes and 1,280; nested four bytes and
960. Before integration, verify frame extents, non-default/page-crossing bases,
byte and word arguments, late publication, call-register clobbers and all
observer/unknown-context fallbacks. Callee bodies keep relative addressing.
[Next prototype](optimization/round142-next-constant-arguments-prototype.json)
