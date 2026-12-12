# R169: agreed private arena load values

The emitted-byte interpreter now optionally records loaded byte values. The
existing pointer pass uses those facts to forward private absolute and certified
SP/FP indirect-Y loads to immediate LDA/LDX/LDY. Unvisited, unknown, differing
caller values, recursion, unsupported effects and exhausted budgets decline.
The proof starts with unknown main-entry data and meets real control paths and
calls; an unknown value permanently poisons the per-instruction fact. Other
consumers do not allocate or collect load facts. Pointer packets and loads share
one analysis of the unchanged input. Different indirect addresses qualify only
when every access stays in the certified arena and every byte value agrees.
Y setup, destination/NZ, other flags/registers, all stores and all allocations
remain. Existing public/module, image, source arena and physical observers guard
these changes. There is no language or ABI change.

The word-add matcher also accepts an immediate half paired with a validated
ordinary memory half, preserving R168 commutation after forwarding. Split
memory pairs, unknown/MMIO/ROM and indexed operands remain rejected. In the
indexed case the old high load can alter X before the low load, which forbids
commuting the latter read without an additional proof.

| Primary workload | Static bytes | Stack bytes | Static cycles | Stack cycles |
| --- | ---: | ---: | ---: | ---: |
| branch | 329 | 352 | 1,520,053 | 1,636,113 |
| leaf | 257 | 289 | 1,277,125 | 1,584,935 |
| nested | 355 | 450 → 445 | 2,731,029 | 4,001,976 → 3,894,936 |

Nested stack saves five bytes (1.11%) and 107,040 cycles (2.67%), exactly ten
cycles per iteration. Five known loads change: input/salt high bytes at C803
and C810 and saved FP bytes at C80B/C80C. The leaf high byte cannot fold: widened
runtime byte plus three may carry, giving high zero or one. Unknown carry is
retained. No benchmark sources were changed for this round.

Default-entry static branch/leaf/nested remain 268/221/323 bytes and
1,479,919/1,268,125/2,786,253 cycles. Default stack has the primary stack gains.
The expression pair stays 247/279 bytes and 1,127,045/1,402,695 cycles. All fourteen
profiles remain measured. Static primary working RAM stays 27/25/35 bytes;
stack 24/19/19. Written software high-water stays 3/6/19, allocated 3/7/20;
reserved software arena stays 256 at C800, hardware lifecycle peaks 6/6/8.
Zero-page reservations and timed coverage remain. Every original storage map,
source slot and store sequence is retained. Only loaded code size falls.

The fresh 344-image corpus has 24 smaller/faster images, saving 287 bytes and
1,391 aggregate cycles, with no growth or slowdown. Over the same 321 original
pre-R137 programs the cumulative result is 3,716 fewer bytes and 59,228 fewer
cycles. Added fixtures and calibration families stay separate. Three older
calibrations reproduce unchanged in 626 calls. 103 module/placement PRGs and
818 sidecars remain byte-identical. Competitors were not rebuilt or re-ranked.

Verification passes 1,166 Zig units, fourteen report tests, full host emulation
(229 pass, 571 expected compile failures, nine runtime failures, 109 smoke),
74 section checks, focused two-step VICE and the following Peddle checks:

- 6,397,952 source/ABI pairs: original fourteen profiles, placements, word/local
  probes and caller contexts. Raw callee registers/status, typed parameters,
  live-local writes/values, returns, caller prefixes, private ownership, ordinary
  RAM and stack restoration remain compared.
- 5,517,312 raw instruction pairs independently check modular word results,
  C/V/low-NZ, exact A/X/Y/P/SP, ordered writes and all arena bytes. Three mixed
  half shapes add 3,158,016 cases to the retained R168 primitive matrix.
- Sixteen original actual-main pairs preserve fixed-input sources, and twelve
  complete overflow/exact-fit boundary pairs compare terminal semantic state.
  Six instruction timing traces cover primary/default count 0/1/255.

Total source plus raw instruction pairs: 11,915,264. These are distinct proof
scopes, not all end-to-end programs. Decimal mode is outside the D-clear ABI.

Interprocedural constant propagation can legitimately specialize private helper
arguments passed as source literals. Supplemental exhaustive probes now have
separate volatile-runtime-input variants so all injected values are source-
reachable. Original fixed-input sources remain unchanged, their before images
reproduce R168, and all sixteen actual-main executions compare. Separate
exported variants preserve every original arbitrary-prefix case and exact
public image equality. No exported ABI case was removed. Runtime word contexts
are derived from real relay frames (four bytes for words, three for bytes).

Two boundary count-zero variants (capacity nineteen, pointer E0 or F7) add one
cycle. Independent stepping attributes exactly +1 branch-page cycle, with every
other category delta zero. All twelve boundary behavior checks pass. The main
nested benchmark has no new page penalty: it saves ten cycles per iteration.
R168's earlier exit-page penalty remains in its own historical comparison.
Initial strict timing failures are retained in overflow-initial/debug logs;
individual final component proofs are authoritative after the combined native
runner stopped at that timing assertion. No behavior assertion was relaxed.

Initial compile/type-inference and old final-backend saved-link-read expectation
logs are retained. The backend test still verifies the original bridge at its
pre-optimization checkpoint; final checks require exact immediate saved FP
bytes, argument/link stores, return buffers and cleanup. Seven new unit tests
cover values/joins/callers, poison, carry, indirect agreement, mixed word halves
and observer/alias fallbacks.

Alternating local Debug host compile medians change about -0.56% to +0.37%
across measured controls. Raw dispersion and method are retained: subprocess
assembly generation, excluding 64tass, overlapping a separate native workload.
These are indicative local wall times, not target timing or statistical claims.

Frozen compiler SHA-256:
`d62b736c55e3e06a688e17c356abb88434feadf8a987a30ad3013db35168b89f`.
Reports, source/proof hashes and implementation patch:
`AgentWorking/optimization/round169-*`; raw commands/logs/compiler pairs:
`build/opt-after/round169/`. The report generator replays with byte equality.

Next extend the same value engine to ordinary managed static storage without
requiring a software arena. Keep actual main initialization, unknown values,
public/module/source/image/alias guards and one immutable analysis. Preserve
all storage initially. Private local DSE later needs read/alias proofs and
verification exceptions tied to specifically proved unobservable stores.
