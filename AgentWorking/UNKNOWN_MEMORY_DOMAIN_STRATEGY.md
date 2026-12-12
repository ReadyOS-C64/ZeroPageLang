# Unknown memory domains: parameter and future local placement

Status: read-only design/audit against frozen R35 source and compiler `1eb9d43cfd93efd39f41b3395331e6773e5202de37cbf7fee8b93826cb7db46d`. No production code, reasons, allocation policy, argument optimizer, or maps changed. Private evidence is in `build/unknown-domain-audit-agent/`. This does not certify the existing placements or the 38-local/53-byte core candidate ceiling.

## Concrete result and immediate priority

The retained `layout_observer` guard closes integerized-address reconstruction, but does not cover all supported memory consumers. In particular, **ordinary u16 REU addresses/lengths require no pointer cast**, and an **exported/configured ABI pointer can enter a private callee without an `int_from_ptr` or `ptr_from_int` expression**. Optional pointers, pointer-bearing struct values, and union pointer payloads are actual supported inputs, not hypothetical AST tags.

Eleven dedicated source probes compile with the frozen compiler and currently allocate private parameters in these situations. Actual map/assembly evidence is in `probes.json` and `cases/`:

| Probe | Current parameter claims | Important effect |
| --- | --- | --- |
| Exported `*u8` input forwarded to a private reader | `read_p` $02–$03, `read_tag` $04 | Input can point into a relocated private cell; excluding only the public owner does not protect it |
| Explicit configured static ABI root, same forwarding | Same | A known call from main is not required for an externally rooted entry |
| Exported `?*u8` input and optional payload | Same | Null branch has no pointee read; present branch is unknown, not a finite main-origin set |
| Exported `struct { ptr: *u8 }` input | Same | Recursive type shape is necessary; top-level `.pointer` tests miss the input |
| Exported `union(enum) { none, ptr: *u8 }` input | Same | Track active payload plus its unknown pointer origin |
| Exported pointer passed and returned without dereference | `identity_p` $02–$03, `identity_tag` $04 | Pointer value transfer is not a pointee observation; this is a recovery control |
| `copyReuToC64(reu, addr:u16, len:u16)` through a private helper | `copy_addr` $02–$03, `copy_len` $04–$05, `copy_tag` $06 | The DMA destination can reach any of these cells; no pointer-cast AST is present |
| Exported pointer passed to fixed-heap `free` | `release_p` $02–$03, `release_tag` $04 | Runtime writes two bytes through the supplied pointer without checking heap membership |
| `c64.screen.putAt(x, 255, tag)` | `paint_tag` $02, `paint_x` $03 | Actual emitted `STA $FFD8,X`; x=$2A reaches $0002 after 16-bit wrap |
| Literal `*volatile u16` at $FFFF | `read_tag` $02 | Full physical width crosses $FFFF/$0000; do not truncate the footprint |
| Literal many-pointer $FFF0 with runtime u16 index | `read_index` $02–$03, `read_tag` $04 | A literal base alone does not bound its eventual access footprint |

These are source/assembly/claim observations, not new after-code CPU or performance results. The screen coordinate is accepted by the current parser/emitter: Y is only checked by `constU8`, not by a 25-row restriction. Do not invent an invalid-coordinate or native-address exclusion to discharge it. A future language restriction would be a separate explicit design decision, not an optimizer proof.

The fixed-address pool reservation contract remains necessary: literal/native/external addresses do not follow compiler aliases. It is not sufficient as a blanket proof for every address expression, unchecked index, DMA length, or unknown incoming pointer. The actual complete footprint must either be known and reserved/disjoint, or fail closed. Before-image resident aliases also matter, not only potential hits in the future pool.

## Inventory of supported domain introductions and observations

The authority is the current `ast.Expr`, `Stmt`, `Value`, `Type` and the actual lowering paths, not a source-name allowlist. Production visitors should be exhaustive switches; a new AST tag must require a deliberate effect rule. The private census uses structural recursion only for event counting and is **not** a production effect/provenance proof.

| Source/lowering path | Domain introduced or consumed | Required treatment |
| --- | --- | --- |
| `reachability.rootReason`: main, source export, explicit ABI, placement, module export | External/native entries can supply arbitrary valid typed values, independent of known main calls | Seed external roots separately; join unknown with finite source origins, never overwrite unknown with a known caller |
| `Type.pointer`, optional pointer, custom structs/unions containing pointers; arrays of custom structs | Near addresses can be nested in ordinary by-value objects and payloads | Recursive resolved type traversal with cycle/unknown handling; pointer fields remain distinct views of their complete object |
| Pointer VALUE loads, assignments, arguments, returns, comparisons not currently admitted | Address bits move without consuming the target | Propagate origins, not a read/write footprint. Returning/passing a pointer alone is not a pointee access |
| `Expr.deref`, `Stmt.deref_assign` | Explicit scalar/enum pointee read/write | Actual child width, byte order, volatility and modular effective address; a word is two physical reads/writes |
| `Value.field`, dotted assignment/compound-assignment names | Struct-pointer auto-dereference can be implicit; pointer fields can themselves yield further pointer values | Resolve base binding/type and field path. Do not count every field as direct storage or assume pointer-to-pointer syntax rejection removes pointer chains through fields |
| `array_index`, `array_field_index`, all array assignments/compound assignments; pointer struct-array paths | Direct arrays, many pointers, pointer-backed struct arrays and AoS field offsets | Actual emitted index/scaling/address width, read/write/RMW span, whole-object bounds and cross-base aliases. A runtime index is not proved `< array.len` by its type |
| `for_stmt.source` and captures | Automatic element reads/copy/counter effects are not explicit array-index Expr nodes | Emitter-owned object/count/element-width proof, exact loop entry/backedge and capture identities |
| `address_of` of scalar, struct/field or literal-index array element | Finite object+offset origin; may expose a candidate or enclosing object | Actual declaration/root identity, field offsets and width; direct escape precedence remains intact |
| `ptr_from_int`, `int_from_ptr`, casts/arithmetic feeding addresses | Literal fixed addresses or unbounded/layout-derived domains | Keep R32 barrier. Literal exception means syntactic constant base only; classify accesses separately. `@as`/const expressions do not become proved origins automatically |
| REU `copyC64ToReu`, `copyReuToC64`, `swap`, `compare`, `copyFromC64`, `copyToC64` | **C64 address and length are ordinary expressions**; far side is a different address space | Source read / destination write / both / compare read, exact C64 circular span, runtime length semantics and hardware effects. Recursing through integer expressions is insufficient |
| REU `fill` and `present` | Fixed C64 fill-byte scratch and fixed MMIO detection/runtime effects | Model generated owned scratch and MMIO effects; fill is not an arbitrary C64 address input merely because its length is dynamic |
| Near heap arena/fixed `allocBytes`, optional payloads | Near pointer whose intended origin is a configured C64 heap region | Validate region/bounds/allocator semantics and nonclobber induction; unknown writes can corrupt allocator cursor/free-list state |
| Fixed-heap `free(ptr)` | Actual two-byte write through ptr; later allocator reads that linked list | Prove allocation origin/alignment/lifetime or mark unknown. Current generated free does not range-check the argument |
| Far REU heap handles/views | REU address/length is not automatically a C64 pointee | Keep spaces separate. C64 DMA endpoints and generated record buffers still need their own effects |
| Inferred near views from `materialize`/`materializeRange`, `.get/.set/.flush/.flushRange` | Near heap address plus record index/size; methods are ordinary `CallExpr` syntax | Resolve typed binding/method before unknown-call fallback; get/set use indirect C64 accesses and flush reads via DMA. Dynamic index/start needs a real interval proof |
| Function/aggregate/optional/union returns and payload captures | Pointer origins and object bytes can cross calls and CFG joins without casts | Summarize actual return alternatives; preserve root/field identity. Unknown return origin remains unknown; scalar return alone has no pointee effect |
| Modules/loaders/dependency calls, banked placements, foreign control | Opaque code may read/write/return memory domains or alter banking | Preserve current module/placement exclusions. Do not infer noalias from a typed return signature or a known numeric ROM entry |
| Inline assembly | Arbitrary memory/control/mapping observers | Existing retained-global opaque-assembly exclusion remains; unknown ASM operands are not a domain certificate |
| Screen/console/string/KERNAL/time builtins | Some fixed footprints, some runtime-derived addresses/lengths, firmware workspace effects | Exact lowering-specific summaries, not “builtin therefore safe.” Dynamic screen X plus fixed base may wrap; constant screen coordinates can be finite. String buffers/copies require actual bounds and state protection |
| `test6502` memory/stack expectations and snapshots | Explicit source-visible test observations in host/hook contract, not arbitrary imported pure calls | Account for actual expression reads and literal observed ranges. Do not mask observations to make relocation pass |
| Global strings/arrays/types | No executable global-init AST today; literal payload storage only | Preserve current emission rejection boundary; runtime initializer support must join retained effects before relying on this fact |

Near/far view type tags exist in the lowered AST and inferred locals/optional payloads. The current source `parseType` admits scalar/pointer/optional/array/custom identifiers, not an arbitrary source spelling for a near-view type. Do not claim an exported near-view parameter is accepted merely because `.near_view` exists; a future such front door must seed its external address unknown. Existing inferred near views and their actual method effects are already in scope.

`peek`/`poke` in current examples are ordinary source functions, not a compiler memory builtin: the integer-address forms use `@ptrFromInt(addr)`, while pointer forms consume the supplied target. Their call summaries must follow the actual body. The cast-free integer-address compiler consumer found here is the REU API. Unknown ordinary source function names fail emission; supported view methods/runtime/module calls still require explicit effect classification rather than being mislabeled pure.

Top-level array-by-value function parameters/returns, pointer-to-pointer types, general pointer casts/arithmetic, slices, extern/function-pointer calls and raw integer-to-struct pointer casts remain outside the supported subset. Rejection does not eliminate nested supported pointer fields, scalar address operands to DMA, or unchecked index arithmetic.

## Effect-domain design

Use separate value and effect objects, keyed by typed declaration/storage identity rather than label spellings:

```
AddressValue = finite set of {object/root identity, byte offset interval}
             | finite absolute circular intervals + address space/bank
             | unknown
Effect = {site/owner, read|write|rmw|escape|foreign,
          full logical width, physical byte roles, address value,
          index/scaling/address-width/wrap semantics, ordering, proof premises}
```

A pointer value loaded from a known root is not the root's pointee. An unknown write that can overlap a pointer cell, aggregate pointer field, table, heap metadata, source bound or guard flag invalidates the derived origin/range facts. Source call propagation alone is therefore conditional until the nonclobber invariant is established. All reachable accesses must be covered or explicitly unknown; a finite origin is not proof its indices stay in the object.

For external roots, seed each relevant pointer-bearing leaf unknown; ordinary u8/u16 input domains retain their full valid values. An ordinary integer becomes an address domain only when an actual consumer uses it that way (DMA, pointer reconstruction, index arithmetic), not whenever it is passed. Optional presence/union selection can guard a use but cannot change a present unknown pointer into a known main object.

At joins, union alternatives; for loops/recursive calls widen unresolved state to unknown. A source-local address remains an object identity through aliases. A literal absolute address does not relocate; prove both old-image nonalias and future-pool ownership. Use exact modular split spans when implemented, otherwise reject wrap/overflow; never truncate the span or filter valid native test inputs.

For each placement candidate, require that every relevant effect is either a proved use of that same object or disjoint from the **entire original object and every possible selected future byte**. Canonical cross-base and indexed accesses can reach a neighboring object even if its label is never named. CPU logical bank domains must remain explicit; different symbol names or a ROM-looking numeric value are not physical-disjointness proofs.

Compiler scratch/capture cells have a private ABI, but source formal/local objects retain source semantics. Hidden loop counters have no stable source address ABI; this does not make an unknown write unable to corrupt them. External IRQ/NMI/KERNAL ownership remains governed by source policy and documented firmware constraints, not a guessed globally noalias environment.

## Implementable repair, with honest scope

**Bounded immediate repair:** add a retained whole-image placement-domain summary that at least recognizes external pointer-bearing roots plus actual pointee consumers, unproved C64 DMA endpoints/lengths, unproved fixed-heap free, implicit pointer-field/index consumers, unknown foreign effects and wrapping builtin footprints. With no proven target set, pin all potentially affected private parameter/local candidates, conservatively the whole retained image. A foreign pointer in one entry can target another private owner; excluding only its call closure is insufficient. Unreachable observers/effects do not taint retained code.

A first bounded implementation may conservatively combine “external pointer-bearing input exists” with “any retained pointee consumer exists” rather than implementing full origin propagation. It can preserve the pure passthrough control only when no relevant pointee/escape effect is present. That is conservative but **does not close the separate internal unbounded-index/pointer frontier**. State this limitation explicitly rather than claiming complete placement safety.

**Complete conservative gate for parameters and new locals:** every final relevant indirect/indexed/foreign effect needs a certificate linked to actual lowered access and all optimizer lineage, or placement fails closed. Existing generated-copy loops, known absolute nonwrapping ranges and directly canonical fixed-width effects can receive narrow initial certificates. The core needs the real origin, generated-copy/index and counter-clobber proofs described in the alias checkpoint; no function-name, field-name or native input allowlist substitutes. If those proofs are not ready, retaining all current core placements as unquestioned safe axioms is not justified.

Suggested internal boundary:

```
analyzeRetainedPlacementDomains(program, owned typed objects,
                               actual linked access effects,
                               canonical before/projected ownership)
    -> owning {candidate decisions, unknown effect sites, proof dependencies}
```

The source summary can initially reject without access metadata; it must not authorize when physical coverage is incomplete. The facts worker's `AccessInventory` proposal provides raw logical groups, physical byte roles, address recipes and unmodeled records. Its anchors are tied to an immutable pre-stride snapshot. String-only optimizer passes currently lack lineage, so do not match repeated instructions by text/ordinal and call them final identities. Inventory roots alone authorize no placement.

Keep existing owner/type/storage/address-escape/ASM/module/recursive/unknown-call reason precedence. Preserve existing `layout_observer` before a new placement-domain reason. Override only otherwise placement-eligible decisions. A proposed name is `unproven_memory_domain`, with site-level diagnostics separating ABI input, unbounded index, DMA, allocator, wrap and uncovered lowering; **no reason is added in this audit**. A known intersecting absolute footprint may pin specific cells; an unknown all-RAM footprint cannot.

Map replay must recompute the retained source-domain barrier and reject allocated claims when it applies. Earlier producer storage exclusions may still precede the new global domain reason, just as with `layout_observer`; graph/owner reasons remain exact. Do not reconstruct fake clean storage facts as proof that removed original storage or final machine accesses were disjoint. Wider physical proofs need explicit immutable evidence/replay, not a new metadata reason string alone.

## Keep R33 argument motion independent

Placement changes an object's address for its whole lifetime. R33 moves a bounded argument store earlier and removes capture copies; it does not relocate the parameter. Its current full-call grammar, unique typed destination/capture identities, both-frame visible-RAM checks, exact end→callee JSR, final byte/word endpoint handling and mandatory suffix checks against **both destination and removed temporary** are independent physical obligations.

An unrelated unknown-memory domain elsewhere in the image is not automatically a counterexample to that bounded machine proof. A later indirect/volatile/DMA/call effect inside the moved store's suffix remains a barrier. A first-expression volatile producer can remain safe because its effects finish before the store. Do not implement this placement repair by silently making new placement-excluded decisions generic `.eligible`, or by broadly dropping R33 to staging without assessing its proof.

Prefer two explicitly typed consumer products sharing the old semantic/storage base checks: placement decisions consume whole-image domain proofs; `call_argument_proof` produces an argument-destination witness only after its full local grammar/suffix/visibility proof. If retaining the current enum/API temporarily, a consumer-specific local allowance for a new placement-only reason needs that same full independent proof and dedicated tests before integration. No consumer may reuse it as allocation permission. The R32 classifier and R33 production source remain unchanged here.

## Measured potential impact, not performance

A private census uses the actual R35 CLI import loader and `reachability.collectProgram` on all 288 saved corpus sources. Every joined map is from a frozen R35 artifact whose PRG hash matches its measurement row. Counts are syntactic retained events, not resolved/linked access facts. Categories overlap.

| Conservative analysis category | Images | Images with current parameter claims | Current claims/bytes potentially pinned (ceiling) |
| --- | ---: | ---: | ---: |
| External pointer-bearing roots (recursive shape) | 0 | 0 | 0 / 0 |
| Nonliteral REU C64 address or length syntax | 0 | 0 | 0 / 0 |
| Any explicit REU C64 operation | 5 | 0 | 0 / 0 |
| Heap free | 2 | 0 | 0 / 0 |
| Any explicit dereference | 35 | 1 | 10 / 16 |
| Any nonliteral indexed expression/assignment | 70 | 6 | 51 / 79 |
| Unresolved source call / view method | 6 | 0 | 0 / 0 |
| Explicit dereference OR nonliteral index | 90 | 7 | **61 / 95** |
| Existing integer/layout observer | 30 | 0 | 0 / 0 |

There are exactly 61 current parameter claims / 95 bytes across seven images in this corpus. The coarse combined category reaches all of them, including scalar core's 25 parameters / 38 bytes. It is **not** a finding that every such access is unsafe: many have useful bounds/origins. It measures the cost ceiling of refusing unproved effects until certificates exist. The narrower new external-root/DMA/free repair has zero current corpus claims to remove, so dedicated negatives are indispensable; corpus absence proves no safety. No after CLI, PRG delta, CPU-cycle change or competitor comparison follows from these counts.

## Mandatory tests before a repair lands

1. Exported and configured static ABI pointer inputs forwarded into a private reader/writer; pass addresses at the first/last byte of every candidate and neighbor, including another owner. Repeat optional and supported struct/union pointer payloads. Keep every valid native pointer value in the test domain.
2. Pointer-value identity/passthrough and optional-absent controls; unrelated unreachable observer; finite known external-object roots. Check type shape recursively without source-name rules.
3. Ordinary u16 REU source/destination/length inputs for read, write, swap and compare; fixed literal disjoint/reserved controls; zero length/hardware semantics and wrapping spans. The source contains no pointer cast in these negatives.
4. Fixed-heap free with unknown public pointer versus proved fresh allocation; allocator metadata corruption/unknown-write havoc; near-view get/set/flush with unknown index/start versus exact materialized bounds.
5. Many-pointer and array indexes: other-base positive/negative offsets, scaled word high byte, $FFFF and ZP indexed wrap, unbounded external u8/u16 values, and runtime arrays with no inserted bounds checks. Include screen `STA $FFD8,X` wrap and bounded coordinate controls.
6. Auto-deref field read/write/compound assignment, pointer-valued field loaded then dereferenced, optional/union payloads, argument/return propagation and CFG merges. Generated for/copy/switch effects must be covered even without explicit deref Expr nodes.
7. Every earlier exclusion reason wins; map rejects stale allocated/new-reason claims and accepts only valid earlier storage exclusions. OOM releases domain/effect provenance on all paths.
8. R33 separate controls: later volatile/indirect byte suffix stays marker-strip-only; earlier volatile word producer can still recover with exact reads/order/final high reload; full copy-phase grammar and both visibility bounds remain mandatory. No generic placement-eligibility override.

## Primary local references and proof artifacts

* `src/ast.zig`: Expr/Stmt/Value/Type, OptionalChildType, ReuTransfer/ReuFarCopy, ForSource, builtins.
* `src/parser.zig`: `parseType`, `parseAddressOfTarget`, `parseReuTransferArgs`, `parseReuFarCopyArgs`, `parseCoord`, `parseC64Stmt`, `parseFarViewMaterializeExpr`; syntax and semantic subset boundaries.
* `src/codegen/tass64/emitter.zig`: `emitReuStmt`, `emitReuTransferSetup`, `emitReuFarCopySetup`, `emitNearViewPointerSetup/GetToStorage/Set`, `emitFarViewFlush/Range`, `emitHeapFreeRoutine`, pointer/array/aggregate lowering and generated REU runtime.
* `src/codegen/tass64/c64_emit.zig`: actual screen/string/KERNAL lowering; `runtime.zig`: address formulas and fixed helper effects.
* `zero_page_scalars.zig`, `zero_page_allocation.zig`, `zero_page_parameter_map.zig`, `reachability.zig`: current decision, producer, replay and root boundaries.
* `call_argument_rewrite.zig` / `call_argument_proof.zig`: R33 independent physical proof; `docs/abi.md`, `docs/memory-model.md`: native/private scratch, D-clear address ABI and source pool ownership contracts.
* `AgentWorking/local-alias-prototype/README.md`, `ZERO_PAGE_LOCAL_ALIAS_PROOF.md`: residual internal alias/counter/nonclobber frontier. `build/source-access-facts-agent/API_PROPOSAL.md`: proposed raw access metadata; proposal only.
* `build/unknown-domain-audit-agent/{census.jsonl,joined-census.json,impact-analysis.json,probes.json,probes.log,cases/,proof.json}`: frozen read-only evidence.
