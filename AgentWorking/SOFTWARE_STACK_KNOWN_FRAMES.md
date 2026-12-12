# Use proven frame addresses inside stack callees

Round 145 extends the private call-context proof into stack callee bodies.
Eligible typed slot loads/stores use absolute addresses derived from the
application's configured stack base and the function's proven FP offset.
There is no source flag, new syntax or additional target storage. Generic
SP-based copies, links, guards and return cleanup remain unchanged.

The analysis distinguishes a static function's stable SP from a stack
function's stable FP. A static caller passes its SP context; a stack caller
adds its complete planned frame and the two-byte saved-FP link. This also
handles stack → static → stack calls where the static helper's SP and FP
differ. All retained incoming contexts must agree. Pure static cycles preserve
their context, while conflicting offsets, growing stack recursion, unknown
retained callers and opaque effects produce unknown. Effects propagate back
to callers separately from entry uncertainty. The private stack/image proof
continues to exclude public/module interfaces, placements and observers.

Each state progresses at most unvisited → exact → unknown. Frame bounds are
checked before accepting an incoming context. Emission also checks slot width,
slot extent and the complete frame against the region. A word load reads X
high then A low, preserving low-result N/Z; a word store writes A low then X
high. U8 widening retains R144's actual-width rules. Direct stores have
different intermediate A/Y clobbers; continuations establish their own values,
and observable register/assembly contexts retain the old path. The generic
pointer store helpers are unchanged. Frame planning itself is unchanged.

| Matched workload | Stack PRG bytes | Stack Peddle cycles | Fewer cycles | Static PRG / cycles |
| --- | ---: | ---: | ---: | ---: |
| Branching | 199 → 192 | 11,406 → 10,914 | 4.3% | 170 / 9,412 |
| Leaf | 203 → 195 | 14,029 → 12,237 | 12.8% | 168 / 10,045 |
| Nested | 505 → 457 | 35,693 → 27,725 | 22.3% | 290 / 16,046 |

Static counterparts match R144. Stack live peaks and written high-water marks
remain 4/7/20 bytes, capacity remains 256, and hardware peaks remain 4/4/6.
Static variants use no software stack, with hardware peaks 5/3/5. Static-frame
storage stays unchanged. The tighter nested application still needs 20 bytes:
its 20-byte variant improves 36,011 → 28,042 cycles and 535 → 487 PRG bytes;
the 22-byte variant improves 36,107 → 28,138, retaining the 96-cycle guard
outcome cost. Its 19-byte variant still traps, now after 282 rather than 375
cycles. It retains the general callee body when the full frame cannot fit.
[Six ABI comparisons](optimization/round145-comparison.md),
[live stack measurements](optimization/round145-native-benchmark-stacks.json),
[tight-region checks](optimization/round145-native-tight-nested.json).

Thirty of 331 matched programs shrink and run faster: 687 fewer PRG bytes
and 14,195 fewer Peddle cycles in total, with no measured regression. These
are sums across separate programs. The baseline freezes R144's 330 artifacts
and adds a successful old-compiler replay of the new mixed-context fixture.
Every paired source/import hash matches. Retained label order and non-code
storage match, as do 103 module/placement PRGs and 818 DLL sidecars/disk
payloads. Declared ZP maps and all resolved symbols below $0100 match; the
latter also checks compatibility aliases when no declared ZP map exists.
Across the same 321 programs from before R137, R137–145 save 2,072 PRG bytes
and 26,569 cycles. Ten added fixtures are excluded from that cumulative total.
[Cumulative history](optimization/rounds137-145-comparison.md).

Verification passes: 1,051 Zig tests, 14 report tests, 74 assembler section
round trips, 216 host language-pass cases, 568 compile-fail, nine runtime-fail
and 109 smoke cases. Five changed standard demos and two focused programs
pass fresh VICE runs, totaling 14 steps with distinct successful manifests.
The focused programs cover repeated nested/static-cycle calls, conflicting
contexts, recursion and a four-byte region whose final callee byte is $CFFF.

Native Peddle proof checks 945,780 cases: 590,848 expression regressions,
333,908 mixed call contexts, 16,384 actual-width boundaries, 4,608 call-boundary
cases and 32 effect-order cases. Cases vary full word inputs and byte pairs
where practical, use independent result oracles and verify pointers, hardware
balance and canaries. The context probe deliberately transforms arguments
before entering the callee, so reading the parent's similarly valued slot
cannot accidentally pass. It exercises static cycles and nonzero FP offsets;
the conflicting and recursive bodies retain identical assembly. Boundary
tests retain both kinds of undersized trap and check the actual callee SP/FP
when an exact four-byte region fits. Module export names, ordinals, parameter
offsets, frame sizes and returns match.

Private direct-entry tests now supply each function's selected frame size and
proved incoming FP context. R144's arbitrary 64-byte SP headroom is not an
incoming context of these closed calls. Separate unknown-context tests vary
FP offsets and retain general addressing. The frame-description tool uses the
existing planner; complete main-program replay independently confirms actual
entry locations and transformed arguments. That application keeps hardware
peak 18, software live peak 43 and written high-water 41, improving from
11,506 to 10,144 stepped cycles.
[Entry-context proof](optimization/round145-native-contexts.json),
[whole-application trace](optimization/round145-native-context-application.json),
[call boundaries](optimization/round145-native-call-boundaries.json).

Indicative host timings use twenty alternating before/after pairs after two
warm-up pairs. Debug `asm` subprocess medians are 41.42 → 42.35 ms for
branching, 39.28 → 40.07 for leaf, 46.17 → 46.71 for nested, and
107.58 → 111.26 for the mixed-context fixture. This includes process startup,
parsing, code generation/optimization and file writes, and excludes 64tass.
The additional analysis costs about 1.2–3.4% in these local medians; raw
dispersion is retained. Facts are cached once per emitter, with no target RAM.
[Host measurements](optimization/round145-host-compile-cost.json).

Peddle timing excludes intercepted test/KERNAL calls and VIC/CIA/ROM timing.
No external-compiler performance claim is made. Source/test deltas, pins,
sources, measurements, replay scripts and VICE manifests are hash-bound in
[the verification report](optimization/round145-known-frames.json) and
[implementation patch](optimization/round145-implementation.patch).

A broader follow-up probe confirms additional preexisting stack typing gaps:
word comparisons consume only low bytes, a declared word return can emit only
the inferred byte expression, and unsupported signed ordering is accepted.
R144 and R145 produce the same wrong stack results; the static counterparts
produce the expected values. These are not gains or regressions of this pass.
Repair them before extending absolute addressing to comparison/arithmetic
operands. [Reproducer](optimization/round145-word-width-probe.zp64),
[observations](optimization/round145-existing-word-width-defects.json),
[next correctness plan](SOFTWARE_STACK_WORD_TYPES_PLAN.md).
