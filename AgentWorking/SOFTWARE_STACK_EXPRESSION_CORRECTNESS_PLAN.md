# Repair stack expression widths and nested staging

Implemented and verified in R144. See
`SOFTWARE_STACK_EXPRESSION_CORRECTNESS.md`. The next optimizer design is
`SOFTWARE_STACK_KNOWN_FRAME_PLAN.md`; the original repair checklist follows.

R143's broader mixed-argument exploration found two preexisting wrong-result
cases. `optimization/round143-existing-arithmetic-repro.zp64` and its JSON
observations bind both the R142 and R143 compiler results. This is the next
correctness increment before further callee-frame specialization.

1. Add host regressions for byte-parameter widening with distinct adjacent
   bytes, widened byte locals/returns/arguments and the supported signed cast
   rules. The current stack expected-expression path dispatches a byte slot
   to a word load when the expected type is wide. Select the actual source
   width and the specified extension, rather than reading past that slot.
   Check static counterparts and explicit casts; keep unsupported conversions
   rejected. Audit call and arithmetic operands that also use expected widths.
2. Add nested byte/word arithmetic regressions, including both association
   shapes and calls in supported operand positions. The general word path
   publishes RHS scratch, then recursively evaluates LHS using the same
   scratch. A selected inner direct word operation can overwrite its low
   byte. Preserve pending values across recursive evaluation. Balanced
   hardware-stack saves, as used by static arithmetic, can keep the existing
   frame scratch allocation. Audit evaluation order and temporary ownership;
   retain direct operations where their operand proof applies.
3. Use independent full-byte/full-word oracles and distinguish signed and
   unsigned extension. Verify page crossings, remapped pairs, nested calls,
   stack balance, canaries and true overflow boundaries. Report any code,
   cycle or hardware-stack increase as a correctness cost against R143.
   Preserve all six ABI benchmark comparisons, the full host suite and the
   public/module controls. Use focused VICE only for affected applications.

After these repairs, extend the private entry-state proof toward known FP
offsets for closed stack callees. Keep recursion, multiple incoming contexts,
opaque effects and public/module ABI on general addressing until proved.
