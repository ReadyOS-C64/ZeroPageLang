# R39: existing pointer-field representation repair

Accepted final compiler: `34b994f92b2be98a0c8b6f5afa37c236666c285f85944782011e5b3d26cc5c61`.
This is a correctness prerequisite for typed optimization, not a size/speed win.

The existing two-byte near-pointer/nullable-pointer layout was sometimes handled
as a numeric-only word test. Field getters discarded the high byte; supported
initializers/stores and pointer-valued block results had related width holes.
The emitter now uses the data-width predicate at those sites without broadening
arithmetic gates or raw pointer construction/coercion. Two-byte pointer-backed
field access at offset255 materializes an address rather than wrapping Y.

An effectful index exposed a second bug in the initial private candidate: a
pending pointer stored in global math scratch was clobbered by a callee's word
comparison. Each emitted dynamic pointer-field store now owns a distinct two-byte
resident runtime word. No ZP/overlay/noalias/re-entrant storage claim is added.
Other numeric word-field pending-scratch paths remain a separate audit target.

Integration then exposed a third hole that isolated field tests missed: ordinary
record copies still copied only one byte of pointer and optional-pointer fields.
`make(ptr)` → caller aggregate → `read(holder)` failed the new real host fixture.
The narrow storage repair copies both bytes recursively; existing whole-record
range loops remain byte copies. The first R39 emitter-only candidate and failed
logs remain immutable; accepted output lives under `build/opt-after/round39/final`.
No additional source grammar or module/stack aggregate export support is implied.

## Verification and impact

742 units (728 compiler +14 runner), full host174language/546compile-fail/
7runtime-fail/109smoke,74section fixtures,96demos and8report tests pass. All288
prior complete PRG/ASM/label triples, input hashes and ZP policy records are
identical to accepted R38; their timing is identical too. The289th source is a
new regression:732B,1418stepped cycles,357instructions,8hooks. Its old output
fails, so it has no valid before timing or optimization percentage.

Actual final CLI output binds19 emitter and8 aggregate complete source triples
to the frozen private native matrices. The remaining original counterexample
has changed since R36 because of R37's domain rejection; it was freshly executed
on final output and returns source-correct18 rather than old8. Pending stores
were freshly exercised on actual final default/off/scratch/scalars images:
12,288 scoped source/alias calls, all under the existing D-clear address ABI.

Separate private matrices are reused only through exact output binding:
12,582,912 opaque pointer VALUE getter/constructor calls (6,291,456 D-set),
12,584,448 aggregate VALUE-copy calls (6,292,224 D-set), plus16,128 scoped source
controls. The exhaustive VALUE matrices use independent AXYP/SP/full64K RAM
oracles and zero masks; they do not dereference every pointer or prove arbitrary
aliases. Scoped indexed/indirect controls have their own documented domains.
These are correctness proofs, not before-wrong-code performance equivalence.

Raw emitter module relocation-anchor and allocation-failure checks pass. Actual
CLI pointer/aggregate export probes remain rejected by the existing scalar-stack
module validation; there is no newly accepted pointer-field DLL payload theorem.
Successful relocation output identity and failing allocation cleanup are separate
evidence. Existing public module/loader/placement target bytes are unchanged.

Evidence: `optimization/round39-{final-source-freeze,build-verification,
corpus-invariants}.json`, before/after/comparison reports; final native bindings;
frozen `build/pointer-field-width-agent/proof.json` and
`build/pointer-field-aggregate-agent/proof.json`. Latest real VICE/ROM gate remains
R30. Branch shortening, local placement and corrected access lineage remain next.
