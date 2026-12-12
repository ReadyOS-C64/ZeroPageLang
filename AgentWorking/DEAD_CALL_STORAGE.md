# R26 dead compiler call-staging words

Pure slice only: `src/codegen/tass64/dead_call_storage.zig`. Main owns any later
pipeline integration after the R25 checkpoint; this slice changes no emitter,
parser, public syntax, ABI or integration ordering.

```zig
pub fn rewrite(allocator: std.mem.Allocator, assembly: []const u8) !Result;
// Result { assembly: []u8, stats: Stats }
// Stats { slots_pruned: usize, bytes_pruned: usize }
```

Input assembly is borrowed; output is owned and must be freed. A declined or
no-match input returns an exact owned copy. No native speed improvement or
assembled PRG-size change is claimed by this pure-module test result.

## Admission and retention

Only standalone canonical lowercase `zeropage_call_arg_[digits]:` definitions
followed by exact `.word 0` are eligible, inside actual compiler-owned scratch
sections. Comments/blank lines may intervene and remain in place. The complete
assembly must have balanced, nonnested section markers with matching owner/kind;
malformed sections cause whole-pass decline. Empty sections remain balanced.

The actual shared `storage_model.Model` must resolve the complete two-byte cell
to valid ordinary RAM owned by `compiler:scratch`. This rejects unknown/nonword
layouts, conditional storage, unproved origins, I/O storage and directive changes
inside its section. A canonical co-located label at the same frame/offset pins
the slot. Thus aliases before or after the call-argument label cannot be stranded
when one name is removed.

Every other nonempty canonical storage frame must share the candidate's
monotonic origin domain. An explicit origin, `.logical` or `.here` after the
candidate's scratch-section start also pins it, including a remap in code-only
content with no later storage frame. This prevents pruning from hiding an
overlapping-origin/placement error. The normal BASIC-stub/entry preamble before
owned frames is permitted. Requiring every other frame to prove readable RAM
would unnecessarily pin unrelated string/rodata layouts; domain agreement does
not make that unrelated read-validity claim.

Exactly one label definition must exist across the **whole assembly**, and no
noncomment symbolic use may remain. Uses include reads, writes, direct offsets,
indexing, indirect operands, address extraction, data words, assembler aliases,
unknown forms and conservatively quoted text. Similar identifier substrings
such as `zeropage_call_arg_0_extra` do not reference slot zero. Whole-line debug
comments do not keep storage; inline comment tokens conservatively may do so.

Zero uses of one slot's spelling are insufficient: another slot or an alias
can access its bytes. Before selecting any removal, a whole-family guard
requires every capture-family reference to be a recognized byte-memory
instruction with direct offset 0 or 1 into an actual canonical two-byte capture.
An out-of-cell/negative offset, address extraction, indexing, indirect/data/alias
or unknown capture use pins the entire family. Compiler-scratch neighbor
addresses/indexing/indirect/unknown uses also pin the family. Duplicate capture
definitions pin it globally.

For direct accesses through **any** other canonical storage label, including
source-frame labels, the referenced byte must be inside that label's inferred
object extent. The frame bound alone is insufficient: `other_scratch+2` can
otherwise reach the next capture while remaining inside one larger scratch
frame. Extents stop at the next distinct canonical label offset or frame end;
co-located aliases share the same conservative extent. Aggregate roots may
therefore pin extra cases rather than claim a wider unproved range. Tests cover
capture zero `+2`, capture one `-1`, noncapture scratch `+2`, a co-located
noncapture alias, and a source-frame neighbor reaching capture storage.

Reference and duplicate-definition checks are ASCII case-insensitive. The pinned
64tass 1.60.3243 manual (`README` lines 871–872) specifies case-insensitive symbol
matching unless `-C` is supplied, and the current compiler invocation does not
supply it. A case-variant operand or definition must therefore pin the same cell.
Candidates still require the exact compiler-generated lowercase family spelling.

Any retained inline-ASM marker disables the entire pass. Integration must retain
the normal module/placement guards: comments carrying relocation or external
contract metadata are not ordinary unused-source evidence. No source/function,
public/module/static-frame cell, other compiler scratch family, nonzero word,
byte-pair equivalent, multiword directive, equate or address alias is removed.
Duplicate definitions and unsupported layouts are retained rather than repaired
into an apparently valid program.

## Mutation and size accounting

Only the accepted label line and its exact `.word 0` line are removed. Every
other label, instruction, data directive, comment and section marker retains its
original spelling/order. There are no source/helper counter changes and no
renumbering of surviving call slots: gaps are allowed.

`bytes_pruned` is two logical resident-storage bytes per accepted slot. Net PRG
size, alignment and branch-page effects require actual assembly and paired
measurements after integration. Before ZP allocation, dead capture words have
no remaining generated reference; unused cells must not receive claims or
lifecycle initialization merely because the old maximum temp count emitted them.

## Tests and proof boundaries

Ten substantive unit groups plus thirteen imported storage/instruction-model
tests pass (23 total), including allocator-failure cleanup:

- family gaps, all-family removal, preservation of another cell and balanced
  empty-section metadata;
- live/offset/index/indirect/address/data/unknown/quoted uses, including mixed
  case and case-variant duplicate definitions;
- colocated aliases, duplicate definitions inside/outside scratch, nonzero,
  nonword, multiword, unknown directives and remapped section layouts;
- cross-cell capture accesses and escaping/indexed/indirect/address/data uses of
  a neighboring capture or scratch alias; ordinary in-cell high-byte references
  still permit an unrelated dead slot to be pruned;
- source/function/module/other-family exclusion and global ASM decline;
- malformed/unbalanced markers, unknown and I/O origins;
- cross-origin overlapping frames and code-only origin/logical/here remaps;
- exact comment retention, idempotence and logical slot/byte counts;
- all allocation failure points, releasing partial candidate arrays, canonical
  model storage and output. Allocating-writer WriteFailed is normalized to
  OutOfMemory only in the fault-injection adapter.

```sh
../zeropage-tooling/bin/zig test src/codegen/tass64/dead_call_storage.zig \
  --cache-dir build/zero-page-agent/dead-storage-cache \
  --global-cache-dir build/zero-page-agent/global-cache
```

Log: `build/zero-page-agent/dead-storage-unit.log`. Integration still needs
same-source R25/R26 artifact comparison, no-match/ABI/control cases, balanced map
sections and exact named source-object state/pointer identity under Peddle. Do
not normalize broad RAM or infer a global pointer no-alias guarantee from an
unused compiler label. Report actual size/alignment effects and all slower
cases before accepting the optimization round.

The storage being pruned is compiler-private capture storage, not a public
source object or foreign ABI. Ordinary source-object pointers/indexes retain
their existing valid-object/owned-memory contract; this pass does **not** prove
that arbitrary numeric pointers cannot name compiler memory. Raw pointers to
old physical private-capture addresses, out-of-object accesses or foreign code
depending on private compiler labels are outside the stable scratch ABI. Any
symbolic exposure of captures/neighboring compiler scratch is conservatively
pinned as described above. If future language/FFI rules expose those private
addresses, pruning must acquire the corresponding explicit ownership proof or
be disabled. This boundary must not be hidden by broad RAM normalization.

## Durable guidance

Treat 64tass symbol case rules as part of reference/uniqueness proofs, even when
the current emitter spells every private label consistently. User ASM is not
the only possible source of aliases or duplicate spellings. Keep the pinned
assembler invocation and manual in agreement before changing that assumption.
Likewise, a valid cell in one storage-model frame is not proof against another
explicit origin: use monotonic domains and detect remaps outside storage too.
Do not infer arbitrary physical no-alias facts from label names alone.
