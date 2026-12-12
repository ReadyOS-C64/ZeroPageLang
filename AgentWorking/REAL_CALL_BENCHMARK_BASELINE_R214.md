# R214: explicit native-call baselines and module census

The installed compiler remains R213 `247e2f93…`. This increment adds measurement
coverage and a read-only opportunity census; it does not claim another compiler
optimization or repeat R213 savings as new gains. Main thread only. Existing
first-class artifacts, original24 profiles and98 source archives are unchanged.

## Six additional source artifacts

`examples/benchmarks/calls/real_calls/` contains matched branch, word-leaf and
nested pairs. Arithmetic helpers explicitly declare `.static` or `.stack` in
their function calling convention; drivers remain static. Memory regions and
the256-byte stack arena are ordinary source declarations. The runner validates
that each pair differs only in those conventions and the arena declaration.
Original private-helper profiles stay separate: they allow inlining and closed
recurrences, whereas these profiles require actual native parameter calls.
The runner reads the sources; it never regenerates or rewrites them.

Fresh Peddle measurements compare the frozen R212 `aa1ed075…` and installed
R213. There are1,414 timed invocations per compiler:257 branch and225 leaf and
nested cases for each convention. All inputs use the existing independent
integer/output oracle. Startup and teardown remain outside timed calls.

| Explicit helper ABI/profile | PRG bytes R212→R213 | Protocol cycles R212→R213 | R213 code bytes | Working RAM | Lifecycle ZP touched | Software written/reserved | HW peak |
|---|---:|---:|---:|---:|---:|---:|---:|
| Static branch |310→310|1765929→1765929|277|19|2|0/0|7|
| Stack branch |310→310|1543400→1543400|280|16|6|3/256|6|
| Static leaf |258→258|1700525→1700525|225|19|2|0/0|6|
| Stack leaf |253→254|1459815→1416967|227|13|6|4/256|6|
| Static nested |379→379|3667806→3667806|338|27|2|0/0|9|
| Stack nested |365→359|3108151→2936951|332|13|6|17/256|8|

Memory/HW figures are equal between these two compilers. ZP columns count actual
lifecycle touches, not a claim that every other system ZP byte is available.
Code bytes come from actual map sections; PRG bytes also include resident data,
launcher and file overhead. Complete footprints include loaded extents, working
sections, timed versus lifecycle ZP, software written ranges/reservation and
hardware usage. The stack/leaf one-byte growth is retained. All1,414 per-case
deltas are saved; none regress. Static versus stack costs reflect the actual
source policies and current optimization domains, not a universal ABI ranking.

All three new stack images are exact copies of their corresponding original
R213 stack profile outputs. Their measured gains reproduce R213; they must not
be added to R213 totals as independent compiler savings. The explicit static
profiles retain real calls that the original private static profiles may inline.
No competitor comparison is refreshed here.

## Behavior and measurement checks

The additional24 native traces per compiler observe160 actual helper entries
and returns, covering zero trips, wrapped words and branch transitions. The
verifier steps actual Peddle instructions, recognizes executed JSR targets,
reads complete parameter bytes from named static cells or the actual software
FP, and checks expected full AX word returns. It checks physical JSR/RTS return
addresses and SP, live caller-stack bytes, independent final output and restored
software FP/SP. It never supplies shadow registers or assumes a source call
survived optimization. All320 typed entry/return events across the two compilers
match. Source traces use binary arithmetic; this is not an arbitrary-status or
exhaustive all-input ABI proof.

Six actual executable mutants replace a required JSR with three valid NOPs
while keeping sidecars unchanged; all reject. Four persistent runner tests cover
source/ABI divergence, wrap-boundary call oracles, immutable input history and
per-case regression retention despite aggregate gains. They are wired into
`zig build real-call-calibration-test` and `optimization-report-test` (14report,
4byte protocol and4real-call tests pass). No compiler source changed, so the
existing1468-test/full-host R213 compiler gate remains the compiler evidence;
it is not reported as a fresh R214 full-suite run.

The C64 batch passes42 source oracle cases/12steps across all six R213 images,
with IRQs enabled. As in R213, an external machine harness calls original native
bodies at original addresses. Only the same-width BASIC SYS target changes;
all original native code/data bytes are exact. Seven seed/sample/count cases
per image include0,1,2,15,16,17,255 counts. The original unwrapped images supply
size and timing. VICE artifacts bind to final runner output through exact images.

Inputs, source snapshots, frozen compilers, library/runner/dependency hashes,
native traces, complete per-case timing and footprint reports are retained under
`build/opt-after/round214/real-calls-r212/` and `real-calls-r213/`. `--reference`
requires the same source, timing engine and verifier. An output directory rejects
changed frozen inputs. Earlier development runs are retained separately and
are not added to the authoritative case count.

## Module opportunity census: unshipped

The actual100 module-root PRGs from the R213 corpus were run through existing
pure-transfer and literal-value cleanup APIs in a standalone read-only probe.
Eight module images offer eight nominal transfer bytes, but only seven PRG
bytes: alignment padding absorbs one byte in the KERNAL bank-hardening example.
Twelve images offer70 native/PRG bytes of literal cleanup, all in host driver
code outside the relocatable payload. These are separate candidate passes;
their savings have not been composed or treated as performance gains.

Every candidate assembles. Full-text edits are deletions of the expected pure
operations; relocation notes and each anchor's following operand instruction
remain exact. This is opportunity evidence only. Public entry CPU/state,
ordinals, full parameter/result/frame contracts, dependency lifecycle and actual
relocated execution have not been proved for these candidates. Generic literal
cleanup's machine-only demand is insufficient for source-value publications.
No module exclusion or production compiler pass was widened.

The census driver is archived at
`build/opt-after/round214/temporary/.r214_census.zig`; restore it at repository
root to replay its relative imports, then remove it after running. The audit
script and every candidate are retained under the same round directory.

## Next implementation

`build/opt-after/round214/profile-builds.json` inventories all30 distinct profiles
(original24 plus these six). Include all30 in subsequent compiler size/perf
analysis, retaining original/pre/prior baselines and reporting policy groups
separately. Do not require competitors to adopt an invented stack convention.

Prioritize a broader register/operand-selection or loop transformation using
the actual real-call emissions and targeted Peddle measurements. A module-body
bundle must explicitly preserve public roots, type/frame/state layout and
relocations before replacing byte equality with semantic/interface proof.
Avoid a round devoted solely to the census's eight one-byte transfers. Keep
first-class source declarations, optional batched VICE and main-thread-only work.
