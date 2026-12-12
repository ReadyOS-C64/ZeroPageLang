# R295 · Shift one byte after the first pixel

The compiler saves **45 cycles per binary cell and 405 per board**
over [R294](NESTED_FORWARD_R294.md) at `b1e7376`. Both complete
applications retain the previous PRG size and memory footprint.
[Reproduction and measurements](optimization/round295-mask-shift.json)
cover unchanged source programs and include the separate call experiment.

| Measurement | Original R294 → R295 | Idiomatic R294 → R295 |
|---|---:|---:|
| PRG bytes | 6,704 unchanged | 6,869 unchanged |
| Loaded bytes | 6,702 unchanged | 6,867 unchanged |
| Frame payload / scratch / data bytes | 243 / 19 / 1 unchanged | 231 / 19 / 1 unchanged |
| Hardware stack peak, startup / play | 10 / 16 unchanged | 10 / 16 unchanged |
| Startup cycles to first input | 18,179 → 17,774 | 18,085 → 17,680 |
| Keyboard cycles, 272 cases | 14,690,825 → 14,383,430 (−2.09%) | 14,618,626 → 14,311,231 (−2.10%) |
| Board cycles, 4,608 cases | 49,072,544 → 47,206,304 (−3.80%) | 49,694,624 → 47,828,384 (−3.76%) |
| Render cycles, 10,240 cases | 180,708,336 → 176,561,136 | 180,796,912 → 176,649,712 |
| Direct cell cycles, 81,920 cases | 135,791,992 → 133,948,792 | 136,119,672 → 134,276,472 |

From the [R278 baseline](optimization/round279-loop-calls.json),
keyboard cycles fell 28.57% and 28.66%, board cycles 40.56% and
40.25%, and PRG size 10.83% and 10.52%. These are internal comparisons.
The complete render grid began at R290. As in R293, the idiomatic
map assigns eight padding bytes to the preceding frame.

## Proof and cost

[Oscar64's byte shift selector](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L9840-L9863)
uses the maximum operand value to decide whether an upper-byte
operation is necessary. ZeroPage can narrow a value during a loop.
The predicate generator sets at most one bit per iteration. With
at most nine bits, the upper byte is zero or one for every possible
input. After one full shift it is zero. Every later low-byte LSR then
produces the same result, carry, N and Z as LSR high followed by
ROR low. The high byte stays zero until the next mask initialization.

The pass rebuilds the predicate setup from the source and compares
it with the actual instructions, including the zero initializer,
counter and validated loop. Outside entries into this region,
changed setup, extra mask users and unproved widths retain the full
shifts. It reuses the existing closed-image proof and checks final
addresses. The decimal loop is untouched.

The initial path occupies nine bytes of existing padding. It costs
three extra cycles for a JMP. The eight subsequent iterations each
save a six-cycle read/modify/write. The measured region including
the retained formal store costs 144 → 99 cycles per cell. All 6,831
binary cells in each keyboard run yielded the expected 307,395 cycles.

## Verification

The [replay](../docs/testing.md) checks both paths at the instruction
level. It permits the skipped high-byte access only when the value
and all removed writes are zero. It compares every low shift, actual
CPU flags, source formals, ordered display writes and stack payloads.
The R294 layout files encode instruction widths by routine, followed
by the RAM, entry and parameter addresses from the R293 placement
proof. R294 left these images byte-identical.

Both compiler runs reproduced 1,807,910 pairs with zero regressions
and 16 rejected corruptions. The separate occupancy checks ran
399,036 binary cases and 512 snapshot probes per game. The eight
static and stack pairs were exact across 14,708 named inputs, including
R294's nested stack improvement. Two of 41 discovery images and
two of 552 production images changed. The 362-source host set kept
its total size, all 356 timings and 853 module sidecars. On 319
matching R137 inputs the development delta remains −9,057 PRG bytes
and −134,325 host cycles with R274's provisional allocation caveat.

ReleaseSafe passed 1,781 tests. Host checks covered 247 language
successes, 571 compile rejections, nine runtime failures and 109 smoke
cases. All 96 demos, 74 section fixtures, 30 Python tests, 16 application
tests, five report steps and both spreadsheet disk builds passed. The
installed compiler reproduced 45 outputs. Interactive VICE passed all
46 steps under normal IRQs, with no degraded steps.

## Next measured opportunity

The [assembly experiment](optimization/round295-call-probe.py) keeps
the real call sites and PRG sizes fixed. Across 272 keyboard cases per
game, combining duplicate staging stores saved 122,958 cycles. Moving
invariant word and cursor arguments before the board loop saved
145,728. Together they saved 268,686 cycles per game with no slower
case. These savings are excluded from the compiler totals. The probe
checks game state, visible effects, calls and peak stack. A compiler
pass must also prove private frame ownership, exact incoming argument
values, no incoming edge past initialization, and absence of reads or
writes that could see the changed timing of the stores.
