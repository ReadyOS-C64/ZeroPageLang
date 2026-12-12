# R283 · Reusing carry in an inlined word recurrence

Relative to [R282](CAPTURE_FORWARDING_R282.md) at `b08e991`, the renderer
saves **306 cycles per board redraw** in both unchanged Tic-Tac-Toe
applications. The first pixel saves two cycles and each of the other
eight saves four, for 34 cycles per cell.

| Peddle domain | Pairs per game | Original cycles before → after | Reduction | Idiomatic cycles before → after | Reduction |
|---|---:|---:|---:|---:|---:|
| Board redraw | 4,608 | 74,746,772 → 73,336,724 | 1.89% | 75,368,852 → 73,958,804 | 1.87% |
| Startup to input | 32 | 784,224 → 774,432 | 1.25% | 781,184 → 771,392 | 1.25% |
| Keyboard and gameplay | 272 | 19,365,471 → 19,133,217 | 1.20% | 19,292,266 → 19,060,012 | 1.20% |
| Direct cell | 81,920 | 162,696,528 → 161,303,888 | 0.86% | 163,024,208 → 161,631,568 | 0.85% |
| Direct helpers | 741,347 | 56,341,651 unchanged | 0% | 56,435,554 unchanged | 0% |

The combined R279–283 reduction against R278 is **1,320 cycles per
redraw**, 7.66% and 7.60%, plus 67 bytes per PRG. Timing uses deterministic
GETIN events and excludes human waiting. These figures compare the same
ZeroPage sources across compiler versions. They establish no ranking
against another compiler.

R283 alone leaves sizes and allocations unchanged. The original uses
7,451 PRG bytes, 7,449 loaded bytes and 243 static frame bytes. The
idiomatic program uses 7,610, 7,608 and 231 respectively. Each still uses
18 scratch bytes and one runtime data byte. Hardware peaks remain six
bytes for the renderer and 16 for the keyboard grid.

## Mechanism

Oscar64 models [carry consumers](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L2034)
and [forwards known carry into ADC](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L3989).
Here the 6510's decimal behavior gives the inlined recurrence a cheaper
way to test the mode. The original private callable entry stays intact.

* Require the original source and native replay, private capture,
  low-byte retention and dead N/Z/C/V at the continuation. The actual
  flag solver must have removed the first CLC. An unproved incoming
  carry leaves the original guard in place.
* With carry clear, adding one to $99 in binary gives $9a with carry
  clear. The untaken BCS, selector load, seed branch and table load keep
  carry clear for the low ADC. This removes CMP and a second CLC.
* In decimal the addition sets carry. The taken branch restores A to
  $10 with LDA, also restoring N/Z. Overflow is clear. This matches
  $09 plus one in decimal followed by CMP #10 at the real JSR.
* In the binary seed the old compare set carry. The new guard leaves it
  clear. Only stores and a load intervene before LSR overwrites it in
  both games. The verifier follows this difference to that definition.
* One unreachable NOP keeps the decimal JSR, return address and overall
  extent unchanged. The seed and publish labels move by two and three
  bytes. A shared exact layout scan checks both images and rejects
  additional taken page crossings. The tests cover all 256 alignments.

## Verification

The [machine record](optimization/round283-carry-guard.json) includes
fingerprints, application results, paired controls and memory figures.
The [replay](../docs/testing.md#replaying-the-r283-carry-guard) checks the
complete binaries against the prior experiment and reconstructs the
instruction boundaries. It compares ordered data reads and writes, CPU
state, cycles and addresses at guard exits. Outside the guard it checks
each instruction, source boundaries, return payloads, hardware stack and
IO using the original application grids.

All 1,656,358 pairs passed without a regression. Each game also passed
73,728 guard cases over all nine selectors, all 256 low bytes and all
32 carry-clear status combinations. All 18 damaged binaries were rejected.
The eight paired static and stack benchmarks tied across 14,708 inputs,
including PRG size, cycles, working memory and hardware peak.

Only the games changed in the 41 surveyed and 552 production images.
All 356 timed host fixtures and 853 module sidecars matched. The two
changed applications are among the six untimed host inputs. Across 319
unchanged sources since R137, development totals remain down 7,067 bytes
and 130,532 host cycles including provisional R274 work.

The 1,758 ReleaseSafe tests, 30 Python tests, five optimization report
steps, 96 small demos, 74 section fixtures and both spreadsheet builds
passed. Host coverage included 247 successes, 571 expected compile
failures, nine expected runtime failures and 109 smoke cases. Both games
passed all 46 interactive VICE steps. The installed compiler matched all
45 checked candidate images, assembly files, labels and normalized maps.

## Startup layout experiments

The [earlier page shift](optimization/round282-initialization-probes.json)
moves the game address and encoded operands. An unchecked index might
reach a pointer or instruction. The fixed array declaration alone cannot
prove the input range. The compiler keeps the original startup layout.

[Three assembly experiments](optimization/round283-startup-probes.json)
instead reclaim 251 bytes before the first pointer setup and spend three
on a jump over relocated tail content. All kept the game address and
saved 305 cycles to input, including in each of 272 keyboard trials per
game. These figures are excluded from the installed compiler results.

| Moved into startup | PRG bytes saved | Original PRG | Idiomatic PRG |
|---|---:|---:|---:|
| Runtime and scratch | 58 | 7,393 | 7,552 |
| Plus final key block and frame | 157 | 7,294 | 7,453 |
| Plus cursor block with bridge and direct return | 237 | 7,214 | 7,373 |

The last layout leaves the cursor branch target at its old address with a
three-byte jump to the relocated body. Returning directly instead of
jumping to an RTS pays for the bridge on that path. The measured trials
check visible writes and final state. A compiler pass still needs to prove
every affected operand unreachable through raw access, bind the actual
call and return locations, represent split sections accurately and qualify
all direct entries and VICE. The scratch references inside the early
game initialization helper are particularly relevant to unchecked writes.
