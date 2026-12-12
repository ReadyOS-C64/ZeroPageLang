# R293 · Share display stores and pack returning routines

Against [R292](ROTATE_PUBLICATION_R292.md) at `5565bdf`, the main win
is smaller programs. Both unedited games are also slightly faster.
The compiler reserves no additional memory. The [measurements](optimization/round293-display-layout.json)
include image hashes, individual domains, call controls and rejected candidates.

| Measurement | Original R292 → R293 | Idiomatic R292 → R293 |
|---|---:|---:|
| PRG bytes | 6,750 → 6,704 | 6,943 → 6,869 |
| Resident bytes | 6,748 → 6,702 | 6,941 → 6,867 |
| Frame payload / scratch / data bytes | 243 / 19 / 1 unchanged | 231 / 19 / 1 unchanged |
| Startup cycles to first input | 18,181 → 18,179 | 18,087 → 18,085 |
| Keyboard cycles, 272 inputs | 14,692,230 → 14,690,825 | 14,620,075 → 14,618,626 |
| Render cycles, 10,240 cases | 180,723,696 → 180,708,336 | 180,818,416 → 180,796,912 |
| Board cycles, 4,608 cases | 49,072,544 unchanged | 49,694,624 unchanged |
| Hardware stack peak, startup / play | 10 / 16 unchanged | 10 / 16 unchanged |

In the idiomatic image the map extends the one-byte message frame
through the following eight alignment bytes. Its static frame span
is 239 bytes, including that fill. The resident count includes all
padding. Compared with [R278](optimization/round279-loop-calls.json),
keyboard cycles fell 27.04% and 27.13%, PRG bytes 10.83% and 10.52%.
These comparisons use ZeroPage baselines only.

## Why order matters

[Oscar64's placement code](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L73253-L73486)
considers block order and branch encoding together. The [R292 experiment](optimization/round292-layout-probe.py)
saved 79 bytes with a naive layout but made all 272 idiomatic keyboard
cases slower. The new pass tries the existing order and one swap of two
adjacent complete routines, including their tables and frames. A swap
requires terminal returns, matching frame owners and no intervening
executable code. It runs inside the existing closed-image placement
proof. Unknown references, external entries and unsupported memory
layouts retain their previous treatment.

Both arms start with 45 identical bytes. The pass sinks a private
comparison past the stores. X-only stores can precede the first new
immediate load on either arm. That load kills A, N and Z, and the
comparison still defines carry. Inverting the conditional now removes
a three-byte jump, saving one or two cycles. Each old branch is tracked
by its source row across permutations. The final scan checks branch
reach, page penalties, clear-loop alignment, object addresses and
indexed access windows. The smallest accepted layout uses two bytes
of fill for the original and replaces 34 bytes with eight in the
idiomatic program. The earlier packed layout remains the fallback.

## Verification

[Replay instructions](../docs/testing.md) cover 1,656,358 core Peddle
pairs, 20,480 full renders and 131,072 direct prefix pairs. The latter
vary the input byte, 64 flag combinations and four stack positions.
The checker follows the real return addresses, resolves moved operands
and verifies CPU state and ordered writes. Each game's prefix grid
went from 15,269,632 to 15,138,816 cycles. No case slowed down. All
16 damaged images failed verification. The separate occupancy run
checked 399,036 binary cases and 512 snapshot probes per game.

All 14,708 named inputs across eight static and stack pairs kept
their timing, bytes and memory use. Two of 41 discovery images and
two of 552 production images changed. On 362 host inputs the change
was −120 bytes with identical timing on the 356 timed inputs and
853 identical module sidecars. On 319 matching R137 sources, the
development delta is −9,043 bytes and −133,845 host cycles. The
inherited R274 allocation caveat still applies.

ReleaseSafe passed 1,779 tests, plus 30 Python and 16 application
tests. Host execution covered 247 language successes, 571 compile
rejections, nine runtime failures and 109 smoke cases. All 96 demos
and 74 section checks passed. Both spreadsheet disk images built.
The installed compiler reproduced all 45 checked outputs. The two
interactive VICE scenarios passed 23 steps each with no degraded steps.
