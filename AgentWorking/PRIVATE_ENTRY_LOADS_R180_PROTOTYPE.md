# R180 prototype: private callee entry loads

This pass is **not connected to the production pipeline**. The installed CLI
and frozen verified baseline remain R179. The new implementation is
`src/codegen/tass64/private_entry_loads.zig`; nine focused tests pass (ten tests
including the import shim). Its original-source prototype also passes the
shared Peddle integer oracle for all 3,278 cases across fourteen profiles.

| Original profile | PRG bytes R179 → prototype | Aggregate cycles R179 → prototype |
| --- | ---: | ---: |
| Static branch | 329 → 326 | 1,520,053 → 1,471,653 (3.184% fewer) |
| Static nested | 316 → 314 | 2,208,565 → 2,187,157 (0.969% fewer) |
| Default-entry static branch | 268 → 265 | 1,479,919 → 1,431,519 (3.270% fewer) |
| Default-entry static nested | 304 → 302 | 2,520,685 → 2,499,277 (0.849% fewer) |

Other ten original profiles are unchanged. All fourteen working RAM footprints
agree. These are preliminary measurements, pending the stronger ABI/source/RAM
and physical hardware-stack proof; they are not production improvements yet.

Oscar64's pinned GlobalOptimizer tracks calling/called functions and explicit
address/recursive/modified argument facts. Prog8's pinned AsmOptimizer removes
store/load repetitions with non-IO and flag checks. Their local reference
revisions are `443e3232275d43e02928c5f39681ccf4186afeb8` and
`f5981a9817b8c855ebb82478cee968001b3aa4cd`. Here the same byte-availability idea
crosses a real JSR only with an explicit proof of every actual caller, private
entry ownership and removal-aware all-path dead NZ. No new calling-convention
promise is invented. The existing register-value pass intentionally clears at
entry labels and calls; changing that behavior globally would need a broader
dataflow analysis, so this first increment is a separate narrow proof.

The prototype recognizes only the first actual instruction after a private
function's sole entry label. A direct load requires a same-register store to
the same owned visible RAM byte at every JSR. A literal load requires that
literal already in the same register at every JSR. Backward scans stop at
labels, controls, register changes, ambiguous memory effects and stack events.
Disjoint owned stores and other-register loads may intervene. Every explicit
ABI/public/module/placement root, alternate reference, fallthrough, recursive
self-edge, unknown layout, inline assembly and source image/physical-stack
observer declines. This initial implementation also declines mixed/software
stack programs entirely. All stores, allocations, source labels and actual
calls remain. The branch sample load saves four cycles per invocation; the
nested `LDX #0` saves two. Its caller ends TXA, and the low-A input load remains.

Next required work: independently certify the exact deleted entry instructions
and all incoming edge facts in the verifier. Extend the edit audit before
enrollment, preserving raw call entry/return registers, logical parameters,
all source assignments/control events and all physical stack bytes/bus events.
Add mutations of a caller fact/edge and live NZ. Then enroll late enough to
see R179's emitted body, add full unit/host/section/corpus/benchmark/public gates,
and perform focused VICE only after the fast checks pass. Keep R179 and R137
baselines and record page effects; do not present this prototype as shipped.

Actual frozen-generator, assembly, PRG, labels, production-generated maps,
manifest and timing evidence is under `build/opt-after/round180/prototype/`.
`prototype.py` applies the unconnected pass to exact R179 assembly; it does not
pretend these PRGs came from a new CLI build. Its direct-parser shortcut is
explicitly restricted to the fourteen import-free original sources. General
verification must continue to resolve imports through the actual frontend.
