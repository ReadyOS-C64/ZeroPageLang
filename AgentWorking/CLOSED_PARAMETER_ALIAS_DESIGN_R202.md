# R202: readonly parameter coalescing across closed inline CFGs

R201 remains the installed baseline2406a7d7…. This is the next implementation
and proof design, not an accepted saving. Primary nested static285B/1,737,589cy
still stages caller state/index into workload_update's private words.

Reference lesson: pinned Oscar64 revision443e3232275d43e02928c5f39681ccf4186afeb8,
`oscar64/InterCode.cpp`: CollidingMem/AliasingMem uses memory class, object ID and
byte overlap; StoreAliasing invalidates uncertain collisions; FlushCallAliases
retains only independently non-aliased frame objects; forwarding intersections
retain only facts agreed by predecessors. Local checkout is
`../sidetris-compiler-comparison/tools/oscar64`. Use these principles with
ZeroPage's own source, static storage, flags and C64 observer constraints. Do not
import C restricted-pointer assumptions or a generic wider-target ABI.

Requirements:

1. Preserve the existing early arithmetic-leaf alias API/decisions. Add a late
   internal closed-CFG mode, invoked after all inlining and its bounded cleanup, with a
   cheap no-inline-site gate. No language artifact, compiler flag or public ABI change.
2. Prove scalar source effects independently: only local/parameter scalar values,
   arithmetic/conditionals/loops and an acyclic closure of known pure scalar
   functions may qualify. Mutable scalar locals do not inherently imply escape.
   Reject pointer/address/deref, native/builtin/test/ASM/heap/module/array or
   unknown effects. Use typed frame bindings; do not accept a global read merely
   because its spelling resembles a local. Source purity alone is insufficient.
3. Require one balanced inline site in a single physical caller and validate
   nested logical contexts separately. Explicit/public/configured/module/DLL/
   placement/frame roots remain protected. Every effective frame is static.
4. Bind the actual complete STA/STX snapshot and its canonical A/X producers.
   Ordinary typed caller/formal words must be disjoint, individually allocated,
   unescaped and unpromoted. Keep all producers, flags and CPU state. Whole-word
   aliasing needs both bytes equal. A low-byte alias is allowed only if a global
   actual-reference proof excludes every high read; the complete formal high
   publication remains from actual X, even when caller/formal highs differ.
5. Check all actual formal references globally, including numeric/symbolic aliases,
   address uses, indexed and indirect ranges. Only initial snapshot writes and
   certified readonly direct body reads may touch the formal. Unknown access
   remains a barrier; do not infer a private numeric address from a label alone.
6. The publication-to-end window must have a closed direct CFG. Branches/jumps
   and labels may be internal; reject external entries, address-taken interior
   labels, exits, calls, extra returns, SP/mode operations and unknown source
   events. Initial straight-line snapshot dominates every admitted path. Require
   all caller/formal overlapping writes absent across the whole window, so the
   same equality holds on every branch/backedge without an optimistic join.
7. New closed mode admits no hardware temporary in that window. Keep early
   balanced PHA/PLA behavior separate. Every physical operation outside the
   selected two stores stays; exact physical call/root CPU and all hardware
   events remain. No register or hardware-lifetime mask is introduced.
8. Keep existing alias/elided-parameter publication schema. Retain complete
   source formal words and logical entry/return snapshots. Bind original actual
   memory reads and new caller-byte reads to the same typed logical formal.
   Shadows cannot supply CPU values. Reclaimed allocation needs explicit
   allocated/virtual masks and exact compiler/assembler section/label geometry.
9. Reject interacting candidates that borrow a reclaimed formal. Preserve widths,
   source inventories and roots; report code vs working RAM vs ZP vs stack
   separately. Do not claim an unused HIGH byte merely because its read vanished.
10. Measure an unshipped full-output probe first across all20 current calling
    profiles and the affected corpus. Add positive/negative tests before/with
    production integration. Independent source/purity/CFG/stability certificates
    and runtime corruption controls precede acceptance. Preserve raw current
    baselines and show regressions/page effects rather than hiding them.
11. Full relevant Zig/host/section checks and focused VICE remain batch gates.
    Keep both parameter conventions in measurements, full source words, count0,
    overflow, repeated calls, partial high aliases, clobber/escape and root cases.
12. Keep the full goal: branch/nested coalescing is a step toward wider memory
    coalescing and carried affine state. Unsupported cases remain optimizer
    declines, not silent language acceptance or permanent exclusions. Main
    thread only; preserve first-class source refactor and dirty migration tree.

Alias graph clarification from actual nested output: an existing mix.salt alias
has logical actual=update.input. Reclaiming update.input creates a chain to
run.i. Preserve that typed logical edge and each complete formal publication;
do not silently treat actual as an always-physical label or substitute the
root's unread high byte. Resolve each actual read through the acyclic graph,
intersecting per-edge allowed byte masks, and bind it to its actual physical
root. Existing consumers of these comments are proof tooling; production
machine code already names real root bytes after the new global rewrite.

The graph remains acyclic by construction: a new source is an individually
allocated typed word, old alias formals are unallocated, and interacting new
candidates still reject. Nevertheless, independent certification must check
cycles, typed widths/owners, every publication and read path. A retained edge
may have a virtual source after this increment. Full logical word values are
separate from which physical bytes a path may read. No allocation/width claim
may rely on missing high reads alone.

The full probe changes four calling profiles but no corpus PRG/assembly. The
final mode runs after all inlining, so it can also cover a previously early
inlined mutable helper. It skips images with no inline marker and checks a
physical inline site before planning source purity; do not repeat the pipeline.
Final production emissions must match the measured prototype on every artifact
before transferring prototype host measurements to the installed compiler.
