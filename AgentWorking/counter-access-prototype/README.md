# Private counter-effect checkpoint

This is a read-only follow-on to the frozen `../alias-proof/` checkpoint. Neither the original typed producer nor that alias checkpoint changed. No production source, allocation policy, map schema, compiler option, PRG, or optimization result changes here.

## Actual result

On each of the three actual R32 core reports (default, scalars, scratch), the three previously unresolved counter-indexed source writes are conditionally contained in their complete owning root:

| Source site | Maximum index | Footprint at maximum |
| --- | ---: | --- |
| `applyMove.4.then.1` | 9 | moves byte at offset18 |
| `recordSnapshot.0` | 10 | x-history word at offsets38–39 |
| `recordSnapshot.1` | 10 | o-history word at offsets58–59 |

The last footprint overlaps `move_count` at58 and `turn` at59. The prototype **kills** the counter interval after that store. It does not assert an inductive `count<=10` invariant or infer the stored value. The branch-merged state remains unknown on return. Actual source ordering has no subsequent counter-indexed access before the next constructor assignment restores count0. Fixed field stores and pure reads in the remaining suffix do not restore the counter fact.

The exact producer root width is **64 bytes**. Earlier informal notes saying65 should not be used; all numerical certificates use the actual64-byte typed extent. Index10 exceeds the declared 10-element history array but stays inside its owning64-byte aggregate; this certificate proves root containment, not element-level language bounds or game-rule validity.

There are9 constructor resets and189 **abstract transfer evaluations** of these three accesses per policy. These are analyzer traversal counts, including both conditional arms; they are not measured runtime accesses. The pass conservatively explores both outcomes of every condition. It uses no board/game-rule, outcome-enum, assertion-result, or native input assumptions.

The earlier70 conditional source containment records plus these3 now cover all73 enumerated source access records. This remains a conditional source-footprint result: **0 local and0 parameter placements are newly authorized**.

## Algorithm and private API

`Trace(case_directory, program=None).run(entry='main')` returns an owned Python report and ordered effect records. The input directory supplies the frozen actual retained AST, typed whole roots and field views, canonical storage bindings, finite source pointer origins, source bounds, and the discovered counter/frontier description. All symbol/type names are read from those inputs; no function/type spelling selects or admits a candidate.

The prototype currently handles one discovered tracked counter root per run. The root's actual field width defines unsigned arithmetic. Source pointer parameters of that structure must have exactly the tracked finite owned root; external/unknown or multiple mutable roots decline rather than being conflated. Whole-program layout observers and unknown foreign/control effects are barriers.

1. Validate each recognized constructor actually returns the matching structure with literal0 in the counter field on every explicit return, with a final unconditional return.
2. Build a reverse call closure from direct counter assignments and source stores whose actual root/span can touch the counter. Read-only callees do not change the interval.
3. Traverse the real entry body in order, passing the incoming interval through each call. Merge both conditional results; unknown dominates. Counter additions that may unsigned-wrap widen to unknown.
4. At a counter-indexed store, recompute the full-width byte span from the actual field alias offset, current interval, and actual element width. Require containment in the whole owning root. A span touching the counter kills the interval immediately.
5. Only the validated constructor assignment resets a killed state. Any later counter-indexed access with unknown state fails closed. Unbounded loops, recursive effect calls, unsupported statements, missing origin records, and effectful early returns decline. Calls in assignment operands that could change the counter require real evaluation-order metadata and decline here.

The source records and typed facts must correspond to the same retained program. The optional AST argument exists for negative tests, not as an accepted independently compiled provenance path. The public/native unknown-domain control is rejected before a source trace; a known call from main cannot narrow the public ABI.

## Tests and evidence

Run from the repository root:

```
python3 -B build/local-facts-agent/counter-refinement/effect_trace.py
python3 -B build/local-facts-agent/counter-refinement/test_effect_trace.py
```

`tests.log` contains11 passing test groups. The three actual policy reports are positive. Adversarial AST/control tests cover an extra effectful call after the terminal kill but before reset, another indexed store in the same callee after kill, nonzero constructors, unknown/native origins, recursive calls, unbounded loops, unsupported statements, unsigned wrap, and a fixed alias overlapping the counter. They check actual rejection reasons, rather than merely absence of a success marker. These synthetic negatives are analyzer tests; no claim is made that they were rebuilt as source PRGs.

`proof.json` binds every consumed actual case JSON, the frozen checkpoint hashes, the exact R32 compiler, and this refinement's code/results/logs. Actual CLI assembly/PRG identity is inherited from the frozen cases; this analysis writes no assembly and does not require another emulator run. `gap-delta.json` supplies the63-row conditional source-gap update without authorizing relocation.

## Actionable integration order

1. Integrate the separately frozen owning typed-root inventory and retained emission handoff after parent review. Do not mix this refinement or field-layout prototype into that small producer patch.
2. Emit separate typed access/effect certificates at actual lowering: source metadata ID, root/origin identity, field offset, access width, actual index arithmetic width, copy direction/count, and expression evaluation order. Preserve independent source/helper labels. Whole-root field views are not independent scalar candidates.
3. Verify certificates against final canonical pre-relocation storage and survive optimizer changes through stable instruction/access provenance or conservatively recognize the exact lowered groups. Source paths here are prototype keys, not a production identity format.
4. Establish complete pointer/capture/readonly-table clobber induction and switch-table bounds. A store capable of modifying a pointer/index/table must kill the corresponding source certificate, just as history overlap kills this counter interval. Existing25 allocated parameter cells are subject to the same whole-image proof; their current placements are not axioms.
5. Only after those checks can a per-cell decision combine whole-image source spans with actual canonical direct references, before/future admitted-pool disjointness, unique ownership, policy reserves, and lifecycle behavior. Unknown public/native roots must pin affected candidates globally where no finite disjoint footprint can be proved.

The existing documented D-clear source ABI supports ordinary arithmetic/indexing bounds if retained code/callees preserve it; it does not restrict public pointer values. Machine rewrite equivalence remains a separate physical CPU-state proof. No new ABI or runtime mask is proposed.
