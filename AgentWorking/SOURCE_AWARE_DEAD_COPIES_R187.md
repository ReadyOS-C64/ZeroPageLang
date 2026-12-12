# R187: source-aware dead register copies

The compiler now removes pure TAX/TAY/TXA/TYA results that are unused before
being overwritten. It checks candidates in reverse order against the instructions
still retained, then builds fresh register-byte/NZ facts from the reduced text.
Virtual private scalar, parameter and arena assignments are explicit register
consumers. Unknown or malformed source events stop the proof. Existing machine-only
queries and earlier load optimizations retain their behavior.

| Original profile | R186→R187 PRG | R186→R187 cycles | Fewer cycles |
|---|---:|---:|---:|
| Primary static leaf | 240→238 B | 1,084,165→1,041,285 | 3.955% |
| Primary static nested | 314→312 B | 2,187,157→2,144,341 | 1.958% |
| Primary stack nested | 398→397 B | 3,220,591→3,199,183 | 0.665% |
| Default-entry static nested | 302→301 B | 2,499,277→2,477,869 | 0.857% |
| Default-entry stack nested | 398→397 B | 3,220,591→3,199,183 | 0.665% |
| Expression static leaf | 247→246 B | 1,127,045→1,105,605 | 1.902% |

The other eight original profiles and six public shift examples retain their
exact images/timings. Both conventions remain in the primary analysis:

| Workload | Static PRG / cycles | Stack PRG / cycles |
|---|---:|---:|
| Branch | 314 B / 1,387,169 | 342 B / 1,551,624 |
| Leaf | 238 B / 1,041,285 | 277 B / 1,465,215 |
| Nested | 312 B / 2,144,341 | 397 B / 3,199,183 |

All sources remain the original first-class memory/callconv examples. Working
RAM, software arena reservations/written high water, hardware peaks, ZP claims
and every timed/lifecycle ZP interval remain equal to R186. No allocated data
is reclaimed. The original three arithmetic/copy calibration programs also
retain their exact PRGs and per-case timings.

The primary static leaf and nested profiles lose two executed copies per
iteration (four cycles); other changed profiles lose one (two cycles). Aggregate
instruction savings are42,880/42,816/21,408/21,408/21,408/21,440 cycles respectively.
Independent stepping of all36 primary/default zero/one/255-count controls
reproduces exact saved cycles/instructions and separates instruction costs from
retained branch/index page costs. These benchmark gains have no page component.

The full344-program corpus changes three programs:

| Source basename | PRG delta | Cycle delta |
|---|---:|---:|
| abi_calls/nested_stack.zp64 | -1 B | -96 |
| word_store_streaming.zp64 | -3 B | -6 |
| stack_direct_byte_conditions.zp64 | -1 B | -6 |

Five actual one-byte transfers account for all five saved bytes; eight additional
decoded transfers belong to the benchmark profiles. Test-only labels reassemble
byte-identically before decoding AA/8A/A8/98 opcodes. Executed deleted transfers
account for all108 corpus cycles saved, with no branch/index page component.
The independent trace now checks memory-value assertion hooks, including the
word store across C1FF/C200, using the full host runner's zero-cost hook protocol.
Source outputs, hook/instruction counts and cycle totals match both saved phases.
Common R137–R187 history over the original321 programs now totals -5486 B/-71355cy.

A virtual assignment reads its declared register even if its original physical
store was removed in an earlier pass. The new opt-in query validates complete
marker fields for private scalar/parameter/arena stores and marks their A/X/Y
consumers. Known producer/selection notes remain notes; unknown/malformed source
events close a proof. Actual calls/control edges remain real instructions. The
idempotent cleanup uses the same source-aware flag query, so unknown flag events
cannot be bypassed by its dead-NZ fallback.

Never assume all candidate copies disappear and later restore readers. For
TAX; TXA; STA output; LDX#0, pretending TXA absent would make TAX look dead; a
restored TXA would then read the wrong X. The pass checks each deletion against
the current retained reader graph. Its memo cache resets on every query. It then
reruns byte/NZ analysis from scratch; facts supplied by a removed definition
cannot certify later identity rewrites. All actual calls/returns, A/X/Y/P/SP,
source events, source/allocator labels, data accesses and hardware-stack events
remain. Image/hardware/arena observers and public/module/DLL/placement roots
retain their guards. No source syntax, calling convention or CLI flags change.

Verification passes1317 Zig and14 report tests; twelve added tests cover source
consumers, malformed/unknown events, all four copies, joins/backedges, partial
flags, retained readers, fresh byte facts and actual public/image/hardware/arena
observers. Full host:229 language pass,571 expected compile failures,9 expected
runtime failures,109 smoke cases. All74 section fixtures and the focused2-step
original static leaf VICE plan pass.

Fresh source domains total696320 paired native inputs, with696320 further
executions of the same inputs through complete hardware-byte/bus checking.
Exact image and complete source-protocol proofs transfer7299072 previously
executed oracle cases; these are not fresh Peddle runs. Additionally,4128768
instruction-probe pairs cover21 actual assembled probes, all256 status bytes
(including D), all256 source bytes and three other-register patterns. They execute
RTS and compare raw A/X/Y/P/SP/return PC, source storage, ordered virtual source
observations and all256 hardware-stack bytes. Probe labels reassemble without
changing bytes. The source arithmetic ABI remains D-clear.

Independent validation reconstructs dead-copy deletions in reverse order using
a separate NMOS def-use model and typed source reads. It builds new symbolic
byte/memory versions after those deletions before checking any idempotent ones;
production IDs/certificates are never imported. Seventeen false certificates
are rejected; two unrelated X/Y source-event controls are accepted, confirming
that the proof uses actual consumers rather than a benchmark pattern. Six stale
protocols, an added PHP/PLP mutation and eight hardware identity categories are
checked. Sixteen actual-main, twelve exact-fit/overflow,36 timing and twelve
hotspot cases supplement the input matrices. All103 module/placement PRGs and
818 module/disk sidecars remain identical.

Verifier development caught an independent-model omission: explicit accumulator
spelling `ror a` must read A before producing carry, just like `ror`. Production
already modeled that correctly. The verifier was corrected, extra whitespace
source events were also tested, and all affected source/public proofs were
rerun. Sixteen independent model cases and an all-status-byte explicit-accumulator
Peddle control cover the correction. The old model and failing test log remain
archived; no comparator or assertion was relaxed.

Local Debug compile median changes are -1.06%/+3.09%/+3.40% for static branch/
leaf/nested, +1.57%/+1.49%/+4.12% for stack, +2.16% for expression stack.
Spreadsheet -0.69%, tic-tac-toe +0.68%. These alternating short samples retain
raw variability; they are indicative host costs, not target CPU guarantees.

Compiler: `48f62451cfff88f6571212ade242e854beec2762d0731b030b4f610f3751a55a`.
[Machine record](optimization/round187-source-aware-dead-copies.json),
[patch](optimization/round187-implementation.patch),
[corpus history](optimization/round187-comparison.md) and
[final audit](optimization/round187-final-audit.json) retain the complete source,
protocol and impact history. The audit verifies2598 unique evidence hashes,
20 original source copies, four standalone primitive source/driver copies and
byte-identical record replay. R185 remains the separately frozen pinned
Oscar64/Prog8 comparison; no competitors were rebuilt for R187.

The next target has larger data-traffic and RAM potential: primary static leaf
still copies workload_run_state into workload_step_state every iteration, then
reads the unchanged formal inside its inlined helper. The two actual absolute
stores cost2040 cycles at count255. If a readonly, private, stable caller-word
alias is proved, removing them offers85,760 instruction cycles over the original
protocol, six code bytes, and potentially two data bytes. This is unimplemented;
layout, alias/source events and storage reclamation remain unproved. Keep caller
loads/raw ABI intact, virtualize the parameter assignment, and redirect reads
only after proving source stability through other-argument preparation and every
body read. Unknown writes/calls, aliases, escapes, recursion and public roots
must decline. Existing leaf_coalescing handles only one-argument, one-return
leaves and globally rejects configured ABIs; this actual helper has two arguments
and a const. Extend eligibility/proof rather than deleting global gates blindly.
[Measured next-target evidence](optimization/round187-next-parameter-copies.json).
