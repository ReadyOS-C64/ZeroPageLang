# Optimizer architecture study and R275 working refactor

Repository reconciliation is complete: canonical `ZeroPageLang`, clean pushed
checkpoint `d14d1d0`, one real checkout. See
[the reconciliation record](RECONCILIATION_2026-12-11.md).

## Reproducible references

Full reference checkouts are under ignored `build/optimization-research/`.
Exact pins and the reconciled compiler fingerprint are recorded in
`optimization/round275-reference-pins.json`.

- [Oscar64](https://github.com/drmortalwombat/oscar64/tree/1a4bd50982a344c7726cd77745258796c3dd5cbb):
  December 8 source, newer than both the earlier extracted-source reference
  (`443e323...`) and installed benchmark compiler source (`c7b8357...`).
- [Prog8](https://github.com/irmen/prog8/tree/e3e7ab57a03561d92c0123267afaf3eb4fe2b941):
  current source includes its simplified-AST optimizer and CPU6502 backend.
- [LLVM-MOS](https://github.com/llvm-mos/llvm-mos/tree/0152fc1a84cba2d4abd862b5a373f4ce252d23d6):
  sparse checkout includes the complete MOS backend and its codegen tests.

Installed competitor binaries and saved comparisons remain pinned separately.
These research revisions do not replace historical measurement artifacts.
Implement the techniques independently in ZeroPage; reference source remains
under its own license in the ignored research checkouts.

## What the implementation teaches

Oscar64 has several cooperating optimization levels. `GlobalOptimizer.cpp`
handles source-level folding and loop transformations. `GlobalAnalyzer.cpp`
collects calls, recursion, use counts, inlining decisions and zero-page placement.
`InterCode.cpp` retains typed intermediate operations and explicit alias/range
information. `NativeCodeGenerator.cpp` supplies another substantial layer of
6502-specific analysis and rewriting. `Linker.cpp` marks referenced objects and
follows object references when deciding relevance.

The important pattern in `InterCodeProcedure::Close` (line 31903 at this pin) is
rebuilding and reusing analyses as transformations expose opportunities. It
constructs dominators/loop prefixes, forwards values and stores, promotes
unaliased locals, rebuilds integer ranges, splits/reduces pointer induction,
hoists/sinks loop work, reduces temporary lifetimes, maps variables and caller
saved temporaries, and promotes suitable static-stack parameters. Loop bounds
come from actual control and value flow, alongside alias information.

`NativeCodeProcedure::Optimize` (line 74973) repeatedly combines native live
sets with value/bit-field forwarding and cleanup. Later steps address index
forwarding, pointer addressing, loop structure, common code, branch placement
and temporary/register mapping. Native register facts include bounds and mask
information. This supports a joint value domain rather than treating interval,
constant and bit facts as unrelated special cases.

`GlobalAnalyzer::AutoZeroPage` ranks eligible globals by use count scaled by
type and size, giving pointers a higher weighting, then places fitting objects
within the available budget. Global placement is only one layer: temporary,
parameter and native register use also matter. ZeroPage already has application
memory artifacts and BASIC/KERNAL ownership policy; keep those interfaces while
improving the allocation/lifetime analysis behind them.

Prog8's simplified-AST optimizer explicitly groups transformations that expose
one another into a bounded fixed-point loop. It retains cast/pointer structure
until dependent patterns have been optimized. Its separate expression,
comparison, boolean, memory, variable and control optimizers are useful
references for broad coverage and pass ordering. Its current backend/test
changes should be read as source design evidence rather than substituted into
saved stable-compiler comparisons.

LLVM-MOS reuses LLVM's value and register infrastructure through its target
model. Its static-stack allocator analyzes call-graph components and recognizes
which frames can use static storage; recursion and unknown calls constrain
that decision. For ZeroPage, public DLL/module entry points, recursion,
interrupts, explicit physical observers and BASIC/KERNAL use remain part of the
contract when applying similar allocation ideas.

## ZeroPage opportunities and implementation order

ZeroPage already has many useful analyses, original typed source inventories,
machine effects, native CFGs, source/physical observer checks and independent
execution proofs. The problem is partly that their consumers and scope are
fragmented. For example, native `byte_ranges` currently feeds one production
family (`literal_formal_values`), while flag facts first feed a certified
recurrence consumer. Build on those analyses instead of adding another copy of
the same source and machine reasoning for each shape.

1. **Shared native value facts.** Combine interval and known-bit information in
   a compact byte domain, then use it in the existing forward solver. Preserve
   real branch edges, all incoming paths, actual call clobbers and unknown
   entries. Derive bounds from executed native operations. Keep source/type,
   alias, IRQ, image and rewrite admission certificates separate.
2. **Call-context and effect summaries.** Share actual source/native call
   structure, expose public roots, and propagate complete incoming formal-value
   enclosures. Unknown/external/recursive contexts require conservative joins.
   Resolve owned static and selected software-frame bytes consistently with
   their physical layouts. Do not infer a native bound from an array length.
3. **Broader loop and recurrence transformations.** Use shared dominator,
   induction, invariant and access facts to support loops beyond a particular
   spelling. Prioritize repeated address/word computations and safely moving
   reservations/publications out of loops. Preserve complete argument types,
   source effects, ordinary/volatile access order and all original domains.
4. **Allocation and calling costs.** Reuse call/effect/lifetime information for
   register/ZP placement, private frame sharing and pending values. Preserve
   explicit static/stack declarations and public ABI roots. Diagnose target RAM,
   software/hardware high water, ZP claims and traffic independently.
5. **Iterative cleanup and reachability.** Revisit cheap value/dead-code cleanup
   after structural changes using invalidated/rebuilt facts. Library/DLL export
   sets remain explicit roots; function parameters and layouts exposed through
   those interfaces are not private dead storage.

The blocked R265 application compaction is still useful evidence: 201 bytes per
game were a prototype, not accepted savings, because unchecked record reads can
observe changed code operands. It needs correlated caller/record/board access
proof. R273's remaining decimal-guard and jump budgets are gross opportunities,
not measured gains. Better shared facts should address these proof limits,
rather than weakening observers or assuming narrower inputs.

## R275 current increment and verification

`byte_values.zig` introduces a four-byte joint interval/known-bit domain.
`byte_ranges.zig` now uses it for actual logical immediates, shifts and modular
counter updates, including comparison refinement and retained memory facts
across proved disjoint call effects. Public range-query output remains the
existing interval interface. Actual instructions still determine flag effects;
source/memory/observer admission rules are retained.

New cases test mask/branch composition, impossible edges, stale flags, detached
source origins, wrapping memory counters and exact/disjoint/unknown call
clobbers. The related 802-test compilation passes, including the complete-game
native table-domain checks. The standalone domain's four tests pass too.

Peddle verifies 207,308,800 cases / 291,981,312 actual native instructions
across all 256 CPU status states per input. Logical immediates, shifts,
register/memory counter variants and actual CMP/branch edges are covered.
Three deliberately false value/edge certificates are rejected by actual CPU
execution. The original native run took 4.8 seconds; the reusable
`zig build native-values-test` step passes the same record grid. These are
analysis-proof measurements, not target-program performance improvements.

All 41 original benchmark/application images freshly match the reconciled
baseline, including exact ASM, labels and normalized maps. The full 1,726 root
tests pass. Fresh isolated host runs pass all 246 language / 571 compile-fail / 9 runtime-fail
/ 109 smoke cases. All 361 corpus images and 355 timings remain exact, as do
853 retained sidecars, 96 small-demo builds, 74 section checks and all six fresh
spreadsheet component PRGs. The 552 saved production PRG paths remain exact.
The prior settled 100-plan VICE qualification transfers by program-image
identity. No target size, speed or memory saving is claimed for this increment. R273 remains accepted; R274's
preserved scratch-allocation work remains provisional. Freeze and compare the
reconciled development baseline as well as the accepted/prior baselines; keep
all original static/stack cases and additive tiers separate. Use Peddle for
quick targeted work and VICE for settled batches.
