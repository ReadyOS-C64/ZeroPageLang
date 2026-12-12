# R290 · Eight screen-clear iterations per branch

Both Tic-Tac-Toe programs reach first input **669 CPU cycles earlier**
than [R289](DISPLAY_COMPACTION_R289.md) at `0bdf217`. Each additional
screen clear saves the same amount. Across 272 keyboard scenarios per
game, the savings are 2.98% and 3.00%. These are Peddle target cycles
with a deterministic input stream and no human waiting time.

| Workload per game | Original before → after | Idiomatic before → after |
|---|---:|---:|
| Startup to first input, one run | 21,241 → 20,572 | 21,146 → 20,477 |
| Keyboard scenarios, 759 clears | 17,013,944 → 16,506,173 | 16,940,739 → 16,432,968 |
| Board drawing alone, 4,608 trials | 59,523,488 unchanged | 60,145,568 unchanged |
| PRG bytes / loaded bytes | 7,443 / 7,441 unchanged | 7,602 / 7,600 unchanged |
| Static frames / scratch / runtime data | 243 / 18 / 1 unchanged | 231 / 18 / 1 unchanged |
| Hardware stack peak at startup / in play | 10 / 16 unchanged | 10 / 16 unchanged |

## Placement and cost

Oscar64's [loop unroller](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L22814-L22897)
checks trip count and duplication cost. The [native backend](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L76461-L76469)
also considers loop expansion after splitting control paths. ZeroPage
now uses the same clear-loop emitter in direct programs and in the
private space left after [R287 rotation](ROTATED_LOOP_R287.md).
The pass accepts only the exact runtime loop with its sole latch
and optional alignment jump. It requires the preceding private gap
proof, verifies the separate three-byte redirect site against potential
observers and confirms every old label and the final extent.

X starts at zero. Four stores followed by INX cost 13 bytes per copy.
The compiler tries eight, four and two copies. Each divides 256 and
can use a relative branch. The post-branch PC and loop start must
share a page. Eight copies with BNE and RTS use 107 of the 109 bytes
remaining at $0964. This leaves two bytes for later work. One JMP
replaces the first absolute store at the original loop label. The
old body after it remains unreachable to preserve all existing PCs.
Removing 224 taken branches saves 672 cycles. The redirect costs
three cycles. Each clear still performs the same 1,024 stores in
order including the overlap at the bottom of the screen.

## Move count and address observations

The [occupancy replay](../scripts/verify_game_occupancy.py) runs the
assembled helpers in each candidate. It checks 399,036 binary cases
per game, including 256 reset inputs, 118,098 successful moves,
236,196 occupied-cell rejections, 5,120 guard rejections and 39,366
AI searches. Every ternary board and both turns are represented.
The checker computes both history masks independently, verifies
the entire record, checks ordered move writes and validates 86,268
temporary mark restorations per game. It treats outcome classification
as an input to the turn change. It checks the outcome range and
the consequent turn, without claiming a separate classification proof.

The observed binary invariant is that the count equals the number of
nonempty cells at each helper boundary. A successful move starts with
at most eight occupied cells. The last binary snapshot byte is at
offset 57, immediately before the counter. A separate isolated record
receives all 256 possible counter inputs in both binary and decimal
mode. In binary mode a counter of 13 reaches the pointer at offset 64.
With decimal ADC, seven can overwrite the count and ten reaches the
pointer. The existing ABI requires D clear. Keep the normal bound
separate from the decimal probes.

The test grid is evidence for these exact images. It cannot establish
that an arbitrary source has no extra mutation or escaping alias.
The compiler still needs that proof before moving tail scratch and
changing the early operands. The proposed 693 and 659 byte savings
remain experimental.

## Verification

[Replay instructions](../docs/testing.md#replaying-r290-screen-clearing-and-game-state-checks)
and the [round measurements](optimization/round290-gap-clear.json)
cover 1,656,358 game comparisons. The checker verifies all altered
bytes, register states, memory operations, branch iterations, actual
return payloads and source checkpoints. It rejects 24 damaged loop
images. The occupancy checker rejects another 14 damaged inputs.
Installed replay reproduces both records. All 45 checked compiler
outputs match in PRG, assembly, labels and normalized maps. The
nine R289 display cases reproduce their prior results.

The two games are the only changes among 41 benchmark images and
552 production artifacts. The eight static and stack pairs tie
across all 14,708 timed inputs. Among 362 host images the two games
are untimed, with separate Peddle measurements above. All 356 timed
images and 853 module sidecars match. The 319 matched R137 sources
retain the cumulative development savings of 7,571 bytes and 133,845
cycles. R274 remains provisional.

ReleaseSafe passed all 1,774 tests. The host suite passed 247 language
cases, 571 expected compile failures, nine expected runtime failures
and 109 smoke cases. The 96 demos, 74 section fixtures, 46 Python tests,
five report steps and D64/D81 builds with spreadsheet fixtures passed.
Both games passed 23 interactive VICE steps each with no degraded steps.
