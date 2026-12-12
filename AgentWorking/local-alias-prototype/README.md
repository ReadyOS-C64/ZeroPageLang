# Private whole-image local/parameter alias-proof checkpoint

Frozen review checkpoint; **no allocation or production edits**. This directory extends the previously frozen [owning typed-facts producer](../README.md) without changing its source, patches, binaries or proof. Its actual CLI baseline is frozen R32 `4078433861fd0ceb29e63fe131f824fced1c6ab8144267aba598e5a9cfb0097a`; later production rounds are not implicitly certified by these R32 line/address identities.

## What is concrete

* `local_alias_proof.py` is a pure read-only object/span/origin/decision prototype. Inputs identify complete typed objects, canonical frames/offsets, full access widths, finite origin sets, a possible future admitted ZeroPage mask, explicit escapes and the retained layout-observer barrier. Unknown, unsupported, cross-base, out-of-object and wrapping accesses fail closed. It never rewrites target code or assigns an address.
* The real private CLI emits actual post-optimizer/pre-ZeroPage assembly, the actual `storage_model.Model`, retained typed AST/owner facts and an owning inventory. The original producer files remain unchanged; only the new `src/` copy in this directory is instrumented.
* Separate **field views**, captured at actual recursive struct-slot creation, add exact parent-root index, byte offset, width, type/enum names and array length/element width. These are owned layout descriptions, not independent roots/cells or claim candidates. Core has 71 whole roots, 38 scalar cells and 24 field views. All 24 offsets are checked against the real canonical model.
* Generic typed-source pointer constraints propagate through actual calls, arguments, local assignments, address-of field aliases and pointer returns. Core converges to 13 pointer bindings with two source aggregate roots (`main.game` and `findWinningMove.trial`), preserving field aliases. This is a **conditional source-origin closure**, not an assumption that arbitrary native pointers have those roots: exported/configured ABI pointer inputs are seeded unknown, even when main also supplies a finite origin. Unbounded/unknown writes can clobber pointer cells, so source constraints alone are not a pointee certificate.
* Whole-image machine scanning covers direct, indexed and indirect byte effects, canonical cross-base references and unmodeled foreign/indirect control effects. Fixed pointer **storage** slots are distinguished from their unknown final pointees. Actual before addresses are used for diagnostics/literal-footprint checks only; before-only nonoverlap never certifies a future placement.

`case-manifest.json` binds all seven actual source cases to **identical complete PRGs, assembly and labels** between the private reporting CLI and the immutable R32 compiler. It also binds actual pre-ZP buffers, real canonical models, source/field inventories and typed AST hashes. No source-only generator or reconstruction from final assembly substitutes for the captured phase.

## Current results, including existing parameters

| Case | Private local candidates | Current allocated parameter claims | Proven local / parameter cells |
|---|---:|---:|---:|
| Core, each default/scalar/scratch source | 38 | 0 / 25 / 0 | **0 / 0** |
| Unknown public/native pointer forwarded to private helper | 1 | 1 | **0 / 0** |
| Integer-derived neighbor-base alias | 2 | 0 | **0 / 0** |
| Exact bounded aggregate-copy control | 1 | 0 | **1 / 0**, conditional on normal unique future ownership/policy prerequisites |
| Literal `$FFFF` word-read wrap frontier | 1 | 0 | **0 / 0** |

The bounded-copy control has no unknown indirect effects and an exact closed copy loop inside whole objects, so it demonstrates a usable proof path rather than an always-false API. It is not a locals-enabled after compiler or speed result. The core's 38 cells remain a ceiling; its current 25 parameter placements are **not treated as already-safe axioms**.

For core, actual machine evidence is 712 direct effects, 33 indexed effects and 34 indirect effects. Twenty-two indexed effects receive complete closed generated-copy-loop certificates: zero X initialization, unique body entry, load/store byte pair, INX, numeric CPX count in 1..255 and matching sole backedge. Alternate entries/address references invalidate the certificate. Remaining indexed effects are seven immutable-table reads, two Trial stores and two compiler switch-table reads.

The generic source/layout join is substantially narrower than unbounded machine envelopes:

* Seven actual `ForStmt` range bounds, with separate loop IDs and capture identities.
* Literal immutable table payload intervals, conditional on proving no writes to that table.
* A derived monotonic-false Boolean implication: the guarded index lies below its actual comparison bound. The source flag must never be reset true and its storage must be protected from clobber.
* **73 source-access records, 70 conditionally contained** inside actual complete object roots. The remaining three are the moves/history accesses indexed by the mutable counter.

These source records are not one-to-one instruction annotations. Exact source-site/lowered-access linkage, pointer/capture/table-clobber induction and the remaining counter effects are still prerequisites. Nine remaining indexed operations have useful source bounds available, but must not be declared discharged merely because an alias spelling and owner match. The two generated switch lookups need an actual guarded-dispatch range proof. All 34 indirect effects still need checked root/span provenance at the actual lowered access.

[Per-cell matrix](core-gap-matrix.md) and `core-gap-matrix.json` list all **38 local + 25 existing parameter** rows. Each row explicitly carries the 34 indirect, 11 indexed and three source-counter proof obligations; concrete unbounded-index before-envelope hits are additional diagnostics, not a narrower valid-native-input filter. `cases/*/alias-decisions.json` retains every site/reason, while `source-bound-joins.json` records actual intervals, views and unresolved premises.

## Counter frontier: real joins, not a guessed game invariant

`counter_frontier.py` discovers the field's actual affine +1 assignment, zero-valued constructor return, nonrecursive call graph and main reset/call segments. It computes conditional delta candidates and the actual maximum prefix of ten without a function-name allowlist. This is **not yet an inductive counter certificate**.

Actual field metadata shows history offsets 18 and 38, counter offset 58 and total object width 65. The second history's index ten writes bytes 58–59: it overlaps the counter while remaining inside the complete object. Therefore “counter stays at most ten” cannot silently survive that store. The correct next refinement is a context-sensitive per-root effect trace: carry the counter interval at each array access; apply the exact store footprint; **kill/havoc the counter** on overlap; reject any later counter-indexed access until a constructor reset or a real narrowing proof. The actual fifth two-increment call can reach this terminal overlap; subsequent fixed-offset operations must be checked rather than assumed irrelevant. This checkpoint exposes the alias explicitly and authorizes no bound based on ignoring it.

Source addressing/arithmetic may use the **existing D-clear ABI** in `docs/abi.md` (normal BASIC SYS entry; foreign/bare callers establish D clear). This is not a new native-input mask. Retained SED/opaque ASM or an unmodeled runtime effect must invalidate the source proof. Machine rewrites still require their separate full-physical flag/decimal equivalence. Unknown public pointer values remain unknown under D clear. The span prototype declines 8-bit/16-bit wrapping footprints conservatively instead of truncating them or declaring their inputs invalid; exact modular split intervals could recover some future cases.

## Existing parameter-placement repair/frontier

The public-pointer fixture has a real exported pointer argument, forwards it to a private helper and dereferences it. A known literal pointer from main does **not** remove other valid native pointer arguments. Current R32 `.scalars` allocates the helper's two-byte pointer parameter, while this whole-image proof marks both that claim and the helper local unproved. The R32 integer/layout-observer guard is absent in this fixture and cannot establish disjointness.

A conservative placement classifier must propagate unknown exported/configured-ABI pointer origins through calls/returns and discover actual pointee observation. An unknown read/write/index footprint that can reach arbitrary memory pins all potentially affected local **and parameter** cells, globally if no narrower domain exists. Merely passing a pointer without observing its pointee is a separate case; recover it only through an exhaustive effect summary. Fixed literal targets require exact before/future-pool checks and the existing reservation contract. Neither a pointer's child type nor the absence of `@intFromPtr` is a no-alias proof. Do not mask native addresses that hit private cells.

Argument motion can have an independent suffix/effect proof preserving its actual copy-phase state. Placement changes persistent addresses and cannot inherit that shortcut. A future repair should share owner/type/storage facts while making the placement-domain exclusion explicit; do not accidentally claim an argument-motion proof covers whole-program allocation. No new classifier reason or production API is added by this prototype.

## Proposed production-facing proof API and next integration ownership

1. **Main/producer owner:** integrate the frozen original typed inventory only after approval, carrying the selected retained emission inventory. Deinitialize/discard full semantic-dry-emission facts when reduced emission is selected. Keep original pre-relocation source identities through optimizer/map validation; recompute canonical storage at the actual allocation phase. Default emission allocates no inventory. This is byte-neutral plumbing, not permission to allocate.
2. **Producer/access owner:** review the new separate field-view slice. Then add structured access facts at the actual source address/index/copy lowering: source owner + independent site identity, resolved whole-root/field path, exact byte width, index expression/scale, loop/capture identity and true generated-copy count/direction. Preserve code/statement/helper counters and instruction adjacency. Site provenance must be carried or revalidated through existing assembly optimizers; stale raw text offsets cannot authorize a post-optimizer access.
3. **Proof owner:** evolve the current pure input model into an owning Zig `LocalProofPlan` with owned finite `OriginSet` arrays and decisions referring to inventory root/source IDs. Borrow inventory/canonical views only for the call, never emitter/TypeCtx storage. Inputs include complete memory/control effects, actual program owner gates, observer/escape state, full before/candidate-pool domains and certificates. Decisions return all unresolved site IDs/reasons, not an unchecked Boolean allowlist. Unknown/out-of-object access pinning remains fail closed.
4. **Bound/effect owner:** close the nine source-bounded indexed accesses via actual lowering evidence, two switch ranges via guarded CFG evidence, and indirect spans through finite origin + index/field dataflow. Establish a simultaneous induction that source/compiled writes do not clobber captured ranges, pointer slots or immutable tables. Add the context-sensitive overlap-kill/reset counter trace; do not use byte/array types as unchecked bounds.
5. **Map/QA owners:** only after the above, add read-only classification/map replay. Keep locals/fields/return roots distinct; reject phantom/missing/stale IDs, widths, aliases and reasons. Re-audit current parameter claims under unknown public domains. Native tests retain all valid public inputs, word/page/zero-page wraps and side effects. Actual allocation/ClaimKind/lifecycle changes require a separate approved production increment and before/after measurements.

The strongest immediately reviewable production step is the retained owning inventory handoff, not a hidden-counter allocation shortcut. The strongest next private proof step is the bounded context-sensitive counter/access refinement on these actual field/source joins. No new local placement is authorized at this checkpoint.

## Evidence and limits

* `proof-tests.log`: **15 targeted pure/actual-source proof tests**, including canonical neighbor and full-word overlap, 8/16-bit wrap, exact copy count + alternate entry, unknown public roots, full-program integer observer, old/future literal overlap, finite call/return unions, unknown clobber invalidation, actual loop/table/guard joins, actual field offsets and the counter overlap frontier.
* `type-tests.log`: **139 green private owning-producer/dependency tests**, with added field-view ownership included in exhaustive allocation-failure coverage. This is the new copied producer; the original 139-test producer/API checkpoint remains frozen separately.
* `case-manifest.json`, `cases.log`: seven real CLI before/reporting identities and actual phase hashes; no target transformation or emulation rerun.
* `prototype-source.diff`, `proof.json`: exact private changes and hashes, including an assertion that the original frozen producer/proof files remain unchanged.

This is not a complete source interpreter, a production local classifier, a general runtime/ROM effect model, a compiler pass, or a performance win. Unmodeled controls/effects are conservative barriers. Current code/line/address identities must be refreshed against the eventual production pin before integration.
