# R286 · Keep the stride index in Y across binary paths

Both complete Tic-Tac-Toe programs save **324 cycles per board redraw**
from [R285](STARTUP_PLACEMENT_R285.md) at `0dd751e`. The change saves
four cycles per binary pixel and 36 per cell. Decimal calls tie. The
programs use the same RAM, stack space and PRG bytes as R285.

| Peddle domain | Pairs per game | Original cycles before → after | Idiomatic cycles before → after |
|---|---:|---:|---:|
| Startup to first input | 32 | 754,304 → 743,936 | 751,264 → 740,896 |
| Keyboard and gameplay | 272 | 18,804,341 → 18,558,425 | 18,731,136 → 18,485,220 |
| Renderer | 4,608 | 71,843,732 → 70,350,740 | 72,465,812 → 70,972,820 |
| Direct cell | 81,920 | 158,354,768 → 156,880,208 | 158,682,448 → 157,207,888 |
| Direct helpers | 741,347 | 56,341,651 unchanged | 56,435,554 unchanged |

Renderer cycles fell 2.08% and 2.06%. Startup fell 1.37% and 1.38%.
The keyboard runs include startup and deterministic GETIN calls. They
exclude human waiting. Half the direct cell runs use decimal arithmetic.

| Program | PRG | Loaded | Static frames | Scratch | Runtime data | Hardware peak, startup / keyboard |
|---|---:|---:|---:|---:|---:|---:|
| Original | 7,443 | 7,441 | 243 | 18 | 1 | 10 / 16 |
| Idiomatic | 7,602 | 7,600 | 231 | 18 | 1 | 10 / 16 |

Relative to the [R278 starting images](optimization/round279-loop-calls.json),
R279–R286 save 75 bytes and 1,968 cycles per board in each game.
Cumulative reductions are 11.42% and 11.33% for the renderer, 8.91%
and 8.94% for startup, and 7.83% and 7.86% for keyboard runs. All
comparisons here are between ZeroPage builds of the same sources.

## Why it works

Oscar64's [single-path Y forwarding](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L23290-L23341)
places a reload on the incoming paths that need it. Its [index propagation](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L49231-L49286)
checks agreement between predecessors and tracks index changes.
Prog8's [same-index checks](https://github.com/irmen/prog8/blob/e3e7ab57a03561d92c0123267afaf3eb4fe2b941/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L564-L607)
also check for intervening register and memory changes.

ZeroPage already proves an adjacent capture and formal store of the
same A. The new pass binds these stores to the actual index and reload
operands after the private recurrence, carry and selector proofs. The
binary path loads Y and uses absolute,Y. Both seed and update replace
X with the high result and jump over the reload. The decimal helper
still receives the original registers and flags. Its return reloads Y
before the two disjoint result stores. Only N/Z can differ on binary
paths, and LSR replaces both before any use. No existing label, real
call, data address or section extent moves. A failed match retains the
earlier optimization.

## Verification

The [machine record](optimization/round286-stride-index.json) and
[replay](../docs/testing.md#replaying-r286-stride-index-forwarding)
bind the full images to the earlier assembly experiment and check the
actual instruction bytes and maps. All 1,656,358 application pairs
passed with zero regressions. The checker compares all real decimal
calls in lockstep, including return bytes. It verifies the two stores,
both selector publications, source boundaries and a single omitted
capture read for each binary traversal. Per game 73,728 additional
cases cover nine indices, 256 low bytes and 32 status combinations
with carry clear. The decimal portion starts at the return for this
isolated grid. All 26 damaged images failed as expected.

The eight static/stack pairs tied across 14,708 inputs for cycles, PRG
size, working RAM and hardware peak. Only these games changed in the
41 surveyed and 552 production images. The 356 timed host fixtures
and 853 module sidecars matched. Across 319 unchanged sources from
R137, development totals remain down 7,083 PRG bytes and 130,532
cycles. Inherited R274 allocations remain provisional.

All 1,762 ReleaseSafe tests, 30 Python tests and five report steps
passed, along with 96 demos, 74 section fixtures and both spreadsheet
disk builds. The host runs included 247 language passes, 571 expected
compile failures, nine expected runtime failures and 109 smoke cases.
Both games completed all 46 interactive VICE steps. The installed
compiler reproduced 45 PRGs, assembly files, labels and normalized
maps and the independent native replay.

## Candidate for the next pass

The [screen and color experiments](optimization/round286-probes.json)
use existing padding to specialize the binary path. Reusing the
pointer low byte and sharing setup first saved 432 and 360 startup
cycles. Inverting the predicate and folding its carry into the screen
high addition increased savings to 513 and 504 cycles. In the second
game the taken branch crosses a page. The first layout pays that cost
on 72 empty pixels, the second on nine filled pixels. These are startup
experiments only. Keep the decimal path and verify every volatile write,
mask effect, source boundary, observer and return before adoption.
