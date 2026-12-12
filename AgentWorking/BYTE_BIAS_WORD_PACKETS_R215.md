# R215 candidate: complete byte bias and retained word packets

R213 `247e2f93…` is the frozen compiler baseline; R214 adds the six real-call
profiles to the original24. R215 production is verified as `16986594…`; final
installation status is recorded in `NEXT_FEATURE_PLAN.md` and the round's
`installation.json`. Main thread only. Existing first-class sources and all104
prior archived source artifacts are unchanged; no new compiler flags or language
features. Two additional first-class runtime fixtures are kept separately.

Measured native output still spills widened low bytes to add high constants,
including `$81`, and real static nested calls reload freshly stored words for
doubling. Stack-only and TAY-only matcher domains currently miss these forms.

Implemented bundle:

1. Share the existing carry-based widened-byte recipe with ordinary owned static
   RAM. Keep the original stack API/domain proof; static uses an independent
   all-static program/storage/image/observer proof. Retain complete AX, actual
   source values/parameter widths/frame cells and required Y/C/V/NZ restores.
2. Generalize eligible high constants from0..8 to packed BCD constants with
   upper nibble0..9 and lower nibble0..8. Then both possible low carries produce
   the same high byte under binary and NMOS decimal ADC, with high C/V zero.
   Decimal/invalid-BCD equivalence must be checked natively, not assumed. Reject
   nibble9 and non-BCD upper nibbles; keep branch worst-case and image budgets.
3. Recognize actual PHA/PLA word-add/doubling packets alongside existing TAY/TYA
   forms. Keep both stores and actual spill/payload/SP. Doubling uses ASL/ROL
   only in the D-clear source domain with removed overflow definitions proved
   dead against the whole removed set. Raw configured/public call boundaries
   and the general retained ABI stay intact. New hardware packets require
   observer guards and no source events or alternate entries inside the window.

Use tests before/with implementation, then measure all30 profiles and the full
corpus against R213. Preserve module/placement/public controls, exact source
archives and original/prior histories. Check full parameter bytes and actual
JSR/RTS in the six explicit-call profiles. Separate arbitrary-status bias proof
from D-clear shift proof. Keep all growth and per-case regressions visible.
Use Peddle for targeted/full-source tests; batch VICE after the measured bundle.

References: pinned Oscar64 native register liveness/call-preservation and
ASL/ROL lowering, plus pinned Prog8 push/pop and extra-register assembly cleanup.
Apply target-aware ideas without copying their ABI or weakening ZeroPage's
source/public/memory constraints. Do not treat nominal byte counts as PRG size;
R214 demonstrates an alignment-fill counterexample.

## Measurements against R213

All30 profiles have fresh before/after Peddle measurements:7,070 invocations per
compiler. Four profiles improve;26 are exact, including every stack counterpart.
Every case delta is retained and none regress. These are workload-specific gains,
not a compiler-wide percentage.

| Profile | PRG bytes | Protocol cycles | Working RAM | HW peak |
|---|---:|---:|---:|---:|
| Static XOR with retained root |258→257|1487277→1421845|20→20|9→9|
| Static direct XOR |227→224|1057248→980905|16→16|4→4|
| Explicit-call static leaf |258→250|1700525→1604077|19→17|6→6|
| Explicit-call static nested |379→332|3667806→2973917|27→23|9→9|

The explicit nested profile is18.92% faster and the leaf5.67%. The XOR profiles
improve4.40% and7.22%. Across these four separate images:−59PRG bytes,
−932112 protocol cycles and−6 working bytes. ZP touches, software-stack
written/reserved and peak hardware usage remain equal. The explicit nested
image has295code bytes/23working bytes; its retained stack counterpart remains
359PRG bytes/332code bytes/13working bytes/2936951protocol cycles. Compare the
complete memory and calling policies, not just cycle totals.

The word-packet change exposes already-proved operand selection and typed
private scalar storage cleanup. Three private u16 cells across the two explicit
static images disappear: `workload_step.adjusted`, `workload_mix.adjusted` and
the mutable `workload_update.delta`. The new matcher itself keeps both stores;
later existing passes remove storage only after it has no remaining real read.
Original AST types/mutability and full parameter cells remain. Actual assignment
values are published from actual AX; no RAM or CPU shadow is supplied. This is
private local reclamation, not a reduction of formal parameter widths.

The350-image corpus consists of348 retained inputs plus two new runtime fixtures.
Four retained programs save24B/4420cycles; the new static fixture grows519→522B
and improves966→923cycles. Its stack counterpart stays675B/1158cycles.
All32 literal fixture assertions pass per compiler. Combined350-image changes
are−21B/−4463cycles; working/ZP claims in these changed corpus cases remain equal.
The original321 exact-input R137 history is−6156B/−106917cycles, separately from
the calling-profile totals and additive fixtures.

## Attribution and verification

Separate full-CLI bias-only and word-packet-only components retain all30 profiles.
Nested: bias376B/3560830cy, word335B/3080893cy, combined332B/2973917cy.
Leaf: bias258B/1689837cy, word250B/1614765cy, combined250B/1604077cy.
Both XOR gains come from bias selection. Fresh timings or explicitly checked
identical PRG/assembly/labels/maps bind every component. All900 changed-profile
case pairs also have fresh per-PC opcode/cycle traces: they reproduce every
saved instruction/cycle count and independently separate base NMOS instruction
costs from branch/indexed residual costs. Full per-case data and regressions are
retained, rather than extrapolating one hot input.

* Initial tests failed for the three positive new domains; six new matcher tests
  and one complete-pipeline test now pass. The pipeline test checks real calls
  and original full u16 parameter/result types in both explicit conventions.
  Full1475Zig/14report/4byte-protocol/4real-call tests pass;74 section fixtures
  reproduce identical PRGs after stripping section comments.
* Full host235language-pass/571compile-fail/9runtime-fail/109smoke passes.
  All103 module/placement PRGs and818 sidecars remain exact. Unsupported syntax
  and invalid unused declarations still go through the original full frontend.
*724 actual backend-selected native kernels pass8,377,088 native pairs. Bias
  covers all90 eligible BCD high constants, low constants3/255, owned/arena
  sources and PHA/TAY forms, all byte inputs/C-D-I-V settings plus raw-P
  supplements. Word doubling covers every AX word with D-clear/C-I-V; word
  commuting covers every AX word/two RHS permutations/C-D-I-V. Both domains
  check actual writes, raw endpoint CPU, spill values/SP and live stack; binary
  words additionally use an independent modulo16 oracle. Read identity/count
  checks distinguish retained reads from deliberately removed pure copies.
  Derived remaining registers/four rotating SPs are not an all-state Cartesian
  theorem. Decimal bias equivalence is distinct from binary-source shifting.
*278528 complete-source native pairs cover the four changed families: all65536
  seeds/count1 plus16 word edges/all256 counts each. They compare full raw root
  and5,955,584 physical call/return boundaries, actual typed parameter RAM,
  and2,938,880 newly reclaimed local assignments (old physical RAM versus new
  actual AX). Complete CLI source/AST/frame inventories independently bind
  their types and cells. Retained PHA/PLA and actual ordered hardware journals
  match; only exact certified old bias spill pairs and their unconsumed freed
  current-SP idle reads differ. Actual return bytes map only through validated
  JSR callsite identities. Peddle's direct PLA consumer is checked at native
  instruction boundaries. Source domain is binary arithmetic/SPf7; this does
  not assert raw equality at every internal instruction or every unchanged
  nonreclaimed local value.
* Three independent adverse cases reject. An actual extra balanced PHA/PLA
  preserves raw final CPU, all physical call states, parameter values, tracked
  source values and output on its witness, but fails the hardware journal.
  Wrong local identity and parameter address also fail while final CPU agrees.
* Normal-IRQ VICE passes74 source oracle cases/16steps: four changed profiles,
  two real stack controls, and both new fixture helper sets. Original native
  code/data stays exact; only the four-digit BASIC SYS selects an external
  harness. Fixture helper arguments use actual static symbols or independently
  planned source stack frames. Original host-only test6502 assertions run in
  Peddle; VICE checks the real original helper word returns directly. Unwrapped
  images remain the timing/size artifacts.

The final normal CLI has380 fresh exact emissions (350 corpus plus30 profiles)
against the executed prototype: PRG/assembly/labels/normalized maps all agree.
This transfers the prototype's host/source/performance/VICE evidence after a
test-only/debug-source change; final compiler16986594… is retained separately
from prototype72931d33…. Component/QA shims are archived under `temporary/`
and not imported by production. No subagents, commits or remote actions.

## Measured next opportunity

The stack fixture's literal selection note interrupts the raw nine-line matcher,
and its TAY return form also has stricter live-output costs. Merely deleting a
comment is not evidence that a faster recipe is legal. Source-aware matching may
cross only proved nonconsuming selection notes and must preserve actual source
publication/label order. Keep the worst-case cost and memory/image guards.

A larger opportunity is precise return-output demand across actual source
callers. `docs/abi.md` distinguishes declared A/A-X returns, caller-clobbered
state, stronger existing root guards and observable machine conventions. Audit
all of these, including internal forwarded-register facts and actual emitted
continuations, before relaxing any root's raw Y/flag requirement. Do not globally
mark outputs dead at every RTS or silently assume runtime/KERNAL callers have
the ordinary source ABI. Keep mode flags/SP, public roots, full parameters,
source values and unknown/observer callers protected. Use all30 profiles and
the new static/stack fixtures to select the next broader register/loop bundle.
