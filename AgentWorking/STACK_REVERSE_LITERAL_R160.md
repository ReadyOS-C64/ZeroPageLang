# R160: immediate reverse literal subtraction

Private software-stack expressions with a literal on the left of subtraction
now evaluate the ordinary RHS once, complement it and use SEC/ADC with the
literal. This computes K + ~value + 1 directly, avoiding compiler math-scratch
publication and newly unused scratch allocation. Byte, word, widened and
recursive expressions qualify. Shared operand selection controls both planning
and emission. Nonliteral operands and public/module/placement/observer cases
retain their existing paths. No source syntax, compiler flag, public ABI or
memory/ZP reservation is added.

This applies the direct-operand and unnecessary-temporary lessons already
recorded from pinned Oscar64 and Prog8 source in
[the R148 reference notes](SOFTWARE_STACK_ABSOLUTE_ARITHMETIC.md). The arithmetic
and proof implementation are ZeroPage's own; no upstream source was copied.

SEC establishes the low +1. EOR preserves carry into the high ADC. Both byte
additions execute even when the literal's low byte is zero. High ADC supplies
C/V; the low result supplies final N/Z. The absolute word packet uses Y for low.
The relative reverse packet uses Y, restores low to A, then restores the prior
Y offset and low N/Z with LDY/ORA #0. This preserves C/V without a hardware
spill. Byte reverse subtraction retains the old relative Y offset even with a
known frame base. The source arithmetic ABI remains D-clear; arbitrary decimal
mode equivalence is not claimed.

| Actual emitted bare callee, per call | Fewer cycles | Hardware peak | Allocated math scratch |
| --- | ---: | ---: | ---: |
| Word / widened, known FP | 12 | 0 → 0 | 2 → 0 bytes |
| Word / widened, relative FP | 33 | 0 → 0 | 2 → 0 bytes |
| Byte, known FP | 7 | 0 → 0 | 1 → 0 bytes |
| Byte, relative FP | 11 | 0 → 0 | 1 → 0 bytes |

These are actual compiled callee entries with a simple parameter RHS, through
RTS, before any caller cleanup. They exclude the caller's entry/exit costs and
use independent arithmetic/flag oracles. Nested-call examples have additional
staging and calling-context effects.

The unchanged R159 mixed-helper source now regains a shared absolute FP for its
word identity helper. Before, the remaining literal-left subtraction caller had
a larger frame; now it agrees with the other word callers. Five affected word
wrappers recover eight cycles per call. The literal-left wrapper saves 38,
drops hardware peak 6 → 4 and live software peak 8 → 6. Its ordinary operand
is still called exactly once. Recursive-add, narrow-add and widened-add controls
retain their costs. This confirms the planned fix to R159's measured tradeoff;
it is not inferred from source alone.

Separately generated recursive reverse expressions exhaust every word argument
at both odd/even depth. In the known profile, depth three saves 153 cycles per
wrapper, hardware peak falls 14 → 8 and live software stack 42 → 34. Depth two
saves 102 cycles, hardware peak 10 → 6 and live stack 31 → 25. These inputs and
source profiles are separate from the older recursive-add controls. Additional
ambiguous/page-crossing FP and caller-prefix contexts are included in the proof.

Of the 342 existing corpus pairs, one shrinks 16 bytes and saves 52 cycles:
`stack_literal_expressions.zp64` becomes 1,421 bytes / 2,676 cycles. None regress.
The separately baselined new reverse fixture shrinks 131 bytes and saves 589
cycles: 1,629/3,926 → 1,498/3,337. Combined, two of 343 pairs save 147 bytes /
641 cycles. All source input hashes, intercepted call counts, resident storage
shapes, ZP claims and surviving structural/helper labels are checked. Only a
removed zero-byte frame guard may lose its own labels; later guard IDs stay.
All 103 saved module/placement PRGs and 818 sidecars match.

The twelve original primary/default-entry benchmark images and per-case costs
remain byte-identical to R159. Primary static branch/leaf/nested stay
329/263/377 bytes and 1,520,053/1,362,885/3,030,741 cycles; stack stays
363/326/561 bytes and 1,699,697/1,974,905/5,664,921 cycles. The separate expression
pair stays 247/310 bytes and 1,127,045/1,706,905 cycles; its stack frame remains
five bytes with four source parameter bytes written, a 256-byte arena and
six-byte lifecycle hardware peak. The original 321-program R137 cumulative
comparison stays −2,903 PRG bytes / −46,916 cycles. Do not add the later
regression or targeted source-family totals to that older corpus.

Verification passed 1,105 Zig tests, 14 report tests, full Peddle host suites
(228 language passes, 571 compile failures, nine runtime failures, 109 smoke
cases), 74 section-marker round trips, 2,828 original matrix calls, 450 expression
calls and 626 refreshed older arithmetic/reduction/copy calibration calls.
Native coverage is 7,671,808 paired calls, including:

- 2,764,800 actual bare-callee comparisons with independent result and arithmetic
  flags. Eight word constants exhaust every word value; six byte constants and
  eight widening constants exhaust every byte under eight seeded states. Known
  C800 and ambiguous C8F9 FP use caller prefixes 0/7/127/193 where applicable.
  Four hardware SP settings and unmodified status bits are checked.
- 974,848 calls across all fourteen benchmark profiles, 2,949,120 calls across
  the unchanged nine-entry mixed-helper source, and 327,680 live-local controls.
  Independent old/current source frame plans bind actual activations, typed
  parameter entry values, live source writes, initialized return values,
  declared returns and saved-FP links. Final registers/flags, caller data,
  ordinary RAM and restored software state match; only actual written, finally
  dead frame/link bytes may differ. All fourteen benchmark arena images match
  exactly with zero such exceptions.
- 655,360 recursive reverse calls: all word inputs at odd/even depth in five
  known/ambiguous caller contexts, including live prefix canaries. Hardware and
  software peaks cannot grow.

An additional [raw indexed-boundary proof](optimization/round160-native-page-boundaries.json)
adds 1,658,880 distinct pairs using FP C8FD/C8FE/C8FF in the same immutable
relative images. These placements make parameter-high and old math-offset
accesses actually cross an indexed page boundary, rather than merely putting
whole frames on different pages. All direct result/flag/RAM/peak checks pass.
Word savings become 34–36 cycles, byte 11–12 and widening 33–36 in these
placements. Together with the main report, native coverage is 9,330,688 pairs;
the original frozen 7,671,808-pair report stays unchanged.

Thirty additional boundary pairs check overflow, exact fit and sufficient
capacity for reverse word/byte/widened/nested forms, including an empty parent
calling an empty child that still requires a two-byte saved-FP link. E0/E2 and
F7/F9 pointers and arenas ending at D000 are tested. The normal-interrupt VICE
probe runs reverse arithmetic and depth-three recursion in an exact-fit 34-byte
C8F9 arena with E0/E2 pointers; both monitor steps pass. Peddle remains the broad
CPU check, and its timing excludes VIC/CIA/ROM timing and intercepted hooks.

The first relative reverse packet used PHA/PLA. Direct callee tests found that
simple literal-left staging already needed no pending hardware save: values,
flags and RAM matched, but hardware peak grew 0 → 1. The final Y/LDY/ORA packet
keeps that invariant and saves a cycle versus the draft, at two additional code
bytes relative to the draft. The rejected compiler and a bound
[draft replay](optimization/round160-draft-audit.json) are retained. No verifier
invariant was weakened. Caller-only checks would also have been too weak for
C/V because frame cleanup can overwrite them; the bare callee oracles avoid
that blind spot.

Indicative alternating Debug host `asm` medians are 99.567 → 99.706 ms,
93.405 → 93.427 ms and 110.594 → 110.551 ms for small static controls;
spreadsheet 7,479.802 → 7,481.458 ms, tic-tac-toe 5,461.472 → 5,450.344 ms and
older nested stack 51.895 → 51.591 ms. Raw dispersion is retained. These local
subprocess timings ran alongside verification work, exclude 64tass, and do
not isolate pass overhead or provide a statistical target-speed guarantee.

Compiler pins: R159 `1bf712cf6bc23c20eead10df748586a6e8decf73da7e0f4619a407bfbf3276f9`,
R160 `5d9ef66f00d18116b7376695cc0e99aa1ae5b79d8c43b49b1f8660d299a96733`.
[Full report](optimization/round160-stack-reverse-literal.json),
[343-pair comparison](optimization/round160-comparison.md),
[implementation patch](optimization/round160-implementation.patch),
[bare-callee flag proof](optimization/round160-native-primitive.json),
[unchanged mixed-helper proof](optimization/round160-native-words.json),
[recursive proof](optimization/round160-native-recursive.json),
[boundary proof](optimization/round160-boundaries.json) and
[VICE proof](optimization/round160-vice-stack.json) bind exact source, compiler,
planner, runner and artifact hashes. Previous reports remain immutable.

Next prioritize the original stack benchmark drivers: the static induction
variable still misses R155's byte-bound specialization because the program has
a stack reservation/callee. Prove closed private stack effects disjoint from the
owned induction cell instead of removing the guard globally. See
[NEXT_FEATURE_PLAN](NEXT_FEATURE_PLAN.md).
