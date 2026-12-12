# Scalar call-argument copies: proofs and next refinements

2026-11-10. Main's active R22 implementation is the independent
`call_argument_rewrite.zig` machine/storage proof. The pure
`call_argument_plan.zig` module described below is **future planning support**,
covered by unit tests but not used for production lowering or measured wins.
No new language syntax, compiler flag, exported ABI or argument evaluation order
is proposed. Preserve all ordinary argument count/type/cast diagnostics.

## Actual opportunity

`emitCall` evaluates scalar arguments left-to-right into
`zeropage_call_arg_{base+index}`, then copies every temporary into the callee's
static parameters and calls it. In hot `hasPotentialWin` → `blocksLine`, argument
zero reads a board cell through a pointer; argument one reads the caller's
ordinary scalar `mark`. It is useful to store that already evaluated first byte
directly into `blocksLine_cell` before reading the disjoint mark, avoiding its
extra temporary store/load. This is not a literal-only optimization.

The first expression can contain calls, writes or full-width volatile reads:
finish it exactly once, then perform the early store. Only LATER argument effects
can observe or clobber that earlier destination. Never reorder the expressions
or reread an operand. Later pointer reads/writes, unknown calls and unclassified
memory effects require fallback unless their complete effects are proved.

## First safe production strategy

Main emits typed call/argument/store/copy markers with separate call IDs, then
runs the actual proof after all source functions/frames exist and before runtime
helpers, old cleanup and final zero-page placement. Exact machine chunks and real
canonical storage resolve are stronger than guessing from names or incomplete
pre-emission addresses. Only independent typed scalar target parameters qualify;
aggregate copies are excluded because their expressions can execute in the later
copy phase. Keep stack/module/export/placement/opaque/recursive boundaries.

For a nonfinal argument, redirect its exact STA/STX temporary stores to its
parameter cell and remove the corresponding later copy only when the entire
suffix cannot read or write either the early destination OR the removed staging
temporary, except for the exact copy being removed. Unknown, numeric, indirect,
indexed, branch and call effects decline the current machine proof. Both target
and temporary ranges, every suffix access and aliases must be resolved against
actual storage, with all parameter/temporary ranges pairwise disjoint. Markers
alone are not proof if a prior pass changed an instruction shape. Nested marker
IDs need stack-aware parsing or conservative rejection, never index-only matching.

The final argument remains staged. Its unchanged final copy establishes exactly
the previous A/NZ; earlier copy chunks never write X/Y/C/V/I/D/SP. This preserves
pre-JSR CPU state as well as the final parameter values. Leave existing temporary
index/depth reservation unchanged initially; dead temporary storage pruning is a
separate opportunity. Source statement/helper label counters remain stable.

An optional stronger mode can direct the last argument too, then reload the last
callee byte (word high byte) after the remaining copies. That restores old A/NZ,
but the new read MUST be proven visible RAM. Ordinary storage_model RAM includes
RAM-under-ROM and does not alone prove caller visibility. Exclude banked/fixed
placements and require conservative visible bounds below $A000 or $C000-$CFFF,
or explicit owned page-zero claims after allocation. Do not turn a RAM-under-ROM
store into a ROM read. The initial stage-last mode needs no extra target read.

## Pure future planner API

The new isolated module exports:

```text
Cell { identity, offset, size, owned_scalar, readable_ram, writable_ram }
Binding { owner, name, cell }
Effects { reads, writes, unknown_read, unknown_write, calls,
          has_opaque_assembly, source_only, owned }
Options { mode=stage_last, boundary=unproven, all_scalar_parameters=false,
          staging_temporaries_disjoint=false, staging_temporaries=[], require_ram=true }
schedule(allocator, parameters: []Cell, effects: []Effects, options) !Plan
Plan { arguments, direct_count, reload, boundary, requires_ram_check,
       requires_lowering_check }
expressionEffects(allocator, program, caller, expression, bindings) !Effects
typedBoundary(program, caller, callee, parameter_decisions,
              caller_acyclic) Boundary
```

`Plan.deinit` frees its argument decisions. Collected Effects own their arrays
and `deinit` frees them; explicitly supplied borrowed effect arrays remain borrowed.
Cells/identities borrow verified source/model storage names. `identity` denotes a
canonical source-object/alias group, not an arbitrary generated label. Equal
identity ranges must be checked for byte overlap, including word high-byte aliases;
different identities are disjoint only under explicit owned-object proofs.

All safety defaults decline optimization. `require_ram=false` returns a symbolic
candidate marked `requires_ram_check`; it is NOT permission to rewrite code until
actual late physical/visibility/nonalias checks pass. `stage_last` guarantees the
last argument stays staged; `direct_with_reload` returns the exact final byte
offset to reload, but is future support, not current production behavior.

Actual canonical staging cells are supplied as well as destinations. All
parameter/staging intervals are checked pairwise; the captured temporary must
be large enough and ordinary readable/writable RAM. Suffix accesses are tested
against BOTH the early destination and the removed temporary capture. A later
read of the removed capture would otherwise observe stale data, even if disjoint
from the destination. Separate regression cases cover that trap and temp aliases.

The explicit exhaustive Expr switch models pure scalar operators/casts and unions
of if/switch branches, using bindings supplied by the ordinary resolver. Simple
static caller bindings are known reads. Arithmetic may use compiler-private
helpers without introducing source memory effects, provided their scratch is
independently disjoint. Unclassified blocks, addresses, indexed/indirect/volatile
accesses and external/runtime operations stay unknown. No source operand or
volatile access is evaluated by this analysis. Source summaries are explicitly
`source_only`; a plan using them carries `requires_lowering_check=true`. Actual
lowered helper/scratch and removed-temporary effects must still be verified
before any rewrite. Source-level purity alone is not a substitute for the
production machine proof. A later pointer/volatile access
therefore stages preceding arguments; a first one can still feed an early store.

`typedBoundary` reuses actual `zero_page_scalars.classifyParameters` evidence.
Missing definitions are never treated as a clean owner guard: that would bypass
source address-escape checks. Actual parameter facts must have correct typed
width, sole zero definition, owner and alias/escape properties. Modules, software
stack, exports, explicit ABI roots, placements, unknown calls, opaque observers
and recursive SCCs retain the old path. Caller acyclicity is an explicit proof
because exported main can have no parameter decisions from which to derive it.
Do not infer it merely from a target being a private leaf.

## Nested calls and private temporaries

Known source read/write sets alone are insufficient for a later call: a nested
nonleaf callee may stage ITS arguments through global `zeropage_call_arg_*` cells
compiled at its own depth, potentially clobbering the outer call's staged values.
The pure planner currently rejects any later `calls` effect even with otherwise
precise source cells. Future known-call refinement needs actual compiler-temporary
clobber summaries and a separate source-correctness proof, not just a no-alias ABI.
The first call still completes before its own early store and is safe when all
suffix effects are independent. Preserve source-side mutations that change a
later argument's value; the later argument must observe the new value.

Opaque asm can observe argument temporaries or incoming flags/registers, so its
reachable boundary must stay conservative. Per-argument asm effects also decline
planning. A new function-pointer/dynamic-call feature must explicitly update the
call/effect proof rather than inheriting an optimistic default.

## Verification

Nine substantive pure tests cover arbitrary first pointer/call effects and later
mark, overlapping byte/word aliases, later calls/unknown effects, final word-high
reload and visibility, all-scalar and staging-disjoint defaults, subset sequencing,
real parsed volatile word/nested-call effects, typed boundary/escape/SCC evidence,
and allocation failure at every effect/plan allocation. A final private coherent source
copy ran **112 tests**, including the new nine, the two new parser OOM tests,
and imported support tests.
Main's backend test block now imports the pure module for ongoing coverage; this
does not mean its AST plan is active in production. Main owns production native,
full-corpus, label/ABI, timing and unfavorable-row reports. No new performance
percentage is claimed from the planning module.

Source-level/native proof should cover byte/word/enum/bool/pointer args, all word
values at representative combinations, source effects changing a later arg,
lastarg width/widening, nested call temp clobbers, recursion/SCC fallback, aliases
to current/callee slots, volatile two-byte read width and CIA read count, canonical
source objects after ZP promotion, complete A/X/Y/P/SP and protected memory.
Separate ambient-decimal frame-relocation artifacts from instruction equivalence,
as in the stride proof. Do not hide initialization/normal-return cleanup costs.

## Scoped parser OOM ownership cleanup

R22 failure injection exposed a pre-existing parseProgram ownership leak when
function parsing succeeded but appending it failed. The same local ownership
pattern affected newly parsed constant/type/module payloads and statement append.
These handoffs now free the newly parsed object if append fails. Successful
ArrayList-to-owned-slice conversions are held explicitly while later conversions
can fail, avoiding stranded payloads after a list has been emptied.

Two narrow parser allocation-failure tests pass: the exact reported leaf/main-call
source, and mixed enum/struct/string/array/function programs in both main and
prefixed import contexts. **82 standalone parser-related tests pass.** No grammar,
normal AST content or codegen behavior changed. This is a scoped tested ownership
fix, not a claim that every parser/lowering OOM path has been audited.

Evidence: `build/call-argument-agent/unit-final.log` (private coherent source copy) and
`build/zero-page-parser-agent/round22-parser-unit-final.log`. Compiler/corpus
installation and accepted optimization reports remain main-thread owned.
