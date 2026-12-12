# Argument-store motion versus scalar placement: R33 proof proposal

Read-only production review. The R32 scalar classifier remains frozen at
`024e1a71d296d2fe2c405e48ce15c48102a55ac1d289dd7bfab451be234f827d`.
No compiler, allocator, parser, pipeline or public API was changed for this work.
Private counterfactual source/driver/assembly/native evidence lives under
`build/argument-layout-proof-agent/`.

The retained `layout_observer` barrier is necessary for parameter relocation.
The same barrier appears unnecessarily broad for argument-store motion **when
an independent complete machine proof succeeds**. No valid actual-emitter
counterexample to this narrower conclusion was found. This is permission to
prepare a separately proved consumer, not permission to reinterpret
`Decision.eligible()` or to undo the placement safety repair.

## What the existing consumer actually proves

`call_argument_rewrite.rewrite` runs on retained, unoptimized emitter assembly,
before the old optimizer, zero-page placement and later data pruning. It gets
actual typed/static/private parameter decisions from
`zero_page_allocation.parameterDecisions`. It rejects modules and any explicit
placement; existing scalar decisions also reject exports, configured ABI roots,
entry parameters, stack policy, recursive owners, unknown calls, retained opaque
ASM, unsupported types and invalid/aliased/indexed/escaping storage.

For each selected argument the producer emitted a literal-width capture and
copy marker. `shape` requires the exact one/two-byte STA[/STX] capture and
LDA/STA copy chunks. `suffixSafe` resolves the entire destination and capture,
requires them disjoint, and scans from after the capture through call-end:

- Calls, jumps, branches, unknown syntax and effect barriers decline.
- Every memory effect must be direct canonical RAM, or a hardware-stack effect.
  Numeric, indirect and indexed reads/writes decline even if their pointer was
  computed from an unrelated base. This differs materially from same-label-only
  relocation proof.
- Each canonical byte read/write/RMW must be disjoint from **both** the complete
  destination and the discarded capture. Root/field aliases and signed offsets
  inside a frame resolve to byte identity. An out-of-frame reference is unknown,
  not assumed disjoint; separately originated domains are not disjoint.
- The selected argument's own exact old copy is skipped in that scan. A later
  physical copy must retain the last old A/NZ result, or the final-word case
  explicitly reloads destination high at the old copy position.

The transformation does not relocate a formal cell. Its early STA/STX changes
only the time of a RAM write; those instructions preserve A/X/Y/P/SP. The scan
proves no later argument evaluation can observe or overwrite that destination
before the old copy. A source expression may compute an integer address or
carry a pointer value without dereferencing it; computation alone cannot
observe the early store. Dereferencing that value in the suffix fails the
machine proof. Dereferences/calls in the first expression occur completely
before the selected capture and remain in place.

Old capture contents are compiler-private staging, not a formal/source object
ABI. Native proof therefore compares every source frame and masks only the
precisely removed private capture bytes. This is not a blanket no-alias claim:
all intervening reads/writes to those capture bytes must still fail the proof.
No pointer-to-int or private code/data address is promised to retain a numeric
value across compiler versions or code-size/layout changes.

## Why the consumer needs its own complete proof boundary

### Validate the entire scalar copy phase

The existing pass permits labels/comments and hardware-stack instructions in
`suffixSafe`. During later argument evaluation this is fine: old capture STA/STX
and new destination STA/STX leave all registers/flags/stack unchanged. During the
copy phase it is insufficient. Removing an earlier LDA/STA pair changes
intermediate A/NZ until a retained later copy overwrites them.

The actual emitter's `emitCall` emits a contiguous scalar copy phase: only
copy markers plus exact LDA/STA chunks, then the matching end marker and JSR.
It never emits PHP/PHA, source expressions, labels or other instructions between
these chunks. Annotating is already disabled for aggregate/optional copies,
modules, placements and stack callers. This grammar should become an explicit
validator rather than an undocumented assumption.

A private adversarial probe inserts `PHP; PLA; STA private_observation` between
actual emitter chunks. All current typed/shape/suffix memory guards still pass,
and the normal current API selects the argument. Native execution stores 160
before versus 32 after, while final AXYP/SP is equal. This is **forged assembly,
not supported source output**, and does not refute the actual-emitter proof. It
shows precisely why a future API may not expose generic eligibility as rewrite
authorization. The required full-copy-phase validator rejects it.
Evidence: `forged-phase-proof.json`, `src/forged-copy-phase.asm`,
`forged-after.asm`, `prove_forged_phase.py`.

Require per call:

1. Unique begin/end, one store and one copy per index, complete contiguous
   indices, matching count/callee/width/target/temp, and correct ordering.
2. After the first copy marker, allow only byte-free ordinary comments and the
   exact scalar copy chunks through end. Reject labels, stack/register/control
   operations, directives, malformed/duplicate markers and extra text.
3. Require the next real instruction to be the exact direct JSR to the verified
   AST callee. Unknown, offset, numeric, indirect or mismatched calls decline.
4. Validate capture/copy labels against the actual typed decisions and canonical
   model; do not trust a comment to manufacture an owned scalar object.

Nested calls before a selected capture remain valid. A nested call in its suffix
is a barrier. Separate site/depth temporary names and the complete destination+
capture disjointness proof must remain mandatory; no argument substitution,
expression reordering or frame overlay is proposed.

### Require visible RAM for the capture as well as destination

The current `suffixSafe` explicitly proves destination visibility below $A000 or
within $C000–$CFFF. Its temporary uses generic `Model.resolve`, whose
`ordinary_ram` also admits RAM under BASIC/KERNAL ROM. Old LDA-temp reads must
be ordinary visible RAM before replacing them with the original A/X values.
Require full-width visible-frame bounds for **both** objects, with no guessed
bank state.

The private `shadow-capture.asm` uses one monotonic origin domain, target frame
ending $9E30, numeric 512-byte filler, and capture frame ending $A034. Both resolve
and the current pass selects, even though the capture's visible-read proof is
missing. This is an admitted pure-API shape, not yet a demonstrated valid whole
source/ROM execution. A new origin would already fail disjointness and was not
used to manufacture the example.

Boundary controls establish exact end semantics: a frame ending at $A000 is
still below BASIC ROM; one ending $A001 must fail the new visibility proof.
A frame ending at $D000 is within the $C000 RAM region; one ending $D001 is
already rejected by the current ordinary-RAM model. KERNAL-shadow destinations
are already declined. Evidence: `boundary-results.jsonl`, `src/shadow-capture.asm`,
`src/{basic_edge_ok,basic_edge_shadow,io_edge_ok,io_edge_bad,kernal_shadow}.asm`.

### Source spelling and external observers

The model is case-sensitive while 64tass symbols can be case-insensitive. Real
emitter definitions/uses preserve exactly the same spelling. A case-changed
unknown reference fails resolution; source ASM is already excluded. Do not
extend this proof to arbitrary hand-authored assembly, case-folded collisions,
forged section comments or aliases without validating real unique identities.
No change to global symbol semantics is proposed here.

Stack storage is below $0200 and cannot alias resolved application frames.
Stack pushes/pops in later evaluation retain exact effects because capture
replacement itself changes no register/flag; the strict copy-phase validator
forbids using this rationale across removed copies. Source/module/IRQ native
observation of private call staging is not part of its ABI. This proof does not
invent arbitrary asynchronous no-alias guarantees for source objects or external
handlers, nor broaden any existing interrupt or zero-page ownership contract.

## Actual private replay and native evidence

The pure driver uses the real import-aware CLI loader, validates full emitter
output, emits only retained functions, and invokes the current call pass. It
also invokes a private copy of that pass whose only eligibility exception is
`eligible OR layout_observer`. The copy retains byte-free proof comments for
native extraction. It does not alter the scalar classifier or allocate zero
page. Exposing the private loader/deinitializer to the driver changes visibility
only; this is not a new compiler CLI or a production build.

| Scope | Measured result |
| --- | ---: |
| Tainted corpus programs with old selections | 19 |
| R32 selections in those programs | 0 |
| Counterfactual recovered selections | 104 |
| Of those, final-word cases | 33 |
| Total corpus plus targeted/control sources | 40 |
| Total selections covered | 118 |
| Distinct actual selected call regions | 88 |
| Paired native calls, all 64 physical flags × 8 A/X edge pairs | 45,056 |
| D-set paired calls | 22,528 |
| CPU/source-memory mismatches | 0 |

The independent checker verifies all actual emitted scalar copy phases, not
only selected chunks. The native generator starts each region at its **earliest**
selected capture; starting at a later selected capture would incorrectly omit
an earlier moved destination store. It executes the actual remaining argument
and copy instructions through call-end with fixed code/data origins. It compares
exact A/X/Y/P/SP, all zero page, all page one, and every emitted frame byte except
the explicit removed capture bytes. It does not mask source/formal storage.
The original 32-source stage buffers (96 files) stayed byte-identical when eight
additional targeted cases were added.

Additional targeted results:

- An unrelated retained observer allows the private proof to recover one early
  word transfer.
- A later address-only `intFromPtr` expression permits two transfers, including
  a final word. The same expression is not treated as a dereference.
- A later pointer read, volatile read or call retains staging (zero selections).
- A first volatile word read stays before capture; its subsequent ordinary
  suffix permits one transfer. No device read is removed or moved by this pass.
- Direct formal address escape remains excluded.
- A later word arithmetic expression is executed in place; two transfers pass,
  including full D-set native equivalence for the actual instruction suffix.
- Existing exported/module/stack/ASM controls keep their existing reasons/path.

Key evidence: `inputs.json`, `results.jsonl`, `copy-phase-proof.json`,
`native-inputs.json`, `native-proof.json`, `native.log`, and
`frozen-provenance.json`. This is a local proof of machine-state/effect motion,
not a complete post-optimizer/post-relocation PRG proof, a VICE ROM test, or a
measured production size/cycle gain. The old R32 size/performance regressions
must remain recorded until a separately integrated round is measured.

## Narrow implementation partition after approval

Keep `classifyParameters`, `Decision.eligible`, maps and placement allocation
unchanged. Do not add a generic "ignore layout observer" mode to that API.

Inside the argument pass only, an initial private predicate may admit
`.eligible` or `.layout_observer` to **attempt** proof. It does not authorize an
edit. Feed actual decisions and the AST callee into an owning/borrowed
`ValidatedScalarCall` carrying verified marker identities and the complete copy
phase. A second `proveArgumentTransfer` consumes that token plus the real model,
requires both visible-RAM extents and the unchanged full suffix proof, and
returns a local proof token used only by this rewrite. Every other reason fails
before the attempt. A standalone `classifyArgumentDestinations` API is unnecessary
and easier to misuse; if exposed later, its output must still be "candidate for
machine proof", never scalar-placement eligibility.

The implementation worker should own only the call rewrite/proof helper and
pure tests. An independent backend worker should test actual parser/emitter
stages, malformed copy metadata and scope gates; independent native QA should
retain the existing corpus/observer/alias cases and test complete final PRGs.
Parent owns pipeline composition, maps unchanged proof, frozen same-source
before pin, full host/corpus reports and any targeted ROM gate. No locals or
pointer-provenance expansion belongs in this increment.
