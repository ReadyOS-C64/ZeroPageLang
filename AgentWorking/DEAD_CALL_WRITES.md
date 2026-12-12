# R27 private capture stores

Implemented the shared analysis refactor in `dead_call_storage.zig` and the
isolated `dead_call_writes.zig` pass. Main owns all pipeline integration. No
emitter, parser, source grammar, public ABI, root import or pipeline was changed
by this slice. R26's public rewrite API and successful output remain unchanged.

## Shared analysis API and ownership

```zig
pub fn analyze(allocator: std.mem.Allocator, assembly: []const u8) !Plan;
// Plan { lines: [][]const u8, cells: []Cell, family_safe: bool }
// Plan.deinit(allocator)
// Cell {
//   label: []const u8, label_line: usize, word_line: usize,
//   read_mask: u2, reference_count: usize, stores: []Store,
// }
// Store { line: usize, byte_offset: u1 }
```

Plan owns the line/cell arrays and every nested store array. Labels and line
text borrow the original assembly; keep it alive until Plan.deinit. The plan is
reset after deinitialization. Partial construction and every allocator failure
release all arrays. A whole-family decline returns an empty unsafe plan.

The original complete input is analyzed before deleting anything. Cells must
pass the **same R26 functions** for canonical two-byte `.word 0` compiler-scratch
ownership, unique definitions, ordinary RAM, no colocated alias, matching
monotonic domains and no later origin/logical/here remap. All section markers
must be balanced. The corrected full-family reference guard is unchanged:
capture offsets outside 0/1, addresses, data/aliases, indexing, indirect/unknown
uses and escapes through neighboring compiler scratch pin the family. Direct
references through any other canonical label are checked against conservative
per-object extent, not just the containing frame. Case-insensitive reference and
duplicate semantics match pinned 64tass. Global retained ASM still declines.

This is one shared proof, not a copied scanner in the new pass. In particular,
an unsafe use cannot be deleted speculatively to make the subsequent R26 proof
look safe. Cells failing alias/layout/domain/RAM admission are not supplied to
the store selector.

## Byte-level store selection

For each admitted word, bit zero of `read_mask` describes any actual read of the
low byte; bit one describes any read of the high byte, anywhere in the whole
assembly. Known NMOS direct read operations set the corresponding bit. RMW
operations also count as reads. STA/STX/STY supply store facts; no other opcode
can be selected as a write-only instruction.

The new API is:

```zig
pub fn rewrite(allocator: std.mem.Allocator, assembly: []const u8) !Result;
// Result { assembly: []u8, stats: Stats }
// Stats { stores_removed, low_stores_removed, high_stores_removed,
//         bytes_removed: usize }
```

Input is borrowed, output is owned. Each store whose byte's read bit is clear is
removed; stores to a byte read even once are all retained. There is no control
flow or last-store approximation. A read before a particular store still pins
that byte's stores, conservatively. A high-byte reader does not falsely pin an
unread low-byte store: `STA capture; STX capture+1; LDA capture+1` loses only STA,
keeping STX/LDA and the word. RMW/BIT/compare/arithmetic reads have the same byte
protection. All call sites and nested depth/index reuse contribute to this mask.

STA/STX/STY do not change A/X/Y, physical flags or SP. The pass preserves every
producer expression, volatile/ordinary read, RMW, source/formal parameter store,
call, stack operation, branch, label and comment. It does not eliminate source
expressions merely because their final capture store disappeared. Afterward,
the existing R26 rewrite removes a label/word only if no reference remains; a
partially read word remains intact.

`bytes_removed` is the nominal three instruction bytes per resident-RAM store
before ZP relocation. It is not an assembled-image or speed result. Actual ZP
stores may be two bytes, and freed claims, initialization/snapshot ranges,
alignment and branch pages must be measured after integration.

## ABI and integration contract

Only compiler-private pending-call captures are eligible. Source parameters,
locals, returns, public/formal ABI frames and other scratch families are not
capture cells. Parent integration retains module-image and all-placement guards;
ASM and canonical ambiguity keep the old path. Formal word argument values and
copies remain unchanged even when an unobserved temporary low-byte STA is
removed. Pending capture labels are not an external ABI.

The existing valid-source-object/owned-memory contract still applies. This does
not prove arbitrary raw numeric pointers cannot name old private compiler
addresses. Symbolic exposures and object-bound escapes are pinned explicitly;
foreign reliance on unexposed private capture addresses is not a stable ABI.
Do not describe this as a global no-alias guarantee.

Intended integration after accepting the R26 checkpoint:

1. Existing source/call/boolean/CFG optimizers produce the original complete
   assembly used by this analysis.
2. Remove only the selected private capture store lines.
3. Run unchanged R26 storage pruning on that result.
4. Perform source-owned ZP allocation and regenerate claims/lifecycle/maps.

Rerunning CFG or adding producer-expression DCE is a separate change, not hidden
in this slice.

## Verification

`build/zero-page-agent/dead-writes-unit.log` records **32 passing tests**: nine
new substantive groups plus all 23 original R26/storage/instruction tests.
Coverage includes all three store opcodes, full-word and partial-byte selection,
read-before-write retention, every read/RMW opcode, known offsets, neighboring
object/alias escapes, addresses/data/index/indirect/unknown uses, duplicate and
case-variant definitions, layout/global ASM/domain/ownership controls, complete
producer preservation, composition with R26, idempotence and all allocator
failure points. Both shared analysis and output cleanup use the testing
allocator with no leaks.

```sh
../zeropage-tooling/bin/zig test src/codegen/tass64/dead_call_writes.zig \
  --cache-dir build/zero-page-agent/dead-writes-cache \
  --global-cache-dir build/zero-page-agent/global-cache
```

Before refactoring, saved the accepted old R26 module privately. A separate
coherent harness compares old and refactored `rewrite` assembly bytes and both
statistics on 576 frozen R25/R26 assembly files plus 85 adversarial inputs:
**661 exact identities, including 69 nontrivial pruning inputs**. Log:
`build/zero-page-agent/dead-writes-identity.log`. This proves pure rewrite output
identity on those inputs, not an unperformed full compiler/native rerun; final
configured assembly can already contain ZP aliases that conservatively decline.
The original 23 unit inputs still exercise their positive pre-ZP paths.

Independent backend/native work must still prove actual producer ordering,
formal/source state, byte-precise unread-capture handling, AXYP/SP, volatile
reads, maps, reservations and complete entry/normal restoration. If a native
comparison excludes an old unread private byte, identify that exact guarded
byte; do not mask the whole word when its high byte is live, or broad RAM/frames.
No achieved before/after size or performance improvement is claimed here.
