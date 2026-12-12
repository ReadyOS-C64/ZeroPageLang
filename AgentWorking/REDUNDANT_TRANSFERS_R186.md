# R186: redundant register transfers

The compiler now omits an idempotent TAX/TAY/TXA/TYA when its source and
destination already hold the same byte, and either N/Z already describe that
byte or both flags are dead after all planned removals. This is a late,
transfer-only mode of the existing register value engine. Its earlier load
optimization remains unchanged. Every load, store, source marker, allocation,
label, actual call and hardware-stack event remains.

| Original profile | R184 PRG | R186 PRG | R184 cycles | R186 cycles | Fewer cycles |
|---|---:|---:|---:|---:|---:|
| Primary static leaf | 241 B | 240 B | 1,105,605 | 1,084,165 | 1.939% |
| Default-entry static leaf | 213 B | 212 B | 1,182,365 | 1,160,925 | 1.813% |

Each removes one two-cycle TAY per iteration: 21,440 cycles across the original
225-case protocol, including 10,720 iterations. Independent instruction stepping
at zero/one/255 counts reproduces the per-case measurements and attributes the
whole gain to that instruction. There is no benchmark branch/index page effect.
The other twelve original primary/default/expression profiles and all six public
shift sources retain their exact images and timings.

Both calling conventions remain in the current primary analysis:

| Workload | Static PRG / cycles | Stack PRG / cycles |
|---|---:|---:|
| Branch | 314 B / 1,387,169 | 342 B / 1,551,624 |
| Leaf | 240 B / 1,084,165 | 277 B / 1,465,215 |
| Nested | 314 B / 2,187,157 | 398 B / 3,220,591 |

These remain the original first-class memory/callconv examples. Working RAM,
software arena reservations, written high water, hardware peaks and all timed/
lifecycle ZP ranges remain equal to R184. Primary leaf working RAM is21 B,
hardware peak4 B, timed/lifecycle ZP2 B. Default-entry leaf retains19 B working
RAM and hardware peak2 B. Stack examples still reserve256 B separately; no
allocated storage is reclaimed by deleting instructions.

The full344-program corpus changes five images:

| Source basename | PRG delta | Cycle delta |
|---|---:|---:|
| mixed_induction.zp64 | -3 B | -6 |
| word_low_zero.zp64 | -4 B | -6 |
| stack_known_base_bridges.zp64 | -2 B | -4 |
| stack_known_base_parameters.zp64 | -2 B | -4 |
| stack_word_types.zp64 | -2 B | -4 |

Thirteen one-byte transfers account for all13 saved bytes. An independent
label-and-reassemble audit decodes actual AA/8A/A8/98 opcodes and reproduces the
old PRGs byte-for-byte; two more decoded transfers belong to the benchmark
profiles, not the corpus total. Executed deleted transfers save26 corpus cycles.
The word-low-zero case incurs two extra retained-branch page cycles, leaving24
net cycles saved. Every changed corpus program is faster overall; all data,
source assignments and stack allocations remain. The common original321-program
R137–R186 cohort remains at -5481 B/-71247cy: these five cases were added after
that cohort, and their gain is not falsely added to the older cumulative total.

Value numbers name bytes rather than locations; writes invalidate aliases while
old register values remain distinct. New NZ provenance names the byte that last
established N/Z. A comparison or partial/unknown flag definition invalidates it.
Labels, calls, memory/stack and mode barriers reset facts. Equal destination and
source bytes after CMP do not imply equal current flags. Exact same-NZ deletion
and simultaneous dead-NZ proof are recorded separately. All tentative and exact
transfer removals participate in the maximal NZ query, so disappearing flag
killers cannot certify another deletion. Restoring a rejected transfer adds an
NZ definition and reads no NZ bits. This argument is specific to NZ; it must not
be generalized to register dead-output queries that restore register readers.

Source image, physical-stack, arena, public/module/DLL and placement guards
remain. The new hardware observer unit test initially failed: the static path
used the older LocalShrink guard without protecting physical stack observation.
Transfer-only mode now uses the existing stack-observation-protecting guard,
even for static source. The rejected compiler SHA c717a49fc14e0e2cf0e65ea9d654fd1a359a836e1229ac8f99b2bff5291d8391
and its failing unit log remain under round186. Its provisional host run was
deliberately terminated and is not verification evidence. All final images and
checks were rebuilt/rerun after the correction. The failure was fixed by a
stronger production guard, not by weakening the test or runtime comparator.

Nine added unit tests exercise all four transfers, unknown incoming values,
constant/owned-memory identities, live flags after CMP/BIT/INC, simultaneous
flag dependencies, virtual source markers, barriers/joins, actual public/image/
hardware/arena observers and retained loads/stores. All1305 Zig and14 report
tests pass. Full host:229 language pass,571 expected compile failures,9 expected
runtime failures,109 smoke cases. All74 section fixtures and the focused2-step
static leaf VICE plan pass.

Fresh native source inputs total139264 paired calls; the same139264 inputs are
also rerun with the stronger complete hardware byte/bus engine. Distinct source
inputs and repeated executions remain separate. Complete identical-image/source
protocol proofs transfer7856128 earlier oracle cases. Additionally,1769472
instruction-probe pairs cover all256 status bytes (including D), all256 source
bytes and three other-register patterns across nine actual assembled probes.
They execute RTS and compare raw A/X/Y/P/SP/PC, relocated source storage and all
256 hardware-stack bytes. The source arithmetic ABI remains D-clear; all-status
transfer probes do not broaden it. Twenty-eight false byte/NZ/edit certificates,
six stale protocols, an extra PHP/PLP mutation and eight hardware identity checks
pass. Sixteen actual-main, twelve exact-fit/overflow and36 timing pairs supplement
the core matrices; twelve hotspot cases guide subsequent work. All103 module/
placement controls and818 sidecars remain identical.

Local Debug compile medians change +2.18% branch static, +3.95% leaf static,
+0.19% nested static; stack medians +1.91%/+2.31%/+1.31%, expression +1.72%.
Spreadsheet +0.36%, tic-tac-toe -0.03%. Alternating short samples retain raw
variation and are indicative host costs, not target timing guarantees. The late
mode adds a local value scan; it does not add an interprocedural pointer analysis.

Compiler: `0fe42a19eca823dd6ba4309949bd2b298096ef40aa37eb0a83a9a9ad858d12f2`.
[Machine record](optimization/round186-redundant-register-transfers.json),
[patch](optimization/round186-implementation.patch),
[corpus comparison](optimization/round186-comparison.md) and
[final audit](optimization/round186-final-audit.json) retain source copies,
baselines, exact protocols, byte/page proofs and replayable drivers. The final
read-only audit verifies2218 unique evidence hashes, all20 source copies and
byte-identical report replay. R185 remains
the separately frozen pinned competitor comparison; no competitors are rebuilt
in R186.

The next measured opportunity is the static leaf's TXA; inline/low-zero markers;
TYA round trip. TXA's A/NZ outputs are overwritten by TYA before any machine
consumer. After removing TXA, TYA becomes idempotent because A already holds Y.
This offers two more bytes and four instruction cycles per iteration, subject to
source-event/flag/public proofs and actual page measurement. It is unimplemented.
Use source-marker-aware dead-output analysis and then fresh value analysis of
the reduced program. Do not erase producer instructions across virtual parameter
or local assignments. Larger following targets remain loop-carried affine
strength reduction and eligible hot storage within explicit ZP ownership.
