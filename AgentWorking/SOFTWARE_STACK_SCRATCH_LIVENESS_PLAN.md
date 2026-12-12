# Size software-stack math scratch from selected operations

The next optimizer step is to stop reserving two math scratch bytes whenever
an AST contains arithmetic. R138 selects direct byte operands; R139 eliminates
math scratch for word literals with zero low bytes. Other direct word operations
need only one low-result byte. General staged word arithmetic still needs two.
This is a compiler allocation decision, without new source flags or configuration.
Application-owned `memory` regions and explicit zero-page pairs remain the inputs.

The R140 assembled prototypes expose the target-memory opportunity:

| Program | Greatest live SP above base, before → after | PRG / cycles |
| --- | ---: | --- |
| Stack main loop | 5 → 3 bytes | unchanged |
| Recursive border demo | 38 → 28 bytes | unchanged |

Both produce the same border value, restored pointers and hardware-stack depth.
They remove the unused two-byte math tail from the loop's main frame and from
each recursive callee frame respectively. These are prospective frame-usage
reductions; the configured 1,024-byte application reservations remain unchanged.
The recursive program could use a smaller reservation after the compiler proves
and consistently selects the new layout. The full output and hashes are in
`build/opt-after/round140/unused-math/verification.json` and the durable R140
next-prototype report.

## Implementation design

1. Share direct byte and word operand selection between `frame_layout.zig` and
   the emitter. A selector describes a literal or stable scalar frame slot,
   numeric width and extent; it emits no code. Keep the existing private-stack
   and movable-image observer checks as authorization. Do not maintain a
   separate approximation of the emitter's choices in the planner.
2. After collecting user and hidden slots, inspect supported statements with
   the same expected types and condition contexts used by emission. Select a
   math scratch requirement of zero, one or two bytes and take the maximum
   over all retained operations. Append scratch in its existing order so that
   argument staging and other categories stay deterministic. Unknown and
   externally observable cases retain the existing two-byte layout.
3. Keep the selected layout shared by validation, caller reservations, argument
   copies, callee bodies, cleanup and metadata. Guard IDs and source labels
   remain stable. A private frame size may change, but no bridge may reserve
   an old size while its callee uses the new offsets.
4. Measure PRG size, cycles, greatest live SP and bytes actually written as
   distinct quantities. Preserve the user-declared region capacity. Use the
   three matched static/stack workloads in every saved comparison.

## Required operation distinctions and verification

- Direct byte add/sub: zero scratch. General byte add/sub and boolean-value
  comparison: one byte, including when a nested expression needs staging.
- Word page-literal add/sub: zero scratch. Other selected direct word operands:
  one low-result byte. General/computed word operands: two bytes.
- Direct condition comparisons can need no math scratch while the same
  comparison materialized as a boolean value can still need one. Match the
  emitter's condition selector rather than deleting all comparison scratch.
- Propagate explicit declaration/assignment widths, cast targets, actual return
  expression widths and callee parameter types into nested expression and call
  argument checks. Inference alone is insufficient: a byte-looking expression
  can be evaluated as a word in a typed context.
- Keep unsupported expressions rejected. A planned zero-scratch function must
  not become accidentally accepted because its former scratch request vanished.
- Verify one-byte and two-byte uses together, nested calls and computed RHS,
  signed and unsigned arithmetic, page crossings, recursion, exact fits and
  true overflow. Include raw stack/ZP/resident observers and module/DLL controls.
- Preserve the old reservation label sequence even for any case where an
  otherwise nonempty initial frame becomes empty. Audit that boundary explicitly.

The R140 return-forwarding pass leaves all frame reservations intact. Its gains
must be recorded before this allocation change so size and memory effects can
be attributed independently.
