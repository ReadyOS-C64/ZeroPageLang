# Lowered access linkage before further zero-page allocation

Status: read-only R35/R36 audit and implementation proposal. No compiler change, new allocation, emulator execution, or VICE execution. The audited executable is the accepted R35 compiler, also pinned as R36 before: SHA256 `1eb9d43cfd93efd39f41b3395331e6773e5202de37cbf7fee8b93826cb7db46d`. All 77 original sources were checked against `optimization/round35-source-freeze.json`; private IO instrumentation changes only emitter, optimizer and pipeline copies. Current development sources may contain later inventory work; the frozen sources are authoritative for this audit.

The current passes preserve the ordered source-function indirect instruction stream in the six traced programs. **That invariant does not bind source accesses to final effective addresses.** It cannot authorize more parameter or local placement. Actual pointer definitions, index definitions, evaluation instances, control guards, helpers, banking and bulk effects must remain linked or explicitly decline allocation.

## Evidence and scope

Private evidence is under [`../build/access-link-audit-agent/`](../build/access-link-audit-agent/):

- `trace-manifest.json`: six complete trace/fresh-pin/frozen-corpus PRG identities, original source hashes, commands, actual stage paths and sidecars.
- `build-provenance.json`, `instrumentation.diff`: coherent frozen source inventory and private IO-only modifications.
- `stream-audit.json`: every selected pre-stride → stride-prefix → returned-emission → argument → individual old optimizer → new optimizer → pre-ZP → final boundary.
- `switch-footprints.json`: actual encoded guarded lookup proof for both split table reads in all three core policies.
- `audit-provenance.json`: hashes binding this report, scripts and evidence. This is a diagnostic audit, not an implemented SourceAccessID mapper.

| Actual program | Static source-function indirect sites | Repeated equal signature groups | Static source-function memory instructions, raw → final |
| --- | ---: | ---: | ---: |
| Core default | 34 | 8 | 1271 → 769 |
| Core scalars | 34 | 8 | 1271 → 769 |
| Core scratch | 34 | 8 | 1271 → 769 |
| Oscar64-style AoS | 20 | 2 | 432 → 350 |
| Oscar64-style page copy | 8 | 2 | 227 → 189 |
| REU smoke | 1 | 0 | 89 → 53 |

These are static instructions, not dynamic accesses or bus events. Runtime/helper sections are excluded from the source-function sequence comparison. The REU program's one indirect CPU instruction cannot represent its two DMA transfers and compare. Source memory instruction counts include direct, indexed and indirect operations. The core final 769 comprise 702 direct, 33 indexed and 34 indirect operations.

All six preserve the per-function ordered indirect opcode/operand signatures at every captured boundary. AoS exercises an actual emitter stride rewrite. In each core nine indirect-owning functions' first instruction text offsets move; repeated identical `lda (zeropage_ptr_tmp),y` instructions are common. `stream-audit.json` also gives two static counterexamples accepted by an ordinal/text matcher: swapping pointer roots while keeping every indirect instruction unchanged, and reversing word-byte roles through `Y` changes while retaining two identical indirect loads. Neither is a CPU test.

## Actual transformation audit

The frozen pipeline is [`../build/opt-after/round35/frozen-src/codegen/tass64/pipeline.zig`](../build/opt-after/round35/frozen-src/codegen/tass64/pipeline.zig). Its ordering matters: retained emission → arguments → old optimizer → pointer-add → X → legacy A → boolean → CFG1 → ordinary A → conditional CFG2 → word-zero → capture DSE → capture storage pruning → ZP allocation. Ordinary A is guarded separately by absence of module configuration. Modules, placements and opaque ASM retain their existing individual pass guards.

| Phase / source under frozen `codegen/tass64/` | Actual effect relevant to linkage | Required certificate |
| --- | --- | --- |
| `pipeline.zig`, `reachability.zig` | Full semantic dry emission may be replaced by a second retained-program emission; whole functions vanish. Helpers are selected on demand. | Select exactly one emission inventory. Dispose dry facts. Record removed owners through reachability; never merge IDs from both emissions. |
| `emitter.zig:387`, `stride_rewrite.zig`, `stride_selection.zig` | Before returning, rewrites scratch multiplication setup/call to specialized stride helper. Then appends helper bodies, slots and rodata. Matched setup has no indirect pointee instruction, but address arithmetic, calls and auxiliary effects change. | Immutable **pre-stride** snapshot ID/hash, exact arithmetic/helper replacement proof, appended-effect inventory and fresh derived helper/call-context IDs. Returned-assembly offsets cannot stand in for raw offsets. |
| `call_argument_rewrite.zig`, `call_argument_proof.zig` | Retargets/removes direct private capture copies and final-word reloads. Indirect/unknown/volatile/later-call adversaries constrain suffix motion. | Exact source producer identities, direct-copy proof, changed auxiliary writes and dependencies. Local suffix safety is not a lifetime-wide address-domain proof. |
| `loop_invariants.zig` | Moves four pointer-setup instructions to the preheader, removes repeated setup, retains indirect read bodies in lexical order. Setup execution multiplicity changes. | Source pointer stability, clobber proof, positive trip count/first-read dominance, exits and new reaching definitions. No claim that pointee reads were hoisted. |
| `loop_ranges.zig` | Hoists captured high-byte zero initialization and replaces proven high-byte reads by immediate zero. | Original For/capture identity and actual interval/guard proof; preserve modular semantics and overlap KILLs. |
| `pointer_reuse.zig:21` | Removes redundant pointer materialization while preserving the byte/word indirect read body. | Bind remaining access to previous P-low/P-high definitions and intervening nonclobber proof. Text equality of the final LDA is insufficient. |
| `optimizer.zig`, `value_cleanup.zig` | Adjacent direct-load and register/stack cleanup does not select indirect loads. Can remove direct RAM reads, change Y/transfer definitions or delete private pushes/pops. | Preserve source access effects and actual index/value reaching definitions. Do not use all-memory ordinal or unused page-one bytes as access identities. |
| `pointer_add_forwarding.zig` | Keeps V-low/V-high/P-low/P-high writes and their order; uses current A/X instead of redundant direct operand loads. | Bind exact four writes, P/V disjointness and actual address-expression equivalence, including flags/decimal contract. Existing arithmetic proof does not automatically identify source roots. |
| `x_value_forwarding.zig`, `branch_a_forwarding.zig` | Direct canonical visible-RAM LDA becomes TXA or ORA #0. Ordinary branch forwarding has rooted dependencies. No indirect selection. | Track replaced direct source reads/value equivalence, A/X roots and edge/guard dependencies; later CFG may remove ORA. |
| `boolean_materialization.zig`, `cfg_dead_values.zig`, `word_zero_compare_rewrite.zig` | Materializer/control or dead immediate/flag instructions vanish; no indirect instruction selected. Word-zero removes branch/CMP while retaining equivalent carry consumer. | Revalidate source access control domains and indices against the actual surviving CFG, including all entries and unknown-control barriers. Same access order alone does not prove same execution conditions. |
| `dead_call_writes.zig`, `dead_call_storage.zig` | Deletes proven unread private capture-byte stores and unused canonical `.word` cells. Keeps source producers/indirect reads. | Explicit deleted **auxiliary** byte effects with family/alias proof; do not delete source groups or broaden to source/formal objects. |
| `zero_page_allocation.zig`, map replay | Rebinds logical cells to actual aliases and emits entry/exit init/restore effects. Pointer operand spelling may stay constant while addresses relocate. | Logical object → actual binding certificate, full policy/claim replay and future-mask interference proof. Include lifecycle effects; numeric address similarity is no proof. |

No optimizer selector examined clones or reorders source indirect pointee instructions in this frozen path. This is a code audit plus six concrete stream checks, not a theorem for every accepted source or future pass. Lowering itself can emit loops, duplicate evaluation, split accesses or share helpers. Those require explicit metadata even if later optimizers preserve their text.

## Producer checkpoint review

The private producer checkpoint is [`../build/source-access-facts-agent/API_PROPOSAL.md`](../build/source-access-facts-agent/API_PROPOSAL.md), with a pure owning module and seven unit/OOM groups. It has no actual lowering hooks or core access report yet. Owned strings, independent counters, exact immutable snapshot sealing and explicit runtime-bulk unknowns are useful foundations. Its small module proves structural validity of **declared** anchors, not exhaustive effect coverage, byte-role address semantics, expression order or placement eligibility.

Before broad lowering, make these boundaries explicit:

1. Add inventory completeness/coverage status by effect domain and owner. Every physical effect must be modeled, auxiliary with a justified summary, or unknown. A partial inventory cannot return an eligible result.
2. Include evaluation-instance IDs and actual append order, not only byte roles. Word loads can be HIGH-before-LOW (software-stack loads); repeated equal instruction text cannot establish byte-role order. Validate unique required physical anchors/cardinality against each real lowering shape.
3. Array math assignment lowers a cloned LHS read/index and later the original write/index. Record distinct evaluation epochs; do not assume one index evaluation or same effective address for read and write, especially with effectful expressions.
4. Split-table word results require separate address fragments. Here HIGH and LOW use different arrays; one group-level base plus offsets 0/1 would be wrong. Support per-anchor EA recipes/composite fragments or mark that context unknown.
5. Exact prefix preservation is a narrow boundary: helpers/runtime code appended after the snapshot still need inventory. A raw snapshot can contain unresolved helper/data names; it is not an assembled image or complete program-effect model.
6. Include indirect ALU operations, software-stack FP/SP accesses, runtime helpers and foreign summaries, not just LDA/STA through the usual pointer temporary. Indirect JMP is a control effect, separately modeled or a barrier.
7. Ordinary-u16 REU host addresses can bypass pointer-cast observers. Record DMA read/write domains at actual helper/command triggers, direction/count/steps/wrap/bank semantics. Unknown bulk effects must pin relevant placement; a direct MMIO register store is not the full effect.

## Proposed fail-closed linkage API

Keep linkage separate from source footprint and allocation eligibility. A producer result should be `partial_raw`, `complete_raw`, `lineage_verified`, or `unmodeled`; allocation consumes only a separately checked placement certificate. IDs are scoped by retained emission and source snapshot, not just owner/name.

```text
EmissionKey = { compiler/source revision, retained AST digest, emission serial }
SnapshotKey = { EmissionKey, phase, assembly digest }
PhysicalAccess = { SourceSiteID, GroupID, EvalInstanceID, AnchorID,
  effect domain, read/write/RMW, logical byte role, physical width,
  exact snapshot offset/instruction, EA recipe, value/dependency IDs,
  control domain, iteration/copy context }
PassCertificate = { pass revision, input/output SnapshotKey,
  complete effect accounting,
  preserved mappings,
  deleted effects + semantic proof,
  replacement/hoist recipes + dependency/guard/value/order proof,
  cloned effects + unique derived IDs and execution-domain relation,
  generated runtime/auxiliary effects, unresolved domains }
```

The checker must account for every input anchor and every output effect, with explicit many-to-one/one-to-many relations where real lowering requires them. A source aggregate copy can be one source group, several static instructions and many dynamic iterations. A shared helper can serve multiple call sites: bind context/call summaries, not one global helper instruction to an arbitrary source site.

An effective-address recipe must retain actual low/high pointer reaching definitions, index/Y reaching definitions, root/object identity, field/element scale, modular arithmetic width and wrap, memory-bank view, access width, copy direction/count/guard, and any source D-clear ABI premise. Comparing opcode/operand strings or instruction order does not prove these. For hoisting, preserve pointee execution domains while explicitly changing auxiliary setup multiplicity. For RMW, source read/write evaluations and hardware RMW bus semantics are separate concepts.

A bridge may parse and revalidate the complete actual before/after instruction graph instead of trusting per-pass claims, but must prove unique matching and all dependencies. Missing, ambiguous, stale, extra, or unsupported effects become unknown. Pin every potentially reachable candidate; pin globally when the unresolved address domain is global. Never fall back to owner/ordinal/label/string search. Unknown native/public pointer domains must not be assumed disjoint from private storage.

Late ZP binding must resolve logical objects to verified aliases/map bytes and replay the actual policy, reservations, profiles, claims and lifecycle. Relocation changes the future alias problem: existing R35 claims and earlier successful tests are not axioms that an unknown pointer cannot reach a future allocation.

## The two generated switch effects

The extra core accesses are `bitFor(index: u8) u16`, not enum inputs. In each policy the actual image contains:

```asm
lda bitFor_index
; all coalesced dispatch/case aliases precede this guard
cmp #9
bcc zeropage_lookup_11_ready
jmp zeropage_lookup_11_default
zeropage_lookup_11_ready:
tay
ldx @w zeropage_lookup_11_hi-0,y
lda @w zeropage_lookup_11_lo-0,y
```

The checker verifies encoded CMP/BCC/JMP/TAY/absolute-Y operands against the actual PRG and VICE labels, exact nine-byte table definitions, unique symbolic references, no extra interior labels, no retained opaque ASM or indirect JMP, and all coalesced aliases at the guard. In the normal compiled control-flow model the only entry to the two reads passes CMP: selectors 0–8 take BCC, TAY gives Y 0–8, and neither load changes Y. Selectors 9–255 take the default and perform no table read. Both one-byte footprints are therefore offsets 0–8 of their own nine-byte arrays. HIGH is read first, then LOW. Table contents yield `1 << index` for 0–8 and zero otherwise.

`prove_switch.py` independently enumerates all 256 selectors in each of three policy images: **768 finite symbolic cases, zero CPU runs**. CMP/branches/TAY do not rely on D or enum validity. The proof is conditioned on normal code/control-flow integrity; corrupted return addresses, external computed entry or self-modifying code are outside it. Bounds do not prove table immutability or eliminate other writes/bulk effects.

A future general certificate must use actual lower/upper dispatch guards, actual biased-base expression and assembled nonwrapping table extent. Word selectors require their real high-byte guards. Neither enum declarations nor switch case membership alone establish a machine index range. `switch_lookup.referencesDispatch` handles particular ASM dispatch labels; it does not replace a whole-program alternate-entry audit.

## Staged implementation and acceptance

1. Finish the owning raw producer with explicit partial coverage and actual byte/evaluation-order tests; prove normal API PRG/labels/map identity. Select retained facts correctly and preserve pre-stride snapshot ownership.
2. Add exact emitter-stride/helper lineage, then pointer reuse/hoist/range certificates. Keep candidates pinned across unmodeled boundaries.
3. Add pass adapters for argument/direct-value/control/DSE changes and ZP logical binding. Independently check actual pre/post buffers; reject stale snapshots, duplicate accesses, swapped P roots, reversed word roles, missing DMA, appended helpers, changed guards and reranked aliases.
4. Combine complete effect-domain coverage with source-root containment, pointer provenance and mutual-clobber induction. Overlapping writes KILL tracked intervals; do not retain constructor-derived bounds after a possible write to their counters/pointer storage.
5. Only then authorize new placement with future-mask disjointness and lifecycle proof. Existing source fact reports with 73 conditional footprints contained, plus these two bounded switch effects, still authorize **zero new allocations** by themselves.

The source-only core refinement includes a 64-byte game root, offsets 58–59 overlapping counter fields, and explicit KILL after those writes. Preserve that conditioning; do not convert it to an unconditional long-lived counter invariant. This report closes the two current switch machine spans and identifies the source-to-final linkage contract. Full alias induction and placement remain separate work.
