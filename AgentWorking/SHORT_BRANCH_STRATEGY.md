# R40: final conditional branch shortening

Accepted compiler: `efe4fcad17c309eff3bbbd2731202541fdf9b8ae71ff0219524c57c505a0197b`.

Pinned Prog8's `AsmOptimizer.kt` branch/JMP inversion and Oscar64's
`NativeCodeGenerator.cpp` predicate inversion/final branch sizing informed this
pass. Their implementations are references; our proof uses NMOS displacement
relative to PC after the two-byte branch, signed −128..127.

After all existing rewrites and optional ZP allocation, replace a branch over
one unconditional JMP with its inverse branch to the JMP's destination. All
eight NMOS predicates are supported. The branch target must be the immediately
following label group; the JMP must have no intervening alternate entry label.
Keep every original label/comment and remove only the three-byte JMP.

## Bounds and boundaries

`branch_layout.zig` validates paired CODE/data sections, case-insensitive unique
named control targets, known unsectioned helper paths and code-name observations.
Numeric/offset/indirect/unresolved controls, BRK/RTI, opaque source ASM, alternate
CPU/width modes, code-symbol observations and unknown CODE syntax decline.
Modules, loaders and explicit placements retain their previous pipeline paths.
Canonical numeric indexed memory used by ZP save/restore is accepted only as a
size bound, never as an alias/effect certificate.

Within one CODE scope, every span uses conservative actual-encoding upper bounds.
Forward bytes after the removed JMP must be≤127; backward prefix plus the branch's
own2bytes must be≤128. Direct/indexed memory costs up to3B. Immediates cost2B;
only truly operandless text costs1B. Parenthesized forms conservatively cost3B:
64tass can encode `(cell)+0` as absolute. Explicit `a` can be a three-byte memory
symbol even when the effect parser classifies it as accumulator/none. The size
model therefore checks raw syntax separately. Colons inside instruction text
decline. No shared effects-parser behavior was changed.

This is the final machine phase. It only deletes bytes; no later expansion,
alignment/origin directive or cross-scope branch can invalidate an admitted span.
The single pass can miss opportunities exposed by another deletion. That is a
documented limitation, not a claim of optimal layout. A future local-allocation
map replay must reconstruct this final stage after its independently replayed
allocation, rather than comparing a pre-layout buffer to final assembly or
silently skipping validation.

## Verification and measured impact

756units (742compiler+14runner), fullhost174language/546compile-fail/7runtime-fail/
109smoke,74section fixtures,96demos and8report tests pass. All289 full label
sequences and ZP policy records are preserved;103 saved module/placement PRGs
remain exact. Final independent review has76 actual64tass adversaries and16
pure/imported tests including every allocation failure. Rejected invalid controls,
named-A and parenthesized width counterexamples are retained, not acceptance cases.

Forty branch graphs cover all8predicates, page edges, exact+127/−128 and just-outside
fallbacks.655,360 paired native cases include327,680D-set, compare exactAXYP/SP
and all64K RAM with zero masks, and independently assert the logical result.
The final reviewed generator reproduces all40 complete assembly pairs/stats and
combined PRG hashes; native evidence is reused by exact instruction identity,
not counted as a second run. This does not imply interrupt/ROM/VIC timing parity.

Of289 same-input programs,72 shrink by a combined1,746B; none grow.70 execute
faster, two slower. Core has49 selected forward sites under each policy and saves
147B: default4304→4157B /551620→537218cycles; scalar3989→3842B /
536273→523408; scratch4315→4168B /550273→536347. Actual final CLI triples match
the assertion-checked private profiles completely, and fresh host metrics agree.
An actual production-pass replay of each prior core ASM reproduces complete final
ASM and the49site/147B stats. Timing includes layout/page effects.

Two SoA policy variants shrink1413→1410B but slow11072→11086cycles (+14/0.126%).
Four fresh source traces each check all24assertions and reproduce frozen metrics.
Instruction buckets prove −22branch-base cycles, −3JMP cycles, +39indexed-read page
cycles, and zero change in all other buckets. Thus the branch saves25structural
cycles while moved data incurs39page penalties. Keep this tradeoff; a future
layout cost model should use this evidence rather than hiding the rows or adding
benchmark-specific exceptions.

Evidence: `optimization/round40-{source-freeze,build-verification,
corpus-invariants,native-provenance,core-profiles,cumulative-summary}.json`,
before/after/comparison reports; frozen `build/opt-after/round40`; original
`build/short-branch-implementation/native-proof.json`; independent
`build/short-branch-qa-agent/numeric-indexed/review-provenance.json`.
Latest real VICE/ROM checkpoint remainsR30; this batch used fast Peddle.
