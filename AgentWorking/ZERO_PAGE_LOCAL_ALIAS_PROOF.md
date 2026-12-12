# ZeroPage scalar relocation: alias proof and immediate safety guard

The read-only audit led to the bounded R32 shared-classifier safety repair
described below. Broad local allocation remains disabled. The 38 private
core cells / 53 bytes / 41,427 executed accesses in
[the locals strategy](ZERO_PAGE_LOCALS_STRATEGY.md) are a candidate ceiling.
They are not an implemented whole-image alias proof.

The immediate repair is a retained-program layout-observer guard
in the **shared parameter eligibility decision**, followed by a complete
canonical/pointer-domain proof before enabling broad locals. Do not limit the
repair to `.scalars`: the same decision also authorizes R22/R25 argument rewrites
under default/off/scratch policies.

## Existing concrete hole

`zero_page_allocation.candidateUses` scans references whose operand names the
candidate. `collectParameters` adds same-definition alias facts, while
`zero_page_scalars.Graph` records source `&parameter` by binding name. Neither
proves that another base, integer-derived pointer or unknown indexed/indirect
access cannot reach the cell.

This supported source compiles with immutable R30 CLI `209eb888...`:

```zig
fn alias(value: u8) u8 {
    var next: u8 = 0;
    const p: *u8 = @ptrFromInt(@intFromPtr(&next) - 1);
    return p.*;
}
export fn main() void { _ = alias(5); }
```

With a KERNAL `.scratch` policy, `alias_value` is $083B and `alias_next` $083C;
an independent native call with value 5 returns 5. With `.scalars`, the existing
classifier considers the parameter eligible, moves it to $02, and leaves
`alias_next` at $0843. The pointer now reads the preceding resident RTS byte and
returns 96. No source `&value` or emitted `alias_value` address reference exists.

This is explicitly layout-sensitive code; private frame adjacency is not a
stable public ABI. Nevertheless, it is an explicit supported cross-base address
derivation and demonstrates why a same-label scan cannot certify absence of
aliases. Do not dismiss it through an undocumented undefined-behavior or native
input exclusion. A conservative optimizer must pin/decline the observation
until it has a real provenance proof. Private source, assembly, maps, commands
and Peddle results are in `build/zp-local-alias-agent/`.

## R32 shared guard: exact insertion and reason semantics

A source-level `layout_observer` reason and per-node observation bit now live in
`zero_page_scalars.Graph`. The existing exhaustive `Graph.expression` separates
`.ptr_from_int` and `.int_from_ptr` from ordinary unary recursion:

- Any retained `.int_from_ptr` sets the observation bit, then still visits its
  child so ordinary address/call facts are not lost.
- A retained `.ptr_from_int` whose child is not exactly `.value.int` also sets
  the bit. Initially do not invent constant/provenance proofs for arithmetic,
  casts, identifiers, returned pointer integers or table-derived addresses.
  The literal-only exception is the existing fixed-C64-address path; it is not
  a new proof of arbitrary dereference disjointness.
- Reduce these bits across **all retained functions**, using the existing
  `reachability.collectProgram` result. An observer in another owner can reach
  the candidate frame, so limiting the guard to its callees is insufficient.
  An unreachable observer must not poison an otherwise eligible program.
- All AST expression contexts must participate: declaration initializers,
  assignments/compound assignments, dereference targets and values, index
  expressions, conditions, loops, calls and their arguments, returns/discards,
  if/switch/block expressions, aggregate initializers, builtins/test calls,
  heap/REU ranges. Continue exhaustive switches so new tags require a decision.

In `classifyParameters`, compute the complete old owner/type/storage decision
first, then replace **only** `.eligible` with `.layout_observer` when the retained
program bit is set. All previous exclusions retain their exact precedence,
including aliased/indexed cells and direct source address escapes. This is a
retained-program source restriction, not a storage-only reason.
`zero_page_parameter_map`'s clean-fact replay calls the same classifier. A replay
classification of `layout_observer` can coexist with a producer's earlier
storage exclusion, because synthetic clean facts cannot reproduce the original
missing/duplicate/owner/layout/alias/index/escape/assembly-sensitive fact. The
map must accept those valid earlier exclusions, require excluded/no claim in
every such case, and never accept an allocated parameter under the barrier.
The main agent owns that integration and its tests.

The public `classifyParameters` / `parameterDecisions` signatures need not
change. Existing allocation, parameter maps, R22 early-argument selection and
R25 final-word selection all consume the corrected shared decisions. An
allocation-only switch would leave divergent proofs and should not be presented
as a complete repair. Default/off/scratch PRGs can change because those call
rewrites will now retain their old staging path.

This guard is deliberately conservative and temporary. It closes the reproduced
integer/layout-observer class; it does **not** prove every indexed/indirect/native
alias disjoint. In particular, direct literal pointers need their existing pool
reservation contract, and unknown pointer entry domains still need the proof
below. No claim of complete local eligibility follows from absence of casts.

### Global initializer boundary

The current Program has types, string constants and array constants, but no
runtime global initializer statements. `parseTopLevelConst` lowers the supported
metadata/import/type/string/array forms; unmatched scalar const declarations
are currently skipped rather than emitted as runtime code. This repair does
not broaden that grammar or claim that an ignored declaration executes.

Array payloads do retain Expr values, so their boundary is tested explicitly.
`@intFromPtr(@ptrFromInt(0xc100))` in a global u16 array fails emitter type
validation with `UnsupportedPointerCast`; `@intFromPtr(&base)` for a global
array base fails `UnknownVariable`. Independently, the final scalar data writer
accepts only literal value tags and rejects other expression tags. Struct-array
data recursively reaches that same literal-only writer. No such expression can
execute silently before the retained-function traversal. Literal global arrays
and string constants are positive controls. If runtime global initializers are
introduced, they must explicitly enter the retained observer traversal before
these exclusions can be considered sufficient.

### R32 local verification

The first test-only classifier run compiles against the old enum and compares
reason tag strings. Four groups fail with actual `eligible` versus expected
`layout_observer`; existing storage/public precedence controls pass. Evidence:
`build/zp-local-alias-agent/guard-before.log`. The bounded implementation adds
no syntax, allocator policy mode, module interface or local claims.

Tests exercise neighbor-base subtraction, unrelated parameterless observers,
dynamic/cast/arithmetic pointer reconstruction, literal and unreachable
controls, nested block/if/switch/array/while contexts, every previous exclusion
class, global data rejection and exhaustive allocation-failure cleanup. The
existing parameter classifier tests remain in the same run. Logs are
`guard-after.log` (focused) and `guard-all.log` (coherent dependency run).
These are classifier tests, not an after-compiler speed or binary-size result.

## Actual shared-consumer impact

A private probe uses the real CLI import loader, actual retained AST and saved
R30 maps for all 288 programs. It recursively visits pointer children as well
as expression slices; source-text searches are not the measurement.

| Proposed retained-program guard | Programs flagged | Existing allocated parameters that would spill |
| --- | ---: | ---: |
| Any `int_from_ptr` | 25 | 12 cells / 22 bytes |
| Above plus nonliteral `ptr_from_int` | 30 | Same 12 cells / 22 bytes |

The twelve claims are in three scalar variants: active-index-chain 4/6 bytes,
page-cross-copy 3/6 bytes and wide-index-rebase 5/10 bytes. All core policies have
zero pointer/integer conversions. The scalar core's current 25 parameters / 38
bytes therefore remain unaffected by this guard.

Nineteen flagged images currently carry R22/R25 selection markers totaling 104
selected argument rewrites, of which 33 are final-word selections. Those may
fall back too, including default and scratch variants. These are static selected
arguments, not byte/cycle deltas. Recompile and measure the full same-source
corpus against the frozen pre-repair pin; do not promise unaffected policy
binaries or hide the repair's size/performance cost. No pointer-typed native ABI
root parameter appears in this 288-source census; dedicated negatives remain
mandatory and are not proved by this absence.

## Whole-image evidence that the broader local pass still needs

Independent read-only enumeration of the default core's actual pre-ZP assembly
and accepted R30 addresses finds:

- 38 candidate cells, with zero direct cross-base hits in this particular image.
- 33 indexed memory instructions. Treating the index conservatively as any
  byte, `newGame_return,x` / `newGame_return_board,x` can touch three `maskFor`
  cells, and Trial indexed stores can touch seven later local/capture/counter
  cells. Source/generated loop bounds can prove the actual accesses narrower;
  same-name-only scanning cannot.
- 34 indirect memory instructions. Their scratch pointer operand does not name
  the final pointee. A different base name is no disjointness proof.

The core source has no raw pointer/integer conversions and no public pointer
inputs. Its actual source pointer origins appear to be the two excluded
aggregates `main.game` and `findWinningMove.trial`, propagated through pointer
parameters and `&game.board`. This origin closure and index bounds have **not**
been certified by the current compiler. The earlier census author confirms the
same boundary: only ordinary complete source entry was profiled, not arbitrary
private native pointer inputs.

Source Board accesses use bounded for ranges or immutable `win_a/win_b/win_c/
ai_order` values. The initial table indices are bounded by their `ForStmt`
source, and the literal payloads are all in 0..8. Generated aggregate clear/copy
loops have exact object byte counts. These provide practical generic proofs for
the indexed cases without hard-coded function names.

`game.move_count` needs a separate bound. It is u8 and runtime indexing is
unchecked; the field type alone cannot justify a 0..9 assumption. A conservative
whole-root Game bound can be obtained through a generic pointer-field effect
summary: constructor assignments reset its field to zero, `applyMove` can add at
most one and `applyHumanAiMove` at most two; the main call sequences between
resets bound it by ten. The history accesses at that bound still lie inside the
complete Game aggregate. This does not assume a hidden game-rule invariant or
that every native Game has a valid count. The summary must be actually computed
and fail closed for unknown writes, unbounded loops, overflow and unknown calls.

Actual physical-address envelopes can help diagnose/prove particular disjoint
accesses, but `storage.Model`'s current lower bound is often the origin and its
upper bound is conservative. It does not supply exact per-label addresses or a
general out-of-object-layout equivalence theorem. Do not replace source pointer
provenance with final-map guesses, nor assume shrinking frames cannot create a
new physical alias. If using interval layout proof, extend/share the real model
with conservative before/projected-after bounds and explicit 16-bit wrapping;
unknown directives/remaps must fail closed.

## Generic implementable proof algorithm

1. **Inventory and owners.** Reuse retained Graph/root/static/SCC/ASM/module/
   placement checks and the real emitter's `localDeclType` / `forItemType`.
   Key declarations and captures by owner plus declaration/ForStmt identity,
   not a label regex. Keep source fields/aggregates/returns/pointer locals and
   configured native-entry locals excluded initially.
2. **Source object identities.** Build roots for locals, parameters, arrays,
   aggregates, return slots and known external regions. Preserve root identity,
   field offset and extent. A scalar child of an escaped aggregate is not an
   independent candidate. Record `&` by real declaration identity, including
   field/index address forms and capture bindings.
3. **Pointer origin closure.** Propagate object+offset sets through address-of,
   pointer copies, calls/returns and pointer parameter slots over the retained
   nonrecursive graph. Known source entry has no external pointer values.
   Literal fixed C64 pointers can be finite absolute ranges when width/index
   effects are bounded; dynamic integer reconstruction is unknown under the
   immediate guard. Unknown heap/module/foreign/ABI inputs remain unknown.
4. **Access spans.** Attach true read/write byte width and mode to each source
   and remaining machine access. Use exact generated-copy counts, fixed for
   source bounds, checked/dominated interval facts and constant table payload
   ranges. Merge every origin at CFG joins; unproved loop/call effects widen to
   unknown. Preserve unchecked accesses rather than inserting checks or silently
   declaring their inputs illegal.
5. **Canonical whole-image scan.** Fold symbol identity as 64tass does. Resolve
   every base and offset, including aliases in other frames, and test the entire
   access span against every candidate. In-cell direct references remain legal;
   another base reaching the cell pins it. A copied base's address, indexed/
   indirect mode or unknown expression can reach neighbors. Reject zero-page
   indexed wrap, 16-bit effective-address wrap, operand overflow and unknown
   layout/remaps instead of narrowing them to a guessed byte.
6. **Unknown domains.** An unknown pointer that may read/write arbitrary memory
   cannot be declared disjoint from private source objects. Pin all potentially
   affected candidates, conservatively the whole program when the target set
   cannot be bounded. Merely passing/returning a pointer value without a pointee
   access is different, but recovering it needs an actual exhaustive effect
   summary. Do not filter native test inputs to make the proof pass.
7. **Before/after ownership.** Prove both no lost original alias and no newly
   created alias in the selected ZP pool. Fixed source addresses and external
   handlers must reserve their admitted-pool ranges; literal addresses do not
   follow aliases. Claims remain unique whole one/two-byte cells, with unchanged
   zero-before-first-use initialization, program lifetime and normal-return
   lifecycle masks. Spill when proof/capacity fails.

This is generic enough to recover the full private core opportunity when the
stated source-origin, generated-copy and index proofs are implemented. Hidden
counter-only support may be a testable milestone, but hidden status is not a
license to ignore an unknown indexed/indirect overwrite. It must not become a
permanent substitute for ordinary source-local proof.

## Per-cell initial proof obligations

All rows already pass the narrow typed/owner/definition census and have no
observed direct address escape. **None is unconditionally approved for
production by that fact alone.** Every row additionally needs the whole-image
pointer-origin/access-span proof above. `A` marks the three cells reached by
unbounded generated-copy indexing; `B` marks the seven reached by unbounded
Trial indexing. Those need explicit generated/bounded-loop evidence. `P` rows
still need the indirect-origin proof; the marker does not mean “no alias.”

| Candidate | Bytes | Origin | Extra indexed obligation |
| --- | ---: | --- | --- |
| maskFor_bits | 2 | local u16 | A |
| maskFor_for_0_index | 2 | hidden counter | A |
| maskFor_i | 2 | item capture | A |
| winner_for_1_index | 2 | hidden counter | P |
| winner_i | 2 | item capture | P |
| winner_a | 1 | local u8 | P |
| winner_b | 1 | local u8 | P |
| winner_c | 1 | local u8 | P |
| winner_a_cell | 1 | local Cell enum | P |
| winner_b_cell | 1 | local Cell enum | P |
| winner_c_cell | 1 | local Cell enum | P |
| hasPotentialWin_for_2_index | 2 | hidden counter | P |
| hasPotentialWin_i | 2 | item capture | P |
| hasPotentialWin_a_clear | 1 | local bool | P |
| hasPotentialWin_b_clear | 1 | local bool | P |
| hasPotentialWin_c_clear | 1 | local bool | P |
| boardFull_for_3_index | 2 | hidden counter | P |
| boardFull_i | 2 | item capture | P |
| deadBoard_x_possible | 1 | local bool | P |
| deadBoard_o_possible | 1 | local bool | P |
| classifyOutcome_won | 1 | local Outcome enum | P |
| classifyOutcome_full | 1 | local bool | P |
| classifyOutcome_dead | 1 | local bool | P |
| applyMove_valid | 1 | local bool | P |
| findWinningMove_for_4_index | 2 | hidden counter | P |
| findWinningMove_i | 2 | item capture | P |
| findWinningMove_for_5_index | 2 | hidden counter | B |
| findWinningMove_j | 2 | item capture | B |
| findWinningMove_won | 1 | local Cell enum | B |
| firstPreferredEmpty_for_6_index | 2 | hidden counter | B |
| firstPreferredEmpty_i | 2 | item capture | B |
| firstPreferredEmpty_index | 1 | local u8 | B |
| chooseAiMove_move | 1 | local u8 | B |
| applyAiIfNeeded_mode_ok | 1 | local bool | P |
| applyAiIfNeeded_outcome_ok | 1 | local bool | P |
| applyAiIfNeeded_turn_ok | 1 | local bool | P |
| applyAiIfNeeded_should_move | 1 | local bool | P |
| applyAiIfNeeded_move | 1 | local u8 | P |

`main.game` and `findWinningMove.trial` themselves remain excluded aggregates.
Main locals are a separate entry-lifecycle tier. Compiler-hidden counters have no
stable source address ABI; ordinary named locals/captures retain source object
semantics and taking their address must be respected. Neither distinction proves
unknown pointers disjoint by itself.

## Native/source entry domain and mandatory negatives

An exported/configured native entry with pointer input supplies an unknown
target domain unless an actual supported domain contract or interval proof
bounds it. Propagate that uncertainty to effects in private callees; when it can
target unrelated persistent frames, pin beyond the call closure as necessary.
Marking only the public owner's parameters ineligible does not make all private
callees safe. This is a residual requirement not solved by the immediate
integer-observer guard.

A private source helper in a closed main graph is analyzed using all its actual
source call origins. Independent native performance calls can test additional
known objects/alias cases, but cannot establish arbitrary native-entry safety.
If a function must support arbitrary native pointer arguments, declare/test it
as such an ABI root and retain every valid input, rather than masking addresses
which happen to alias a local. Source-level `&local` / field aliases and integer
derivations remain part of the ordinary program proof even for private owners.

Required tests: neighbor-minus-one and positive cross-frame offsets; address
derived in an unrelated retained owner; observer in nested if/switch/block/call
arguments; unreachable observer control; `&parameter` / `&local` / `&capture`;
canonical root/field and case-folded duplicate aliases; indexed other-base
access into the first/last byte of a candidate; word access crossing a cell;
zero-page/16-bit wrap and biased bases; unknown native pointer roots with a
private callee; disjoint known external-object controls; fixed pool overlap with
and without explicit reservations; unproved CFG/loop joins; copied aggregate
byte counts; zero initialization, normal-return restoration and capacity spills.
Map replay must reject allocated claims with any new source/alias exclusion,
phantom locals/counters, wrong widths and stale reasons. Test shared argument
rewrites as well as allocation under all policy modes.

Evidence: `build/zp-local-alias-agent/{ast-census.jsonl,guard-impact.json,
machine-access-audit.json,machine-access-audit.log,reproducer-compiles.json,
reproducer-results.json}`. These are audit/projection artifacts; no locals-enabled
after PRG or performance improvement is claimed.
