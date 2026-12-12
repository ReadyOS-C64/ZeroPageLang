# Prove exact frame bases before specializing callee operands

Implemented for typed slot loads/stores in R145. See
`SOFTWARE_STACK_KNOWN_FRAMES.md` for proof, measurements and host cost. Repair
the separate word-type gaps next using `SOFTWARE_STACK_WORD_TYPES_PLAN.md`,
then extend absolute selection to remaining arithmetic/comparison operands.
The original design checklist follows.

R142/R143 specialize private static-to-stack bridges; stack callee bodies
still use `(FP),Y`. R144 repairs their expression-width and scratch semantics.
The next measured optimizer step is to extend `stack_states.zig` with exact
FP offsets for functions whose retained incoming contexts all agree.

Use a small state domain: unvisited, exact offset from the application stack
base, and unknown. Keep entry context separate from opaque effect summaries.
Static main and proven empty-stack bridges seed frame base zero. A stack
caller's known FP offset, complete planned frame size and two-byte link can
prove a nested callee's offset. Require every retained incoming edge to agree;
unknown callers, conflicting offsets and growing recursive cycles invalidate
the fact. Unreached retained callers must remain uncertainty sources. Reuse
the private/image proof and transitive runtime-effect barriers. Do not infer
facts solely from one observed hot call site or a benchmark trace.

First specialize typed FP slot loads/stores in eligible callee bodies, using
their layout's function name to select the proof. Validate slot width and
complete region extent at the derived offset. Keep parameter, local and
compiler-scratch ownership explicit. Byte loads/stores can use absolute
operands; word loads must still establish X high and A low with low-result
N/Z, and stores must preserve low/high order. Keep the new u8 widening rules
and hardware-stack value protection. Leave general SP-based copy helpers and
unknown frame contexts unchanged. No source flag or additional reservation.

Then assess arithmetic operands with the same proof; do not silently remove
Y-dependent code around an indirect operation without checking its consumers.
Compare all six ABI benchmarks against R144, keep live/written/reserved RAM
separate, and use independent full-domain oracles, mixed incoming contexts,
SCCs, recursion, custom bases/ZP pairs, page crossings and exact-fit guards.
Retain the full corpus and module controls; run VICE only for changed demos
and focused boundaries. Record compile-time cost as the graph analysis grows.

After material body improvements, calibrate matching workload variants against
pinned Oscar64/Prog8/LLVM-MOS implementations with identical algorithms,
inputs, observation boundaries and machine ownership. Keep controlled ZeroPage
baseline comparisons separate from source/ABI evolution and competitor results.
