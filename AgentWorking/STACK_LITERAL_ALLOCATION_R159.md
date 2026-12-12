# R159: remove unused literal math scratch allocations

Planning and emission now share literal operand selection and the complete
software-frame/image/physical-stack no-observer proof. General word/byte/mixed
literal arithmetic allocates only storage needed by its ordinary operand.
Commuted addition qualifies; literal-LHS subtraction and nonliteral operations
retain their staging. This continues the direct-operand and temporary-removal
techniques recorded from Oscar64 and Prog8 in
[the earlier reference notes](SOFTWARE_STACK_ABSOLUTE_ARITHMETIC.md).
No upstream code, source syntax or compiler flag is introduced.

`FrameLayout.math_result_offset` records the relative recipe's Y offset as a
value. It allocates no memory and is never used as a scratch address. Immediate
emission no longer demands a full-width slot it does not access. Known frame
addresses are recomputed from the actual smaller layouts, using the same frame
base query for real slot accesses and immediate recipe selection. Parameters
and locals retain their slots; other compiler scratch is still allocated when
needed. Public/module/placement/observer paths preserve their layouts. Explicit
arena reservations and ZP pointer choices remain application-owned artifacts.

| Measured case | R158 → R159 allocated/live software bytes | Code/cycle effect |
| --- | ---: | --- |
| Expression-chain stack helper | 6 → 5 | 310 PRG bytes / 1,706,905 cycles unchanged across 225 calls |
| General word wrapper with child | 8 → 6 | Known mixed-helper context: +8 cycles per wrapper |
| Narrow byte wrapper with child | 5 → 4 | Known context: −3 cycles per wrapper |
| Widened byte wrapper with child | 6 → 4 | Known context: −3 cycles per wrapper |
| Depth-three recursive wrapper | 42 → 34 | Known context cycles unchanged |
| Literal constant with no parameters | 2 → 0 | Exact-fit probes retain only the value computation |

The expression helper retains one compiler math byte for the inner slot-plus-
slot operation. Only the outer literal's full-word demand disappears. Its four
parameter bytes remain written; written high-water stays four, the arena stays
256 bytes at $C800, resident working storage stays 19 bytes and hardware peak
stays six. Its static counterpart stays 247 bytes / 1,127,045 cycles and uses
23 resident working bytes. R158's measured 17.6% stack-expression speed gain
remains; R159's further gain in this row is live memory.

All twelve original primary/default-entry profiles reproduce R158 PRGs and
per-case costs. Primary static branch/leaf/nested stay 329/263/377 bytes and
1,520,053/1,362,885/3,030,741 cycles. Stack stays 363/326/561 bytes and
1,699,697/1,974,905/5,664,921 cycles. Timed ZP, resident storage, hardware peaks,
stack reservations and written high-water match. The expression pair remains a
separate source family with its own baseline, not a replacement for old leaf.

There is a real targeted tradeoff. In the unchanged mixed-helper native source,
most word caller frames shrink but `256 - identity(v)` still has its full frame.
The shared identity helper previously had one known FP across all callers; it
now needs relative loads. LDX/LDA absolute plus RTS took 14 cycles; the relative
LDY/LDA/TAX/LDY/LDA/RTS takes 22 without page penalties. Six known word wrapper
paths add eight cycles each. Conversely, the narrow and mixed byte callers now
agree on FP and their shared byte helper gains absolute addressing, saving
three cycles each. Ambiguous-FP controls retain their fallback; some page-crossing
contexts improve as frames shrink. These are actual layout consequences, not
hidden as arithmetic improvements. The next target follows directly: specialize
constant-minus-value to remove that remaining caller's staging and remeasure
whether the shared word helper regains a common absolute address.

All 341 older corpus size/timing measurements match R158. Some encoded frame
operands change, so this does not claim byte-identical output for that corpus.
The separately baselined new regression saves 29 bytes / 40 cycles, from
933/2,147 to 904/2,107. The original 321-program R137 cumulative comparison
therefore remains −2,903 PRG bytes / −46,916 cycles. New fixtures and targeted
benchmark matrices stay outside that cumulative total.

Zero-byte frames retain `had_reservation`. Both known-base and dynamic static
call sites consume their former guard ID even though the guard is gone, keeping
all subsequent labels stable. The initial label audit caught renumbering; a
strengthened unit reproduced it, then passed after the counter fix. Deleted
guards may lose their own labels. Structural labels and surviving helper/guard
labels retain names and order. Intermediate compiler pins and logs are retained;
final verification is bound to the final compiler, not the earlier attempts.

The source-role native proof independently plans frames with the saved R158 and
current R159 planners, then binds each record to actual entry labels and runtime
FP/SP. It compares typed parameters at entry, all writes to live source slots,
initialized source values at return, declared return values and activation order.
Saved-FP links must point to the active parent and each frame must fit the arena.
Every arena write must be covered by an actual activation or its verified link.
Final differences are allowed only for actual writes in finally popped frame/
link bytes. Untouched arena bytes and live caller prefixes remain exact. This
replaces physical equality where moved private frames make it inappropriate,
without masking the arena. Final A/X/Y/P/SP, source-owned resident storage,
ordered ports, ordinary RAM outside images/inactive hardware stack, caller
hardware bytes and restored software state still match. Hardware and software
peaks cannot grow. All fourteen benchmark profiles also retain exact final arena
bytes, with zero exceptions even in the reduced expression frame.

Verification covers 1,100 Zig tests and 14 report tests, full Peddle host suites,
74 section-marker round trips, 2,828 original profile calls, 450 expression calls,
626 refreshed older calibration calls and 4,251,648 native paired calls with
independent D-clear arithmetic oracles. Nine wrapper entries cover every word
seed; byte entries exhaust the low-byte domain with varied high-register state.
Known C800 and ambiguous C8F9 contexts use four caller-prefix lengths and four
hardware SP settings. A separate 327,680-pair local-state proof initializes and
updates a source local, retains it across a child call and then initializes and
returns another local. Its frame drops 8 → 6 bytes and its nested live peak
12 → 10. This exercises actual source-write and initialized-return comparisons,
beyond parameter-only wrappers. Twenty-eight separate arena/ZP boundary pairs exercise
actual overflow, exact fit and sufficient capacity for word/byte/mixed/nested/
zero-byte frames, including E0/E2 and F7/F9 pointers at the D000 boundary.
The VICE probe runs complex add/subtract and depth-three recursion under normal
interrupts in an exact-fit 34-byte C8F9 arena with E0/E2 pointers.

Four older PRGs change only encoded frame operands, with identical sizes and
cycle counts. All 103 saved module/placement PRGs and 818 sidecars match. The
label audit permits only deletion of the removed guard's own labels; every
surviving label retains its name and order.

Indicative alternating Debug host `asm` medians are 102.234 → 102.382 ms,
93.778 → 96.825 ms and 111.003 → 110.723 ms for the small static controls;
spreadsheet 7,517.019 → 7,519.269 ms, tic-tac-toe 5,446.659 → 5,456.026 ms and
older nested stack 52.633 → 52.249 ms. Leaf's sampled median adds 3.25%; the
other samples range −0.73% to +0.17%. Raw dispersion is retained. These local
subprocess timings ran alongside other verification work, exclude 64tass, and
are separate from target CPU speed. They do not isolate pass overhead or provide
a statistical performance guarantee.

Final pins are R158 `6ccdd22490b2950eb2ef68419ad49d93a0153e49d470f97ba7d6893353f15ee1`
and R159 `1bf712cf6bc23c20eead10df748586a6e8decf73da7e0f4619a407bfbf3276f9`.
[Full report](optimization/round159-stack-literal-allocation.json),
[342-pair corpus comparison](optimization/round159-comparison.md),
[implementation patch](optimization/round159-implementation.patch),
[benchmark proof](optimization/round159-native.json),
[expression proof](optimization/round159-native-words.json),
[live-local proof](optimization/round159-native-locals.json),
[boundary proof](optimization/round159-boundaries.json) and
[VICE proof](optimization/round159-vice-stack.json) retain exact source,
planner, compiler, runner and artifact hashes. R158 and pre-optimization reports
remain immutable. See [the next plan](NEXT_FEATURE_PLAN.md) for immediate reverse
subtraction and the subsequent measured allocator/context work.
