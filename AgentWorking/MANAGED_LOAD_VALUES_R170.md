# R170: agreed managed scalar load values

The same emitted-byte value engine now works on ordinary managed static cells
without requiring a software arena. Missing SP/FP bindings remain absent. The
late planner forwards validated resident LDA/LDX/LDY only when every reached
caller/path agrees on the loaded byte. It shares its immutable certificate with
the existing private arena and pointer plans. Initial bytes stay unknown even
when storage directives contain zero. Unvisited, unknown or differing values
never qualify. Recursion, unsupported effects and the existing 8,192-cell /
eight-million-copy budgets retain fallback.

Numeric addresses remain distinct from imprecisely located symbolic frames:
a numeric access into any conservative frame bound declines instead of silently
creating another memory identity. Public roots beyond main, modules, explicit
placements, source/image/physical observers and opaque effects retain fallback.
Forwarded cells must be valid ordinary resident storage between 0200 and A000.
No stores, layouts or allocation policy change. Destination registers/NZ and
all other flags/register outputs remain exact.

The main static benchmark previously stopped proof at a retained numeric
absolute indexed input read. The value engine now interprets only that narrow
form when X/Y is known, the base is at least 0100, addition cannot wrap, and the
effective address is validated ordinary RAM. Forced-byte addressing, zero-page
wrap, unknown indices and MMIO/ROM remain unsupported. The general effects
parser is unchanged; this logic stays local to the interpreter. The indexed
volatile reads themselves remain in the output. This is a machine constraint,
not a language syntax extension.

| Primary workload | Static bytes | Stack bytes | Static cycles | Stack cycles |
| --- | ---: | ---: | ---: | ---: |
| branch | 329 | 352 → 346 | 1,520,053 | 1,636,113 → 1,633,029 |
| leaf | 257 | 289 → 285 | 1,277,125 | 1,584,935 → 1,583,135 |
| nested | 355 → 353 | 445 → 441 | 2,731,029 → 2,688,213 | 3,894,936 → 3,893,136 |

Primary static nested saves 42,816 cycles (1.57%) and two bytes. Two parameter
high loads become immediate zero: four cycles per iteration. Stack driver
pointer cells yield twelve cycles per branch call, eight per leaf/nested call.
These are boundary gains, not new stack-loop gains. Static branch/leaf match.

Default-entry static branch/leaf/nested use 268/221/321 bytes and
1,479,919/1,268,125/2,743,437 cycles; only nested changes, saving the same
42,816 cycles/two bytes. Default stack matches primary stack changes. Expression
static stays 247 bytes / 1,127,045 cycles; expression stack 279 → 275 bytes and
1,402,695 → 1,400,895 cycles. All fourteen original source hashes match R169.
No competing compiler was rebuilt or re-ranked.

All data maps, label order, source slots and store sequences remain. Primary
static working RAM stays 27/25/35 bytes, hardware lifecycle peaks 6/4/6, timed
ZP two bytes. Primary stack working RAM stays 24/19/19, hardware 6/6/8,
written software high-water 3/6/19, allocated 3/7/20, reserved 256 at C800.
Timed ZP stays six/four/six bytes; all six lifecycle fields and reservations
remain. Default static working RAM stays 19/19/29; expression static/stack
23/19. Only loaded code shrinks; target allocation savings are not claimed.

The saved 344-image corpus has 45 changed images, saving 525 PRG bytes and
1,439 aggregate cycles, with no measured growth or slowdown. Over the original
321 pre-R137 programs the cumulative result is 4,196 fewer bytes and 60,562
fewer cycles. Later fixtures/calibration families stay separate. The original
bounded-reduction calibration also saves three bytes / 156 cycles (629 → 626,
128,262 → 128,106); odd-factor multiply and page copy match. 626 calibration
calls pass. All 103 module/placement PRGs and 818 sidecars are byte-identical.

Verification passes:

- 1,172 Zig unit tests plus fourteen report tests; full host suite (229 language
  pass, 571 compile-fail, nine runtime-fail, 109 smoke) and 74 section checks.
- 6,397,952 source/ABI native pairs across fourteen profiles, placements,
  source-valid runtime word/local probes, and actual private/exported contexts.
  Exact raw callee A/X/Y/P/SP, typed inputs, source-local writes/values, returns,
  caller prefixes, ownership, ordinary RAM and restoration remain compared.
  Every formerly arbitrary exported prefix remains, with byte-identical images.
- 5,517,312 retained word primitive pairs with independent result/C/V/low-NZ,
  exact machine state and ordered/full arena write oracles. The word matcher
  itself is unchanged this round. Total source plus primitive pairs 11,915,264.
- Sixteen original fixed-input actual-main pairs, twelve complete overflow /
  exact-fit boundary pairs, twelve independent static/stack primary/default
  timing traces, and a focused two-step VICE run with ordinary interrupts.

No new page penalty occurs in the original matrices or boundary probes. Timing
traces attribute static nested changes to -4 cycles per iteration and stack
nested to -8 per call, with every other timing category unchanged. Boundary
programs save 20/24 bytes and 28/34/38 cycles depending on capacity/path, with
exact terminal semantic state and unchanged page categories. Their source
initialization differs from the primary harness, so report them separately.
R168/R169 earlier page penalties remain in their historical comparisons.

Six new focused tests cover load destinations/live flags, unknown initial/input
values and carry, caller/loop joins, poison, intervening writes, public/image/
hardware/alias/opaque fallback, and the narrow numeric-indexed proof. Earlier
backend tests retain independent phase-specific instruction and label checks;
their final expected compositions now include managed forwarding. Literal
initializer/affine/bridge expectations require the exact proved immediate
bytes and retain complete ordered stores, live initializer and exit flags.
Initial nine and later four stale assembly-expectation failures remain in
unit-initial/indexed logs. Final behavior gates pass without relaxed assertions.

Alternating local Debug host compile medians: static branch/leaf/nested
+6.44%/+5.36%/+5.96%; spreadsheet +0.15%, game +4.16%; ABI nested +0.96%;
branch/leaf/nested stack -1.20%/+0.18%/+0.53%; expression stack +0.17%.
Raw samples/dispersion are retained, exclude 64tass and overlap separate native
proofs. These are indicative local wall times, not target timing or a statistical
claim. General static analysis adds host work; larger target gains remain the
priority.

The approach follows the pinned Oscar64 known-data/intersection and target
register/memory demand ideas, with ZeroPage ownership and observer proofs.
Oscar64 pin 443e3232275d43e02928c5f39681ccf4186afeb8 is retained locally in
`build/optimization-research/zero-page/NativeCodeGenerator.cpp` (known data around
121/479; IsUsedResultInstructions at 857; block demand/removal near 16318).
Prog8 pin f5981a9817b8c855ebb82478cee968001b3aa4cd is retained in
`build/optimization-research/prog8-AsmOptimizer.kt`: its double-store warning
around 405 specifically guards symbolic I/O, and its store/read alias helpers
around 418–462 inform the next private-store proof. No upstream code is copied.

Frozen compiler SHA-256:
`b1d2cc7338066885f7aee07de3d5d6733c9400ab1dda3fe223a71de7e692ef80`.
Immutable inputs, results, proof hashes and implementation patch:
`AgentWorking/optimization/round170-*`; raw commands/logs/compiler pairs:
`build/opt-after/round170/`. Report generation replays with byte equality.

Next implement ownership-proved private local dead-store elimination. The
original primary nested static output has ten writes to delta/adjusted/right
with no remaining machine reads. Thirty bytes / forty cycles per iteration is
an instruction-cost estimate, not an implemented or measured gain. Keep
parameters, links, returns and reservations initially. Preserve behavior proof
through precise logical source-value events for removed private writes; do not
mask arbitrary RAM or drop source-state checks. See PRIVATE_LOCAL_DSE_PLAN.md.
