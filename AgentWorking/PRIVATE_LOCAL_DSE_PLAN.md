# Private local dead-store elimination: next measured increment

R170 is the frozen baseline. Optimization priority remains speed and size over
new language/runtime features. Keep the current first-class memory and calling
convention declarations. This work needs no source syntax or compiler flag.

The original primary nested static assembly has five word publications with no
remaining machine reads: three `workload_update_delta` pairs, one
`workload_mix_adjusted` pair and one `workload_update_right` pair. R168 keeps
A/X through arithmetic; R169/R170 forward other known bytes. Those ten stores
cost thirty bytes and forty cycles per iteration. This is an instruction-cost
estimate, not a shipped gain. The next pass should earn a material measured
body improvement rather than stopping at more driver setup savings.

Start with private ordinary static locals. Add arena locals only after exact
frame/context ownership and read footprints exist. Keep parameters, return
slots, saved FP links, SP/FP, compiler/managed ZP and public storage initially.
Keep all local allocations and source maps initially too; storage pruning and
frame shrinking are separate optimizations with separate proof obligations.

Requirements:

1. Resolve each candidate to an actual source function/local and its full typed
   byte width using AST/frame plans plus the emitted owned storage model. A
   compiler-looking label alone is insufficient. Validate final map ownership,
   object boundaries, ordinary RAM, unique labels and aliases. Exclude exported
   roots beyond main, modules/DLLs, placement domains and source/physical/image
   observations unless a narrower proof is actually implemented.
2. Prove absence of machine reads of each candidate byte over the complete
   retained image and actual closed call graph. Direct arithmetic, comparison,
   RMW, pointer setup and data references count. A write-only low byte does not
   imply the high byte is dead. A read in another helper/loop/path counts even
   when an adjacent reload was removed. Unknown indirect/indexed/read/helper
   effects conservatively retain stores; known external input reads can be
   traversed only with disjoint actual bounds. Keep every volatile/MMIO write.
3. STA/STX/STY deletion must leave all CPU registers/flags, instruction order,
   entries, returns and other writes unchanged. No producer removal in the
   first increment. Deletion planning uses one immutable assembly. Re-run
   final branch-span/layout validation after shrinking. Stable source/helper
   label order must remain; avoid new production labels if possible.
4. Extend behavior verification before relaxing any current exact comparison.
   Old tests deliberately compare all source-local writes and initialized local
   values, including values in source-private frames. Preserve those checks as
   logical source-value events, computed from the actual register that each
   removed store would publish. Do not substitute the expected result or copy
   the old memory into the new machine.
5. Prefer test-only zero-byte marker labels at each removed store's new PC.
   Independently check the old/new instruction sequence differs only by the
   specifically allowed stores and that their addresses belong to the proved
   local. Assemble the annotated image and require byte identity with the
   unannotated measured PRG. Capture A/X/Y before the retained instruction;
   process multiple deleted stores at one PC in original source order. This
   avoids production labels/ABI metadata and still observes the real computed
   values. An event before RTS must precede the source return snapshot.
6. Compare activation order, typed arguments, every retained and virtual source
   assignment value, initialized source values at return, declared results and
   exact raw callee A/X/Y/P/SP. Use a logical shadow only for the specifically
   proved write-only local bytes. Every other resident/static byte, live caller
   prefix, untouched arena cell and ordinary external byte remains exact.
   Arena variants must tie every missing physical write to the actual active
   source slot/context; no blanket inactive-stack or image-data exclusion.
7. Include positive multi-write locals and negative later/cross-call/branch/
   loop reads, partial word reads, numeric aliases, unknown pointers, volatile
   effects, exports, modules, placement, forged metadata and live return flags.
   Native mutation controls must detect a wrong stored low or high value even
   if final function results happen to match. Keep exported arbitrary-prefix
   matrices unchanged; source-valid private runtime probes and original fixed
   actual-main programs remain separate.
8. Measure all fourteen original static/stack/default/expression profiles,
   full corpus, immutable prior-round and original pre-optimization baselines.
   Report loaded PRG/code, resident working RAM, timed/lifecycle ZP, live/written/
   reserved software arena, hardware peak and host compilation cost. Retain
   any page-placement slowdown with independent instruction timing evidence.
   Use focused Peddle first; run the optional small VICE check after progress.

Pinned reference lessons, read during R170:

- Oscar64 `NativeCodeGenerator.cpp`, pin
  `443e3232275d43e02928c5f39681ccf4186afeb8`, local
  `build/optimization-research/zero-page/`: `IsUsedResultInstructions` at 857
  tracks CPU and temporary-memory demand, carries explicit call/return effects,
  and preserves side effects. `RemoveUnusedResultInstructions` near 16318 scans
  each block backwards from exit demand. This is a useful dataflow model; its
  zero-page/addressing assumptions are not a certificate for our static frames.
- Prog8 `prog8-AsmOptimizer.kt`, pin
  `f5981a9817b8c855ebb82478cee968001b3aa4cd`, local
  `build/optimization-research/`: the double-store warning near 405 explicitly
  notes symbolic I/O aliases. Memory-writing/unknown-indirect helpers near
  418–462 show why textual duplicate stores alone are insufficient. Preserve
  this conservatism while using our stronger source ownership where available.

Alternative next increments if the DSE proof exposes a real prerequisite:
record general machine read bounds in the existing interpreter, or select
immediate arithmetic operands from agreed byte facts. Branch-outcome folding
and canonical unused-trap pruning remain separate targets. Keep the concrete
DSE target visible rather than spending many rounds only on setup microgains.
