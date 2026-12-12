# R297 · Carry the index in Y and place the runtime in call gaps

Compared with [R296](DISPLAY_CALLS_R296.md) at `f410fad`, both games
save **50 PRG bytes and 36 cycles per board**. The compiler reproduces
the two PRGs from the combined R296 assembly experiment exactly.
[Measurement history](optimization/round297-display-slots.json) includes
the image hashes, address plans, separate experiments and control cases.

| Measurement | Original R296 → R297 | Idiomatic R296 → R297 |
|---|---:|---:|
| PRG bytes | 6,704 → 6,654 | 6,869 → 6,819 |
| Resident bytes | 6,702 → 6,652 | 6,867 → 6,817 |
| Frame payload / scratch / data bytes | 243 / 19 / 1 unchanged | 231 / 19 / 1 unchanged |
| Hardware stack peak, startup / play | 10 / 16 unchanged | 10 / 16 unchanged |
| Startup cycles to first key | 17,420 → 17,384 | 17,326 → 17,290 |
| Keyboard cycles, 272 inputs | 14,114,744 → 14,087,420 | 14,042,545 → 14,015,221 |
| Board cycles, 4,608 inputs | 45,575,072 → 45,409,184 | 46,197,152 → 46,031,264 |
| Render cycles, 10,240 inputs | 172,936,176 → 172,567,536 | 173,024,752 → 172,656,112 |
| Direct cell cycles, 81,920 inputs | 132,474,232 unchanged | 132,801,912 unchanged |

Since [R278](optimization/round279-loop-calls.json), keyboard cycles
fell 30.04% and 30.14%, board cycles 42.82% and 42.49%, and PRG sizes
11.49% and 11.18%. These figures compare unchanged ZeroPage sources.
The idiomatic map continues to include eight padding bytes in one frame.

## Cost and safety

[Oscar64's Y forwarding](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L23290-L23319)
checks incoming edges and register changes. In the
[scheduled loop](../src/codegen/tass64/display_calls.zig), the index
is already in A at its capture store. Moving TAY to that point
eliminates a four-cycle absolute reload. The intermediate stores and
loads preserve Y, and both the direct and pointer-based board read
replace A/N/Z. The original capture and formal writes survive.
Each keyboard run executes the optimized path 6,831 times.

[Runtime placement](../src/codegen/tass64/display_slots.zig) checks
the emitted routines and moves four complete data sections into the
nine-byte gap after a jump. The index saving enlarges the second gap
from 26 to 29 bytes. It holds the 21-byte keyboard routine, seven-byte
clear stub and one spare byte. The old clear routine had 13 unreachable
bytes after its jump to the unrolled copy. Together the changes remove
the entire 50-byte tail. The prior map left the 41 runtime code bytes
outside the marked sections. It now charges the runtime to code and
separates the new data, so mapped code decreases by only nine bytes.

Placement rechecks closed record occupancy, indexed bounds, stable
256-byte windows, object references, branch pages, spill nesting and
the final label addresses. Only the two GETIN calls change their
physical return addresses. The checker validates the real stack
payload at every call, including the last suspended GETIN. The
keyboard run visits GETIN 1,251 times and ends with two changed
return bytes per case. All 32,904 JSRs and 65,808 checked payload
bytes per game retain their call identities. The source domain
excludes custom handlers, escaping addresses and unsupported external
calls. Failed code placement keeps the verified nine-byte data move.
Failed data placement keeps the earlier index optimization.

## Verification

The [replay](../scripts/verify_display_slots.py) matched across
1,807,910 Peddle pairs from both the candidate and installed compiler.
All 16 corruptions were rejected. The occupancy checks covered 399,036
binary cases and 512 snapshot probes per game. The eight static and
stack pairs were identical across 14,708 inputs in speed, size,
RAM and stack peak. Two of 41 discovery and two of 552 production
images changed. The 362 host inputs saved 100 bytes with all 356
timings and 853 module sidecars unchanged. Against 319 matched R137
inputs the development delta is −9,157 PRG bytes and −134,325 host
cycles with the existing R274 allocation caveat.

ReleaseSafe passed all 1,781 tests. The host runner covered 247
language successes, 571 compile rejections, nine expected runtime
failures and 109 smoke cases. All 96 demos, 74 section fixtures,
30 Python tests, 16 application tests, five report steps and both
spreadsheet disk builds passed. The installed compiler reproduced
45 outputs. Interactive VICE completed 46 steps under normal IRQs
with no degraded steps.

## Next measured stack opportunity

The separate [assembly experiment](optimization/round297-entry-probe.py)
omits the redundant first loads of the branch and nested helpers.
Branch saves three bytes and 48,400 cycles across 257 inputs.
Nested saves five bytes and 1,542 cycles across 225 inputs. A and X
already hold the stored parameter bytes in these callers. These
numbers are excluded from compiler gains pending a proof of all
incoming register and flag values and broader decimal validation.
