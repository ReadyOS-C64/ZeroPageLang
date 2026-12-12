# R296 · Reuse arguments across display calls

The compiler saves **354 cycles per board** over [R295](MASK_SHIFT_R295.md)
at `7ab46b0`. Both games now reproduce the exact PRG hashes from the
earlier two-part assembly experiment. The [measurements](optimization/round296-display-calls.json)
separate normal compiler output from the next layout experiment.

| Measurement | Original R295 → R296 | Idiomatic R295 → R296 |
|---|---:|---:|
| PRG bytes | 6,704 unchanged | 6,869 unchanged |
| Resident bytes | 6,702 unchanged | 6,867 unchanged |
| Frame payload / scratch / data bytes | 243 / 19 / 1 unchanged | 231 / 19 / 1 unchanged |
| Hardware stack peak, startup / play | 10 / 16 unchanged | 10 / 16 unchanged |
| Startup to first input | 17,774 → 17,420 | 17,680 → 17,326 |
| Keyboard cycles, 272 cases | 14,383,430 → 14,114,744 (−1.87%) | 14,311,231 → 14,042,545 (−1.88%) |
| Board cycles, 4,608 cases | 47,206,304 → 45,575,072 (−3.46%) | 47,828,384 → 46,197,152 (−3.41%) |
| Render cycles, 10,240 cases | 176,561,136 → 172,936,176 | 176,649,712 → 173,024,752 |
| Direct cell cycles, 81,920 cases | 133,948,792 → 132,474,232 | 134,276,472 → 132,801,912 |

Since [R278](optimization/round279-loop-calls.json), keyboard cycles fell
29.90% and 30.00%, board cycles 42.61% and 42.28%, and file sizes
10.83% and 10.52%. These comparisons use the two ZeroPage programs.
The idiomatic map still assigns eight padding bytes to the preceding frame.

## How the compiler recovers the savings

[Oscar64's load/store forwarding](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L16326-L16415)
tracks which values survive control flow. Its [native store pass](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L23502-L23546)
checks register availability before moving a store. The ZeroPage
[implementation](../src/codegen/tass64/display_calls.zig) applies
both ideas after recurrence lowering and final display placement.

* Store each scalar to both scratch and the next formal while A still
  holds it. The two scratch reloads cost eight cycles. One jump over
  padding costs three. A read-only leaf preserves both staged values.
  Removing the repeated setup after its return saves another 13 cycles
  including a second jump. The preceding load already establishes A/N/Z.
  Across 6,831 cells the saving is 122,958 cycles per game.
* Initialize the two pointer formals and one byte before the loop.
  The pointer words already occupy A/X. Moving the byte costs one extra
  load in the preheader. The initial setup costs 24 cycles and each
  of nine iterations saves 24. The net is 192 per board or 145,728
  across 759 boards. Scratch and the final A value still reach each JSR.

The pass requires the private closed display domain. It checks the
actual source arguments, static objects, final loop, indirect display
arms, nested helper writes, branch entries, address observers and page
costs. The array copy and pointer paths retain their original board
reads. A changed proof retains the preceding image. This admission is
specific to the scheduled loop and rotated renderer. Public entry points,
modules, DLLs and general software-stack calls remain outside it.

## Verification

The [Peddle replay](../scripts/verify_display_calls.py) checks the full
CPU, zero page, all mapped objects and ordered unrelated memory accesses
at each join. Real JSRs and returns run in lockstep. Both games retain
32,904 calls and 65,808 checked return payload bytes per keyboard run.
Both compiler runs matched across 1,807,910 pairs with zero slower cases.
All 16 corruptions were rejected using keyboard inputs. A swapped byte
on the empty startup board can otherwise go undetected. Occupancy checks
covered 399,036 binary cases and 512 snapshot probes per game.

All eight static and stack pairs matched in cycles, PRG size, working
RAM and hardware peak across 14,708 inputs. Two of 41 discovery images
and two of 552 production images changed. The 362 host inputs retained
the same total bytes, 356 timings and 853 module sidecars. Against 319
matching R137 inputs the development delta remains −9,057 PRG bytes and
−134,325 host cycles, with the existing R274 allocation caveat.

ReleaseSafe passed 1,781 tests. Host coverage comprised 247 language
successes, 571 compile rejections, nine expected runtime failures and
109 smoke cases. Checks also passed for 96 demos, 74 section fixtures,
30 Python tests, 16 application tests, five report steps and D64/D81
spreadsheet builds. The installed compiler reproduced all 45 outputs.
Interactive VICE passed both games under normal IRQs with all 46 steps
successful and none degraded.

## Separate layout experiment

The [assembly probe](optimization/round296-layout-probe.py) carries the
index in Y, puts nine bytes of runtime data in the staging gap and fits
the keyboard and shortened clear routines in the larger call gap. This
saves 50 bytes and 27,324 cycles per game over 272 keyboard inputs.
The probe checks game state, visible effects, calls, hardware return
integrity and stack peak. Moving GETIN call sites still needs a full
address and KERNAL observer proof. These figures are excluded above.
