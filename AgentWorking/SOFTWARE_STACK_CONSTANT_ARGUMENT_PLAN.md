# Use known frame addresses for parameter stores

Implemented in R143. See `SOFTWARE_STACK_CONSTANT_PARAMETERS.md` for the
measurements and proof. Repair the newly found preexisting expression defects
next, following `SOFTWARE_STACK_EXPRESSION_CORRECTNESS_PLAN.md`. The design
notes below describe the pre-implementation prototype.

R142 establishes SP/FP base facts before eligible private static-to-stack
bridges and publishes the callee end without changing FP. Its parameter slots
therefore have exact addresses `stack.base + slot.offset`. The next pass can
use direct stores at those sites while retaining relative addressing for
unknown callers and callee bodies.

The assembled prototypes in R142 replace word copies with `STA absolute`
followed by `STX absolute+1`, and byte copies with `STA absolute`. Branching
saves three bytes/1,120 cycles, leaf four/1,280, nested four/960. All three
retain complete expected values, A/X/P/SP and software pointers at their
assertion hooks. These prototypes are not enabled compiler behavior.

Implementation and verification requirements:

- Reuse the exact known-base decision and existing private/image proof. Check
  slot kind, width and offset against the selected complete callee frame and
  configured end, including word writes crossing a page. Avoid hard-coded
  base addresses or ZP pair assumptions.
- Keep scalar argument evaluation and low/high memory-write order. Preserve
  early/late publication, zero-frame calls, original undersized guards and
  rejection of call-containing bridge arguments.
- Keep X's wide value intact. The old indirect word copy leaves A containing
  its high byte and Y at the high offset. Direct stores have different clobber
  details. Audit each continuation in the static bridge: later argument
  evaluation must establish its value, and callee parameter ABI is in memory.
  Do not change the generic store helper for unrelated users. Raw register
  observers or assembly already block this private specialization.
- Check actual instruction dataflow rather than assuming a return value's
  C/V/N/Z or incoming A is part of the stack-parameter ABI. Preserve all
  documented results, calls and cleanup, plus meaningful source canaries.
- Verify every byte/word input where practical, mixed argument widths, both
  publication modes, non-default and page-crossing bases, remapped ZP pairs,
  variable incoming SP/FP and opaque effects. Maintain all six ABI benchmark
  variants and the saved R142 baseline.
- Record target RAM, byte/cycle impact and actual static counterpart results.
  The prototype improves code and cycles; it adds no frame or reservation RAM.

After this pass, extend entry facts to known FP offsets for closed stack
callees. That can support direct operand selection in their bodies. Keep
multiple incoming contexts, dynamic recursion, public/module ABI and opaque
memory domains on general addressing until their facts are proved.
