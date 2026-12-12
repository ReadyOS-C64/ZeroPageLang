# R25 final-word argument review

2026-11-10. Read-only review of the main-thread implementation. No concrete
scheduling, aliasing, decimal-mode or register-state defect found under the
existing typed private-cell and machine-proof contracts. This review is not
a substitute for the parent thread's native/corpus performance verification.

Reviewed `call_argument_rewrite.zig` SHA-256:
`72917a29e95e7f8fa91b9c6208007d90076b10a7a08f7fdf729d99ac76ef6166`.
The structural points below identify the reviewed implementation even if a
later comment-only change updates that hash.

## Actual selection and CPU state

The emitter now annotates eligible scalar calls with arity greater than zero.
It retains module/placement/software-stack and all-scalar-formal restrictions;
the source/helper label counters are unchanged. Actual shared parameter
decisions still provide private ownership, type/width, graph and escape guards.

The rewrite matches complete pre-optimizer capture/copy instruction chunks,
pairing id/index/temp/target/width. A nonfinal argument follows the existing
selection. A final argument qualifies only at width two. `Replacement.capture`
changes the capture to target STA/STX. `Replacement.reload_high` replaces the
first instruction of the old final copy with `LDA target+1`; the other three
copy instructions are removed. The high reload remains after any retained
earlier argument copies, including the tested case where an indirect final
expression prevents direct capture of the first byte argument.

At the old copy boundary, the new load reproduces old A and N/Z from the same
high byte. Stores have not changed X/Y/C/V/I/D/SP. The argument expression's
complete AX value is stored with unchanged byte order. These particular
instructions have no decimal arithmetic, so the reasoning includes D set.
Final-byte staging is unchanged. Private scratch contents may differ only
where the existing suffix proof has established that the capture is unused.

## Storage and suffix proof

`suffixSafe` resolves both full target and full temporary and proves their
canonical intervals disjoint. The full target frame must be visible RAM:
upper <= `$a000`, or lower >= `$c000` with upper <= `$d000`. This is stronger
than the storage model's `ordinary_ram` category, which alone admits RAM under
ROM. The new reread is therefore not justified merely by a successful store.

The suffix checks both target and removed temp through the matched call end,
skipping only the exact own-copy chunk. Calls, branch/control barriers, unknown
syntax, numeric/indirect/indexed effects and unresolved memory remain rejected.
Other direct scalar copies must be disjoint from both cells. Hardware stack
operations cannot alias the proved ordinary static frame. Raw input still
contains all original later copy writes, so joint selection does not hide
interference between target cells. Opaque source ASM disables the real typed
eligibility proof, rather than being trusted to respect internal comments.

Proof/rewrite remains before other optimizer passes and ZP relocation. The
review does not authorize reusing pre-relocation facts against a later alias
layout or relaxing foreign/IRQ ownership of compiler-private static frames.

## Tests and fixture preservation

The nine `last_word_argument_backend_tests.zig` tests now pass against actual
production parser/emitter/rewrite/pipeline. They require removal of the old
capture/copy, an actual early STA/STX target pair, and exactly one high reload
immediately before the user JSR. Cases cover u16/i16/usize/pointer values,
earlier nested calls, an enum first formal, final pointer reads, retained
earlier copies, last-byte preservation, public/escaped/recursive cells, ROM,
stack callers/callees, modules, placements and source ASM.

The shared `zero_page_backend_tests.zig` workload now ends with a byte argument
(`work(a:u16,b:u8)`, RHS 7). This deliberately keeps referenced arg-1 scratch
for allocation, capacity, lifecycle and corrupt-map tests. All twelve existing
tests still pass. The new fully direct word test passes and proves there is no
call-argument scratch claim or lifecycle/snapshot shim when no other borrowed
ZP state is needed; map JSON reports zero restored bytes and no entry lifecycle.
An unreferenced resident scratch definition is permitted until a separate
definition-pruning pass. Synthetic map labels now include a lifecycle entry
only when the assembly actually emits that entry.

Private coherent-source log:
`build/call-argument-agent/last-word-reviewed/unit.log`: **23/23 pass**, comprising
the import runner plus these 22 backend tests. No compiler installation or
shared output was changed by the review.

The first parent full-unit run had one stale global count in the earlier
pointer-reuse backend test: the new caller high reload legitimately adds a
second `LDA read_pair+1` outside the callee. Reported to main for a section-scoped
assertion; no edit to that separately owned test file was made here. Full
acceptance and measured native/corpus deltas remain the parent's responsibility.
