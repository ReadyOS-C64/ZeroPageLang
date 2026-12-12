> Implemented and accepted in round21. The design/history below records the
> original proposal. Authoritative implementation uses zero_page_scalars.zig,
> zero_page_allocation.zig and zero_page_parameter_map.zig; measured results are
> in optimization/round21-comparison.md and OPTIMIZATION_FINDINGS.md. No scalar
> locals, arrays or lifetime overlays were added. `.scratch` remains unchanged.

# Next Allocation Increment: Private Static Parameters

Design-only follow-up to round 19, 2026-11-10. No compiler changes are made by
this note. Preserve `.allocation = .scratch` exactly as shipped. Add an opt-in
`.allocation = .scalars` whose first implementation includes existing scratch
plus eligible **private static scalar parameters**. Explicit scalar locals and
loop captures are subsequent slices, not a reason to delay the parameter pass.
Keep unique addresses; do not introduce lifetime sharing or a new calling ABI.

## Concrete opportunity in the saved corpus

Inspection used the frozen artifacts referenced by
`optimization/round19-before.jsonl`, not an in-progress build output. Counts below
are source/assembly opportunity counts, not measured performance improvements.

| Source-owned workload | Private scalar-shaped parameters | Bytes | Scalar-shaped compiler scratch bytes |
| --- | ---: | ---: | ---: |
| `zero_page_tictactoe_core.zp64` | 25 | 38 | 8 |
| `zero_page_oscar64_short_scalar_calls.zp64` | 10 | 16 | 10 |
| `zero_page_oscar64_records_aos.zp64` | 0 | 0 | 10 |

The core's parameter shapes plus existing scratch total **46 bytes**, well below
the **142-byte** BASIC-off pool before user exclusions or software-stack claims.
No assembly `#<parameter`/`#>parameter` address references were found for those
25 parameter labels. Full AST eligibility and alias validation are still
required; these are upper-bound candidates, not an accepted allocation list.

The core also has 69 private, scalar-shaped frame definitions totaling 97 bytes,
including parameters, compiler-hidden fields and scalar aggregate components.
Those 97 bytes **must not** be treated as a scalar-local allowlist: a `.byte 0`
shape alone does not establish an independent source object. It does show that
a unique-allocation approach is useful before lifetime overlay is needed.

Illustrative direct-reference counts from saved assembly, including caller stores:

| Parameter | Bytes | Direct references | Current lexical-loop weighted references |
| --- | ---: | ---: | ---: |
| `applyMove_game` | 2 | 98 | 98 |
| `applyMove_index` | 1 | 37 | 37 |
| `blocksLine_cell` | 1 | 5 | 26 |
| `hasPotentialWin_mark` | 1 | 5 | 26 |
| `blocksLine_mark` | 1 | 4 | 25 |
| `findWinningMove_board` | 2 | 8 | 36 |
| `winner_board` | 2 | 6 | 34 |

The last column uses the existing scratch pass's eightfold lexical-loop weight.
It is not an execution count. In particular, it can underweight a small helper
called many times compared with a larger cold function. The saved round-18 core
profile remains a useful guide: winner 176,724; findWinningMove 129,162;
hasPotentialWin 88,526; maskFor 62,650; blocksLine 42,394 CPU cycles. Do not turn
those historical totals into a claimed allocation saving.

**AoS limitation:** the current record-update benchmark puts its record array,
loop counters and scalar captures in exported `main`; it has no private helper
parameters. A parameter-only pass therefore adds no direct opportunity there.
Keep that workload unchanged. Add a companion with a private typed update helper
and the same record values, rounds, results and assertions, then measure both.
Do not rewrite the existing benchmark into a friendlier shape and call the
result a compiler improvement. Local/capture promotion will address that original
main-heavy form only after its eligibility rule is explicitly designed.

## Narrow eligibility rules

A parameter is eligible only when **all** these conditions hold:

1. It belongs to a retained source function with the static-frame ABI. Exclude
   `main`, explicit `export`, DLL exports, any fixed-placement function, and
   explicitly configured ABI roots. Use `frame_layout.effectivePolicy` and the
   existing root/placement metadata, not function-name conventions alone.
2. The program is within the round-19 supported ownership path: no independent
   module/loader pool. Preserve the current module rejection/compatibility
   boundary. Imported source helpers can qualify after lowering if their native
   symbols are private to this whole application; `pub` in a source package is
   not by itself a DLL export.
3. Its AST type is a supported one- or two-byte independent scalar:
   `bool/u8/i8`, `u16/i16/usize`, an actual declared byte enum, or a near pointer
   value. A volatile pointer still has an ordinary parameter slot; do not alter
   the width/order of reads through it. Exclude arrays, structs, unions,
   optionals, far handles/views, near-view handles and aggregate return storage.
4. The final pre-allocation assembly contains exactly one definition in the
   matching `owner=function:F kind=static_frame` section. Its concrete data
   shape and size match the AST parameter (`.byte 0` or `.word 0`). The symbol is
   not an already-defined address alias, duplicate label or code/data object.
5. No other canonical label aliases any byte of that cell. Check frame offsets
   and definition/alias groups, not only equal spellings. Root/field labels for
   aggregates can share addresses; those must remain as one object, excluded
   from this first scalar pass.
6. The parameter cell's address does not escape: reject `&parameter`, any emitted
   address immediate or data expression referring to its address, indexed or
   indirect uses of the parameter **slot**, and unsupported offset arithmetic.
   Ordinary dereferencing of a pointer parameter is different: the pointer value
   may move, while its pointee remains in place. `&pointee.field` must not be
   confused with `&pointer_parameter` after normalized field-name lowering.
7. Initially require typed source call visibility. The simplest safe boundary is
   to decline parameter promotion program-wide when retained opaque inline asm
   exists, leaving current scratch behavior unchanged. A later refinement can
   pin only asm-addressed or untyped-callable functions with an explicit clobber
   contract. Do not assume asm only touches the labels visible in its own body.
8. Decline recursive SCCs initially. No lifetime overlay is introduced, but this
   makes initialization/caller reasoning and future reuse unambiguous. Do not
   change existing diagnostics or static-recursion behavior as part of this pass.

Numeric raw pointers into an owned pool must honor the declared range/reservation
contract. A late relocation can create an alias with an earlier fixed `$02`
access that was disjoint from the old RAM frame, invalidating an earlier proof.
Either diagnose known literal low-page overlaps or require/respect `.reserve`
for such application bytes; never treat an automatically selected cell as safe
just because its old address was ordinary RAM. Document this ownership boundary
and cover a direct overlap/reservation test.

## Pure allowlist helper API

Use a new isolated module, for example
`src/codegen/tass64/private_scalar_eligibility.zig`. It can import the project AST,
frame-policy helper and exhaustive call/escape walkers, but must not call the
emitter or reimplement arbitrary expression lowering. Start with parameters,
whose types are already explicit in `ast.Function.params`.

A practical input/output contract:

```zig
pub const StorageFact = struct {
    label: []const u8,
    owner: []const u8,
    section: enum { scratch, static_frame, other },
    size: u16,
    definition_count: u16,
    plain_zero_scalar: bool,
    has_alias: bool,
    address_escape: bool,
    indexed_or_indirect: bool,
};
pub const Reason = enum {
    eligible, not_parameter, external_root, nonstatic, module_abi,
    unsupported_type, absent_or_duplicate, layout_or_alias,
    address_escape, indexed_or_indirect, opaque_assembly, recursive,
};
pub const Decision = struct {
    label: []const u8,
    function_name: []const u8,
    parameter_name: []const u8,
    size: u16,
    reason: Reason,
};
pub fn classifyParameters(
    allocator: std.mem.Allocator,
    program: ast.Program,
    facts: []const StorageFact,
) ![]Decision;
```

Return both allowed and declined candidates for map/history diagnostics. Define
who owns generated qualified labels and free them once; borrowed AST strings
remain valid only for the program's lifetime. Build facts once from final
pre-allocation assembly. A definition absent because tree shaking removed its
owner cannot become a new claim merely because the original AST still contains
that function.

Walk every supported statement/expression shape exhaustively for source address
escapes, calls and asm. Adding a future AST variant should force review rather
than silently declaring it harmless. Reuse the existing call-target resolver;
collect graph edges only for retained functions and treat unknown calls as a
conservative exclusion.

The current software-stack `frame_layout.planFunction` is **not** a drop-in static
local type service. It intentionally rejects aggregates/strings and certain
return types that ordinary static functions support. Use only `effectivePolicy`
for this first pass. For a later local pass, prefer byte-neutral typed storage
provenance emitted alongside `emitSlot`, or an explicit shared type resolver;
do not duplicate its restricted type inference and quietly broaden it.

## Allocator and map integration

- Add `Allocation.scalars` without changing `.scratch` selection or defaults.
  In `.scalars`, combine eligible scratch and parameter requests under one stable
  benefit/byte ordering, retaining no-sharing physical ownership. A scratch-only
  reference build of this new mode is needed before enabling promotion.
- Extend pure request/claim classification with `parameter`, without
  importing AST types into `src/zero_page.zig`. Keep `claimScratch` compatible;
  add a generic internal claim/replay operation or a separate typed parameter
  method. Map replay currently only accepts `.scratch` for nonfixed markers and
  must validate the new kind against the source allowlist.
- The scalar collector must inspect static-frame sections as well as scratch,
  but accept only allowlisted labels. Never promote every single-byte data
  directive in those sections. Replace the exact definition with a typed
  `address($xx)` alias, preserving all normal parameter stores and loads.
- Continue allocating **after** the existing optimizers. Their original-RAM
  forwarding/range proofs and label counters stay intact. Do not re-run them on
  low-page aliases without explicit ownership-aware modeling.
- Parameter promotion must preserve type diagnostics, caller argument order,
  nested call depth/staging, widening and declared return ABI. This is a storage
  placement change, not the separate call-argument-copy-elimination pass.
- Report source function/parameter identity, width, physical address, reason,
  estimated score, restored byte ranges and ordinary-RAM spills. Retain enough
  identity for independent source-storage comparisons after a frame splits
  between RAM and zero page.

### Weights

For the first implementation the existing lexical-loop weighted direct-reference
count is sufficient, especially since all current core parameters fit. Count
caller parameter writes too. Forced-absolute references should not be credited
with a zero-page encoding saving. Tie-break by qualified label and use the
existing overflow-safe ratio comparison.

A later bounded call-graph heat term can improve small-pool choices: seed main
and externally callable roots; propagate call-site weights on the nonrecursive
DAG; weight known loops conservatively and cap multiplication. Call it a stable
heuristic, not a profile. Do not add a profile-guided compiler flag or a new
training workflow in this increment.

## Initialization, lifecycle and storage proofs

Each typed static call initializes all scalar parameters before entering the
callee. With opaque/untyped entry and address escapes excluded, parameter bytes
need not be zero-initialized at application entry. Keep zero initialization for
selected existing scratch according to round 19's contract. Include a seeded
nonzero-zero-page test proving every supported callee sees copied arguments,
including nested calls and later-argument side effects.

Every claimed BASIC byte still belongs in the entry snapshot/normal-return
restore mask, even when it is not explicitly initialized. This increases startup
and exit overhead; report it alongside body savings. Never compare only the
body and hide the added preservation work. Keep bare entry, BASIC/ROM-call,
normal-return-only and module limitations unchanged.

Current native helpers compare whole RAM static frames and normalize pointers
by frame owner plus offset. After removing parameter bytes, later resident
locals can move to a different offset within that frame. A correct promotion
can therefore fail that normalizer. Upgrade proof identity to the **source
storage object plus byte offset**, and compare promoted bytes through claim
metadata. Do not broadly ignore pointer/frame bytes or use registers alone.
Check return registers/flags/stack, source-visible RAM, parameter values, object
aliases, complete protected zero page and restoration on early normal returns.

## Small test and baseline sequence

1. Add/validate `.scalars` enum and map metadata while running scratch-only
   selection. Preserve all `.scratch` binaries. Pin this compiler and measure
   new `.scalars` fixtures with unchanged inputs. This is the honest
   same-source/same-policy baseline; the old v19 compiler cannot parse a future
   enum, so it must not be presented as if it did.
2. Pure allowlist tests: each scalar type, actual enum versus struct, static
   versus stack, main/export/ABI/placement/module roots, retained versus absent
   functions, duplicate/alias cells, addresses/asm, recursive SCCs, and range
   pressure. Fallback must be explicit and deterministic.
3. Targeted Peddle: byte/word and enum/pointer parameters; nested calls and
   source order; all flag/decimal modes; pointer target page crossings and
   volatile width; seed every page-zero byte; compare source objects and caller
   storage; prove protected bytes and exit restoration. Include one reserved
   low-address application variable and one deliberate collision diagnostic.
4. Fixed-corpus checks: current core, short calls, all source-policy Oscar64
   examples, ordinary nonpolicy controls, module/placement fixtures, and a
   separate helper-based AoS companion. Existing AoS/SoA sources remain fixed.
5. Batch host/assembler checks, reports against the pinned same-policy baseline
   and prior round, source-label identity, and the next planned optional VICE
   milestone. Do not run the full slow VICE matrix per tiny substep.

## Work partition

- **AST/parser worker:** add only enum/diagnostics and new policy-negative tests;
  no shared emitter edits. Land the scratch-only reference semantics first.
- **Eligibility worker:** own only the new pure allowlist module and its unit
  tests. No parser/emitter or global type-inference changes.
- **Integration owner (main):** extend candidate fact collection, request kinds,
  final aliases, maps and restoration masks in the existing shared files.
- **Verification/example worker:** own new `.scalars` fixtures, source-object
  proof support and helper-based AoS companion; no compiler edits.
- **Main coordination:** pin the reference compiler before promotion, run the
  shared tests/checkpoint, update history and next plan, and queue scalar locals
  only after parameters are measured. Next local eligibility should begin with
  independently typed nonaggregate declarations, then bounded captures with
  explicit source/object metadata. Lifetime overlay remains deferred.

## Implemented pure allowlist module

`src/codegen/tass64/zero_page_scalars.zig` now provides the accepted
`StorageFact`, `Decision`, `Reason`, `classifyParameters` and `freeDecisions`
API without changing the parser, allocator enum, emission or maps. Facts use
`label`, static-frame `owner`, `size`, `zero_initialized`, `has_aliases`,
`indexed`, `address_escapes` and `assembly_sensitive`. The module cross-checks
actual AST parameters and explicit scalar types; duplicate facts, wrong owners,
width/shape changes and alias/escape facts cannot become eligible by appearance.

Its exhaustive AST walk gathers calls, source slot addresses and opaque asm
through nested branches/loops/block and switch expressions, builtins, test
arguments and REU expressions. Known nonleaf DAG calls remain supported. Only
actual recursion-cycle members are recursive; unknown calls propagate to their
callers. Retained opaque asm initially disables parameter promotion throughout
the program, while an unused asm declaration does not poison typed live code.
Returning a pointer value does not imply the address of its parameter slot escapes.

Eleven substantive unit tests pass, including failure injection at every helper
allocation point. An additional private harness loads the exact saved R19 core
source and supplies all 75 scalar-shaped frame facts from its frozen assembly:
it confirms **25 eligible parameters / 38 bytes**, excluding nonparameter objects
by AST identity. The combined run has 13 passing tests including its import test.
Evidence and snapshot hashes are in `build/zero-page-agent/scalars-expanded-proof.log`
and `scalars-proof-provenance.json`. Private source copies avoid modifying main's
shared test imports during the ongoing R20 checkpoint. This validates eligibility,
not final placement speed; `.scalars` integration and same-policy baselines remain
owned by the main thread.


## Mixed policy requests implemented for R21

`src/zero_page.zig` now adds `Allocation.scalars`, `ClaimKind.parameter` and
`Request.kind: ClaimKind = .scratch`. Existing request literals and scratch-only
methods retain their behavior. `Plan.claimParameter` accepts one- or two-byte
slots only and returns an ordinary-RAM spill outside scalar mode or when a whole
contiguous slot is unavailable. It uses the same explicit ownership/restoration
masks and unique-address allocation as scratch.

`allocateScratch` now accepts mixed scratch/parameter requests while preserving
its deterministic overflow-safe benefit/byte ordering. It rejects fixed-pointer
request kinds, invalid parameter widths and duplicate labels before making any
request claims. New allocation errors are `InvalidZeroPageRequestKind` and
`InvalidZeroPageParameterSize`. Scalar eligibility remains the separate AST
helper's responsibility; policy methods do not import compiler AST state.

All 16 pure policy tests pass, including seven new tests for mode separation,
mixed priorities, fixed claims, complete slot spills, restoration masks,
prevalidation atomicity, unchanged scratch placements and all-allocation-failure
cleanup. Log: `build/zero-page-agent/policy-scalars-final.log`. No parser,
backend, map or shared installation was changed by this policy increment. Main
still owns pinning the `.scalars` scratch-only reference compiler before enabling
parameter selection and measuring actual behavior/size/cycle changes.
