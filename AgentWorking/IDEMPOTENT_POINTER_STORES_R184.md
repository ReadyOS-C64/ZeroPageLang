# R184: idempotent private stack-pointer stores

The compiler now removes a direct SP/FP byte STA/STX/STY only when the previous
byte and the stored register byte are both known and equal on every analyzed
incoming context. Equal bytes may vary between contexts. Unknown equals unknown
is never proof. Real unknown-entry initialization and required cross-page high
restores remain. Source language and ABI syntax are unchanged.

| Original profile | R183 PRG | R184 PRG | R183 cycles | R184 cycles | Fewer cycles |
|---|---:|---:|---:|---:|---:|
| Primary stack branch | 344 | 342 | 1,587,924 | 1,551,624 | 2.286% |
| Primary stack leaf | 279 | 277 | 1,497,375 | 1,465,215 | 2.148% |
| Primary stack nested | 410 | 398 | 3,413,488 | 3,220,591 | 5.651% |
| Default-entry stack branch | 344 | 342 | 1,587,924 | 1,551,624 | 2.286% |
| Default-entry stack leaf | 279 | 277 | 1,497,375 | 1,465,215 | 2.148% |
| Default-entry stack nested | 410 | 398 | 3,413,488 | 3,220,591 | 5.651% |
| Expression stack leaf | 275 | 273 | 1,400,895 | 1,368,735 | 2.296% |

The current primary examples retain both conventions in the analysis:

| Workload | Static PRG / cycles | Stack PRG / cycles | Static / stack working RAM | Static / stack hardware peak |
|---|---:|---:|---:|---:|
| Branch | 314 B / 1,387,169 | 342 B / 1,551,624 | 27 / 24 B | 6 / 6 B |
| Leaf | 241 B / 1,105,605 | 277 B / 1,465,215 | 21 / 19 B | 4 / 6 B |
| Nested | 314 B / 2,187,157 | 398 B / 3,220,591 | 29 / 19 B | 6 / 8 B |

Stack working RAM excludes its separately reserved 256-byte arena. These rows
compare the same source workload and timing protocol with different declared
calling conventions; the compiler remains free to optimize private helpers.

All seven corresponding static profiles remain byte/cycle identical. The six
public shift examples also retain their complete images. Sources remain the
original first-class `memory {}` and `callconv(.static/.stack)` programs; no
benchmark was rewritten to favor the pass. These are aggregate protocol cycles,
not single-call latency. No competitor was rebuilt or ranked in this round.

Branch and leaf lose one actual two-byte, three-cycle zero-page store per
iteration. Nested loses six. Its aggregate 192,897-cycle saving consists of
192,672 instruction cycles plus 225 retained-branch page cycles: one layout
benefit per source case, including zero iterations. Independent instruction
stepping separates these categories and matches saved per-case measurements.

Timed ZP ranges shrink from F7–F8 plus FB–FC to F7 plus FB–FC for branch, leaf
and expression (four to three distinct bytes). Nested shrinks F7–FC to F7, F9,
FB–FC (six to four). These are inclusive descriptions; machine reports retain
half-open intervals. Total distinct ZP remains six because startup still
initializes all real pointer fields. Reservations, linker working RAM and
hardware/software peaks stay equal. Software capacity remains 256 bytes;
written high water is 3/4/17 bytes for branch/leaf/nested. Code shrink does not
reclaim allocated RAM.

Production uses one shared stack-pointer analysis for the R183 read and R184
store passes. The new certificate captures each actual field byte and source
register immediately before STA/STX/STY. Private source/interface, actual
assembler binding, image/arena and physical-stack guards remain mandatory. The
read-only API retains its earlier behavior. Store removal preserves every
producer, flag effect, source assignment, link, allocation, label and hardware
stack operation. Public/module/DLL or placement roots and observed fields stay
outside this transformation.

The independent verifier starts from unknown main registers/memory and
interprets actual assembly callees, joins and literal/alias equates; it does not
consume production certificates. Its edit grammar allows only complete direct
SP/FP byte-store deletions and retains all other raw lines. Every reachable
removed store requires known equal old/register bytes on all contexts. Fixed
zero-iteration exact-fit sources can make helper stores unreachable: a separate
closed-main worklist reachability fact certifies those sites, rather than
inventing byte equality. Foreign/exported entry roots reject that proof.

Twelve added unit tests cover all three source registers, partial known pointer
bytes, low/high variation, branch joins, clobbers, numeric aliases, unknown
startup, relocated E0/F7 fields, C8FD cross-page restores, public observers,
hardware events, live flags and combined read/store rewriting. Three bridge
assembly expectations retain explicit checks for real startup initialization,
necessary low-byte updates, complete call/return links and producer loads.

Results, source copies, exact implementation patch, complete input protocols,
compiler hashes and all verification drivers are frozen in the R184 optimization
archive after the final evidence audit. See `build/opt-after/round184/record.py`.

The next measured opportunity is the now-unused pointer producer loads that
remain after deleting stores. Any late register cleanup must preserve raw
entry/return state and virtual source assignment markers. A generic dead-value
pass that ignores these logical consumers is insufficient. Refresh pinned
Oscar64/Prog8 comparisons after this material stack gain, preserving both call
conventions and the original protocols and memory accounting.

The full corpus changes 24 of 344 programs: 410 fewer PRG bytes, 2,808 fewer
cycles, 205 removed stores, no source assignments or allocated bytes removed.
The independent opcode audit decodes 222 two-byte stores: 205 in the corpus and
17 across the seven original benchmark profiles. Test-only labels reassemble
byte-identically, so no data or padding saving is inferred.

Corpus branch-page effects sum to zero, but individual effects remain visible:

| Source basename | Retained branch-page cycle delta |
|---|---:|
| nested_stack.zp64 | -1 |
| stack_direct_byte_conditions.zp64 | -3 |
| stack_return_forwarding.zp64 | 1 |
| stack_to_stack_bridge.zp64 | 1 |
| stack_word_types.zp64 | 2 |

Every changed corpus program is faster overall. Indexed page timing is unchanged.
The saved protocol snapshots retain every per-source result and instruction count.

Verification passes 1,296 Zig tests and 14 report tests; the full host run has
229 language passes, 571 expected compile failures, nine expected runtime
failures and 109 smoke cases. All 74 section fixtures and the focused two-step
VICE plan pass. Fresh native source inputs total 1,101,824 paired cases, with
another 1,101,824 executions of those same cases through the stronger complete
hardware-byte/bus comparator. Separate identical-image and complete-protocol
proofs transfer 6,893,568 previously executed oracle cases; these are not fresh
executions. Six reachability probes distinguish unreachable fixed-zero helper
stores from reachable known-equal byte stores and reject 12 public/foreign roots.
Thirty-four false byte/edit certificates, six stale protocols, an extra PHP/PLP
mutation and eight hardware identity categories are rejected or checked. Sixteen
actual-main pairs, 12 exact-fit/overflow pairs, 36 instruction-layout pairs and
12 hotspot cases supplement those matrices. All 103 module/placement controls
and 818 module/disk sidecars remain identical.

Local Debug host compilation timings are retained separately: static medians
change -2.02%/-1.61%/-1.65%; stack branch -0.84%, leaf +7.39%, nested +5.63%,
expression +9.29%. The spreadsheet changes +1.53%. These alternating short
samples run alongside native verification and are indicative local costs, not
target CPU measurements or a statistical guarantee. Both read/store modes share
one pointer analysis to limit overhead.

Frozen compiler: `3a730fd8795bc70f1770cfefa61a60e41dfe0e1e9274b7e4748711ffd841df2e`.

Common R137–R184 history on the original 321 artifacts now totals 5,481 fewer
bytes and 71,247 fewer cycles. Newer fixtures are included in the 344-program
round matrix but excluded from that cumulative comparison.

The final read-only audit verifies 2,566 unique evidence hashes, all 20 saved
source copies and byte-identical report replay. [Primary machine record](optimization/round184-idempotent-pointer-stores.json),
[implementation patch](optimization/round184-implementation.patch),
[corpus deltas](optimization/round184-comparison.md) and
[final audit](optimization/round184-final-audit.json) retain the complete history.
