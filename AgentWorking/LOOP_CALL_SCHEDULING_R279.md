# R279 · Scheduling static arguments in counted loops

Against [R278](REPEATED_STACK_SETUP_R278.md), commit `f0a15ac`, both
Tic-Tac-Toe applications save **37 cycles per cell and 333 per redraw**.
These are Peddle CPU cycles on the original sources. The keyboard replay
uses a deterministic GETIN stub. It excludes real keyboard wait time.
There is no new head-to-head compiler comparison in this round.

| Peddle domain | Cases per program | Original cycles before → after | Reduction | Idiomatic cycles before → after | Reduction |
|---|---:|---:|---:|---:|---:|
| Board renderer | 4,608 | 79,419,284 → 77,884,820 | 1.93% | 80,041,364 → 78,506,900 | 1.92% |
| Startup to input | 32 | 816,672 → 806,016 | 1.31% | 813,632 → 802,976 | 1.31% |
| Keys and gameplay | 272 | 20,135,097 → 19,882,350 | 1.26% | 20,061,892 → 19,809,145 | 1.26% |
| Direct cell entry | 81,920 | 167,244,048 unchanged | 0% | 167,571,728 unchanged | 0% |
| Direct helpers | 741,347 | 56,341,651 unchanged | 0% | 56,435,554 unchanged | 0% |

The original stays at 7,518 PRG bytes and 7,516 loaded bytes. Its static
frames total 243 bytes. The idiomatic program stays at 7,677 PRG bytes,
7,675 loaded bytes and 231 static frame bytes. Both retain 18 mapped scratch
bytes, one runtime data byte and the existing zero-page locations. Each
renderer still peaks at six hardware stack bytes including its test caller.
There is no allocation or image size saving in this change.

## Design and attribution

Oscar64's [native value forwarding](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L3826)
tracks register facts and resets call-sensitive state at JSR. This ZeroPage
consumer reuses constants and register values only up to that boundary.
It targets the first qualifying private static loop call per program, with
a prefix of pointer arguments followed by scalar bytes. It combines source
pointer origins, dominating initialization and the existing whole-program
native write audit with an exact check of the actual copy instructions.

* Preserve the original pointer scratch writes and all reads through a
  potentially aliasing address. Direct formal stores start only after that
  read. Require all remaining caller reads to be disjoint from the writes.
* In these programs A already holds zero from the loop capture. Load both
  high bytes directly into X, keep the last high byte there and reuse Y for
  the index. Store each scalar into its scratch byte and formal. Regroup
  equal pointer bytes. Reload the last scalar to restore A and N/Z at JSR.
* Four pointer reads become two immediates, saving 12 cycles. Reusing Y
  saves four. Seven scratch reloads become two immediate loads, saving
  24. The jump over 25 unused bytes costs three. The 37-cycle net exceeds
  the earlier 25-cycle assembly experiment.
* Prove the complete caller before recurrence and inlining consume the
  original stores. Recheck the proposed image with the new label. Apply
  only if the entire caller is still identical and unique in final code.
  Retain all previous PCs outside the window, including the call and its
  return payload. Unknown control, ambiguous memory or public roots decline.

## Evidence

[Machine history](optimization/round279-loop-calls.json) includes resource
figures and compiler and image fingerprints. Every one of 14,708 cases in
eight static/stack pairs reproduced the R278 final cycle count, PRG,
working RAM and hardware peak. Of 41 survey programs, just the two games
changed. Across 362 host inputs the same two untimed game images changed,
all 356 timed fixtures tied and 853 module sidecars matched. The 319-source
R137 cohort remains down 6,933 bytes and 130,532 cycles on the development
line, including provisional R274 work. Those deltas predate this change.

The Peddle differential ran 1,656,358 pairs, including 97,182 scheduled
calls. Every call saved exactly 37 cycles. The assembly was independently
annotated and reassembled to the same PRGs. Original function parameters
were rebound against both label sets. The harness compares all registers,
status and SP at the original call, all seven formal writes by address and
value, scratch and pointer writes in order, and retained argument reads in
order. It excludes only twelve specific old load PCs at verified private
RAM addresses. It compares every other instruction, actual hardware return
bytes, final data and ordered screen/color effects. All 18 corruptions of
operands, registers and control failed the comparison.

All 1,751 Zig tests, 30 Python tests and five report build steps passed.
Both host runs passed 247 language cases, 571 expected compile failures,
nine expected runtime failures and 109 smoke cases. The 96 small demos,
74 section checks and both spreadsheet targets built successfully. The two
changed PRGs passed 46 interactive VICE steps with no degraded checks.
The installed compiler matched the tested binary and reproduced all 45
images, assembly files, labels and path-normalized maps.

## Replay

The [comparison source](optimization/round279-native.cpp) uses the actual
Peddle adapter. The two plans bind instruction PCs, storage, functions and
expected RAM reads to the exact images. Verify the PRG hashes in the
machine history before replaying. Supply the R278 and R279 compiler
executables as `BEFORE` and `AFTER`.

```sh
set -e
out=$(mktemp -d)
proof=AgentWorking/optimization/round279
c++ -O2 -std=c++20 -Ithird_party/peddle -Ithird_party/peddle/Peddle \
  "$proof-native.cpp" third_party/peddle/Peddle/Peddle.cpp \
  third_party/peddle/Peddle/PeddleDebugger.cpp \
  third_party/peddle/Peddle/PeddleDisassembler.cpp \
  third_party/peddle/Peddle/StrWriter.cpp -o "$out/check"
for name in original idiomatic; do
  src=sampleapps/tictactoe/tictactoe.zp64
  if [ "$name" = idiomatic ]; then src=sampleapps/tictactoe/tictactoe_idiomatic.zp64; fi
  "$BEFORE" compile "$src" -o "$out/before.prg"
  "$AFTER" compile "$src" -o "$out/after.prg"
  shasum -a 256 "$out/before.prg" "$out/after.prg"
  for mode in startup keys renderer cell kernels; do
    "$out/check" "$out/before.prg" "$out/after.prg" "$proof-$name.plan" "$mode"
  done
done
```

## Next size experiment

[Moving constants into unused fill](optimization/round279-tail-probes.json)
saved 34 or 67 bytes on reassembled copies. Only table labels moved.
All 32 startup states per program matched the original visible state,
registers and timing up to keyboard routine entry. This interval ends six
cycles earlier than the main comparison's GETIN boundary. This experiment
does not establish that a compiler transformation is safe. In particular,
check biased indexed reads, page crossings, address exposure and every
possible entry before placing any table.

### Placement follow-up

The [three-way Peddle experiment](optimization/round279-tail-probes.json)
caught a regression invisible at startup. Packing all 67 bytes together put
the idiomatic low-byte table at $17f9. Indices seven and eight took an
extra cycle. Eight of 272 keyboard cases slowed by up to five cycles each,
24 cycles in total. The renderer alone missed this too.

Separating the 33 module bytes from the 34 switch bytes kept every array
and biased lookup on one page. The two reassembled PRGs were 7,451 and
7,610 bytes. All 1,656,358 pairs matched in cycles and behavior. These
placements were selected by hand from each assembled image. A general
compiler pass still needs the safety checks above.
