# R22 static scalar call staging review

Scope: read-only review of the existing static-call emitter, canonical storage
model, typed private-parameter classifier and proposed argument planner. No
backend edits or execution proof are claimed by this note.

## First safe increment

Keep the current evaluation order and staging-depth/temp-name allocation. For a
typed private static callee whose parameters are all supported scalar cells,
replace an earlier argument's `STA temp` / optional `STX temp+1` with the same
stores to its actual parameter cell, then remove that argument's later copy.
Leave the final physical argument staged and retain its complete original copy.
Do not introduce a reload from the destination as part of this increment.

The final copy is required for machine-state parity, not just argument values.
A word copy leaves A equal to the high byte and NZ describing that byte. X/Y and
the other physical flags come from expression evaluation. Early STA/STX preserve
all of them, and the untouched final copy restores the original A/NZ tail. A
single-argument call deliberately gets no win in this mode.

## Required guards

1. Reuse the private scalar owner/type/graph restrictions: no exported or entry
   target, configured ABI root, placement, nonstatic/module frame, recursive SCC
   member, unresolved call boundary or retained opaque-assembly observer.
   Supplying no facts to `classifyParameters` is insufficient: its missing-frame
   result precedes the source `&parameter` test. Use exact declared scalar facts
   for that source check, then separately prove actual storage.
2. Require every callee argument to be scalar. Struct/union/optional arguments
   are currently skipped in the first phase and evaluated/copied in the second.
   Mixing those deferred effects into a scalar-only reorder is unsound unless
   their real evaluation order is separately modeled.
3. For each early destination, every later argument expression must have fully
   classified effects. Every named read/write range must be canonical ordinary
   RAM and disjoint from that destination. Reject unknown/numeric/indirect
   pointers, volatile/MMIO reads, unbounded indexed reads and unmodeled effects.
   The current expression can be arbitrary: it finishes before its own early
   store. Any later user/helper JSR is a barrier unless its complete transitive
   effects have been proved. Thus a helper in the first expression can still
   qualify, but it prevents earlier expressions from being committed across it.
4. Resolve storage after all source frames have been emitted, including a callee
   defined after its caller. Check actual cell widths, unique definitions and
   canonical interval disjointness; distinct names alone do not exclude aliases.
   Target parameters, temp slots and any other rewritten destinations must be
   disjoint. Unknown logical/origin domains must fail closed.
5. Match actual marked store/copy instructions at the chosen rewrite point,
   including the surviving final copy tail. If earlier optimizers run first, a
   marker does not prove they retained the same loads or flags.
   Changed/incomplete regions fall back intact.
   Nested calls require independent call IDs and properly nested matching, or
   parent-call fallback. A temp index by itself is not a call identity.
6. Perform canonical old-layout proofs before ZP alias relocation. Source-owned
   zero-page ranges require explicit reservation for literal/foreign bytes, but
   that contract is not a substitute for proving a suffix pointer disjoint.
   Do not rerun the old resident-RAM proof after cells become ZP aliases.

## Why avoid destination reload initially

The original final loads read compiler staging RAM. Replacing them with loads
from a callee parameter would add reads at a different physical address. RAM
under BASIC/KERNAL, mapping changes and forced addressing need a real visibility
proof, beyond a convenient frame name. Keeping the original final staging/copy
avoids this new read and preserves the exact CPU tail without new ABI rules.

## Targeted verification

- Two and three arguments with byte/word mixtures; final bytes 0/negative and
  word low/high deliberately different. Compare exact A/X/Y/P/SP at callee entry
  and return across all physical flag combinations, with separate binary-source
  and ambient-decimal machine-proof scopes.
- Known nonleaf/helper call in first expression, versus a later call that reads
  or writes an earlier destination. The latter must retain staging. Include
  nested calls with reused temp indexes at different depths.
- Later pointer reads/writes aliasing each byte of an earlier word, raw numeric
  references, volatile hardware reads and indexed accesses. Conservative
  fallback must preserve both evaluation order and read count.
- Caller defined before/after callee, colocated/duplicate labels, owner/width
  mismatch, split word definitions, fixed/banked placements, distinct origin
  domains and synthetic malformed marker/copy shapes.
- Aggregate/optional target, public/configured/static-stack/module boundaries,
  source &slot escape, retained assembly and recursive SCC. Ordinary typed
  nonleaf calls must remain eligible when their suffix is proved safe.
- `.off`, `.scratch` and `.scalars` applications, actual entry/normal restoration,
  reserved literal low bytes, unchanged independent controls and source-object
  pointer identity. Eliminated private scratch contents are not a public ABI;
  any normalization must identify those exact compiler cells rather than mask
  whole frames or application memory.

No supported-source miscompile was identified in the conservative stage-last
design itself. The highest-risk integration failures are treating syntax-only
effect summaries as physical disjointness, overlooking deferred aggregate
evaluation, or assuming the final copy survived previous optimization unchanged.

## Concrete initial implementation review

Reviewed `call_argument_rewrite.zig`, the current emitter's three per-argument
markers plus begin/end markers, `allocation.parameterDecisions` and the actual
pipeline integration. The implementation runs on complete unoptimized emitted
assembly, after reachability selection and **before** existing optimizer passes
and ZP relocation. This satisfies the instruction-shape concern above by proving
and rewriting the original store/copy chunks; subsequent optimizers see the
resulting ordinary assembly and apply their existing guards.

The emitter permits markers only for all-scalar static calls with multiple
arguments; it leaves temp allocation/depth unchanged and uses an independent
call-site counter. The rewrite checks actual scalar frame facts through the
shared classifier, conservatively disables placements/modules, requires visible
RAM destinations below `$a000` or within `$c000-$cfff`, rejects suffix calls,
branches, unknown syntax, indirect/indexed/literal memory accesses and resolves
all remaining direct memory ranges canonically. Keeping a later copy means the
final argument is never selected. Independent selections are compatible because
each original suffix includes the other argument stores/copies and must prove
them disjoint from its destination. Nested IDs are matched independently; a
nested call in a later argument introduces the JSR barrier for the outer earlier
argument, while its own internal call can still be optimized.

One proof gap was reported to main: removing the staging store also requires
that no other suffix instruction consumes that temp's old value. The first
`suffixSafe` version checks disjointness from the **destination**, so an extra
direct `LDA temp` outside the matched copy can pass even though the rewrite
removes its defining store. The current emitter does not appear to generate
such an extra use without a suffix call (already rejected), so this was not a
demonstrated supported-source regression. Main fixed the gap immediately:
`suffixSafe` now resolves the full temp cell, requires temp/destination interval
disjointness, and rejects every other suffix memory operation overlapping either
range. Adversarial cases include `LDA tmp`, `LDA tmp+1` and `STA tmp`.

Re-read the corrected guard and new emitter-backed tests. They verify an early
word/final byte call, an arbitrary first-expression call, unchanged fallback for
a later call, exported/address-exposed cells and visible BASIC-ROM placement,
plus all-allocation-failure cleanup. Their assertions correctly distinguish
capturing a low/high word directly from the required final byte copy. They are
generation/ownership checks, not substitutes for exact native CPU-state,
left-to-right pointer-alias and nested-call equivalence proofs. No remaining
concrete correctness defect was found in the reviewed initial implementation.
