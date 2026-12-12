# R287 · A binary loop with a register-carried high byte

Across 4,608 board redraws per game the new pass saves **15.39%**
and **15.26%** of renderer cycles against [R286](STRIDE_INDEX_R286.md)
at 4bd8d79. Both games reach first input 2,007 cycles earlier.
The input domain includes the original and idiomatic programs without
source edits. The results measure target CPU cycles in Peddle.

| Domain | Pairs per game | Original cycles before → after | Idiomatic cycles before → after |
|---|---:|---:|---:|
| Startup to first input | 32 | 743,936 → 679,712 | 740,896 → 676,672 |
| Keyboard and gameplay | 272 | 18,558,425 → 17,013,944 | 18,485,220 → 16,940,739 |
| Renderer | 4,608 | 70,350,740 → 59,523,488 | 70,972,820 → 60,145,568 |
| Direct cell | 81,920 | 156,880,208 → 146,113,912 | 157,207,888 → 146,441,592 |
| Direct helpers | 741,347 | 56,341,651 unchanged | 56,435,554 unchanged |

One binary cell saves 217 cycles plus six for each set mask bit. A
board therefore saves 1,953–2,439 cycles. The starting board has nine
set bits. Direct cell trials include equal numbers of binary and
decimal cases. All decimal runs tie. Keyboard runs include startup
and deterministic GETIN events, excluding human waiting.

| Program | PRG | Loaded | Static frames | Scratch | Runtime data | Hardware peak, startup / keyboard |
|---|---:|---:|---:|---:|---:|---:|
| Original | 7,443 | 7,441 | 243 | 18 | 1 | 10 / 16 |
| Idiomatic | 7,602 | 7,600 | 231 | 18 | 1 | 10 / 16 |

These sizes and peaks match R286. The new instructions occupy 100 of
the 241 bytes of startup padding. The map attributes 32 bytes of
alignment to main and 109 trailing fill bytes to the new 209-byte code
section. The old guard and decimal path stay in place. This consumes
space that could otherwise serve future size reductions.

Relative to [R278](optimization/round279-loop-calls.json), both games
are 75 bytes smaller. Startup cycles are down 16.77% and 16.83%,
keyboard cycles 15.50% and 15.56%, renderer cycles 25.05% and 24.86%,
and direct cell cycles 12.63% and 12.61%. These compare the same
ZeroPage programs across versions. Separate compiler comparisons
remain deferred.

## Design and tradeoffs

Oscar64's [loop test motion](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L20039-L20076)
keeps an entry test and duplicates the test on the backedge. Its
[register handling across iterations](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L51243-L51294)
checks the incoming blocks and flag requirements. ZeroPage uses both
ideas after proving a positive finite loop, protected private cache,
literal pointers, paired indirect stores and a two-arm mask test.

* The normal first iteration tests decimal mode. Both binary exits
  enter the new store block. No instruction in that loop changes D.
  The decimal continuation retains its physical helper and returns.
* The latch increments and compares the real counter. For every
  remaining iteration A is the nonzero index and C is clear. TAY
  indexes the same stride table. X holds the previous high byte
  across both arms, so only a low carry requires INX. Every state
  store remains. LSR replaces N/Z before use.
* Both destinations have a zero low byte. Store the low byte once.
  On a set bit, reduce the first page constant by one to absorb carry.
  The second high addition clears carry first and replaces overflow.
  Preserve all pointer and volatile writes in order.
* Save an owned copy of the loop while the inliner proof is live.
  Reject changed instructions before placement. A successful startup
  placement must prove an unobserved gap. Fit all three branches in
  a single page and verify all previous labels and the final extent.
  Public roots, configured placements and other unsupported images
  retain existing behavior.

The [experiments](optimization/round287-probes.json) compared a 63-byte
store specialization, a loop copy and the final rotated loop. They
saved 513/504, 1,494/1,494 and 2,007/2,007 startup cycles respectively.
The production images match the final experimental PRGs byte for byte.

## Verification

The [round record](optimization/round287-rotated-loop.json) and
[replay instructions](../docs/testing.md#replaying-r287-binary-loop-rotation)
cover 1,656,358 application comparisons with zero regressions.
The checker verifies 179,102 binary cell traversals and 4,477,550
omitted private reads, exactly 25 per cell. It checks ordered memory
and IO effects, both source boundaries per pixel, live CPU state,
hardware return payloads and exact cycle differences. Each game also
runs 32,768 isolated seed cases covering all 512 masks. All 44 damaged
images failed. Three other aligned page combinations matched startup
state across 32 binary statuses each and saved the same 2,007 cycles.
The unaligned color case retained identical output.

The eight static/stack pairs tied across 14,708 cases in timing, size,
working RAM and hardware peak. Only the two games changed among 41
surveyed and 552 production images. All 356 timed host fixtures and
853 module sidecars matched. The 319 unchanged R137 sources retain
a development delta of −7,083 PRG bytes and −130,532 cycles. R274
allocation work remains provisional.

All 1,763 ReleaseSafe tests, 30 Python tests, five report steps,
96 small demos, 74 section fixtures and both spreadsheet disk builds
passed. Host runs included 247 language successes, 571 expected
compile failures, nine expected runtime failures and 109 smoke cases.
Both games passed all 46 interactive VICE steps. The installed compiler
reproduced all 45 checked images, assembly files, labels and normalized
maps. An independent Peddle replay matched the original results.

Across [R285](optimization/round285-startup-placement.json) to R287,
renderer cycles fell 17.15% and 17.00%, startup cycles 9.89% and
9.93%, gameplay cycles 9.52% and 9.56%, and direct cell cycles 7.73%
and 7.71%. Both rounds preserved PRG size and working memory.

## Size candidates

The [literal display probes](optimization/round287-literal-probes.json)
target repeated immediate loads. Reusing equal A saves 74 bytes.
Dedicating X to a color without restoring it fails the CPU comparison.
Saving and restoring X or Y on the stack saves 326 bytes and 107 startup
cycles, with new hardware stack traffic. A single private scratch byte
in the remaining gap saves 292 bytes and 122 cycles. Limiting that
version to longer runs saves 288 bytes and 122 cycles. All these are
assembly experiments. They still need complete checks for changes to
code and data addresses, call payloads, branch pages, register state,
working memory, stack and the order of visible writes.

The [shared tail experiment](optimization/round287-shared-tails.json)
merges five identical instruction suffixes in each game, including
four calls to the same border helper. An immediate load at the join
overwrites the previous accumulator and N/Z flags. Sharing alone
saves 484/499 bytes but slows some paths by three cycles.

| Experiment | Bytes saved per game | Startup cycles saved | Slower direct calls out of 168 |
|---|---:|---:|---:|
| Shared tails and hardware stack save | 722 | 108 / 106 | 28 |
| Shared tails and private byte save | 693 | 123 / 121 | 0 |

Both combined probes matched the startup digest on all 64 inputs
and the visible store and CPU checks on all 168 direct trials per
variant. The hardware stack version adds one byte of peak stack
in two leaf functions. The private byte version keeps those peaks
unchanged and costs one byte of working RAM. Test that version first.
These are assembly estimates and remain outside compiler gains.

### Follow-up gameplay check

The private byte prototype passed all 272 keyboard scenarios per game
with zero slower cases. Original cycles fell from 17,013,944 to
16,921,413 and idiomatic cycles from 16,940,739 to 16,850,384.
Both kept a 16-byte hardware peak. For each game, Peddle checked the
ordered sequence of 1,025,352 screen and IO writes, game state, game
pointer and CPU registers at every GETIN boundary. The harness checked
32,904 calls per image and validated actual JSR and RTS payloads in
each run. The two binaries still need a complete address, read and
write correspondence proof. A matching GETIN boundary cannot exclude
an intermediate scratch observer or a changed branch page.

Run from the project root with the R287 compiler installed.

```sh
python3 -B AgentWorking/optimization/round287-tail-keys.py build/opt-after/round287/tail-replay
```

The experiment uses recorded game labels and requires the exact R287
and experimental PRG hashes. A compiler implementation must discover
equivalent tails from control flow and reject unverifiable programs.
