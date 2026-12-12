# R319 • Division and integer display in Spreadsheet

**Experiment only.** The [probe](optimization/round319-sheet-probe.py)
reassembles the two R318 Spreadsheet builds with a smaller division
loop. It measures the real integer display function, including its
arithmetic and screen and color writes. It leaves the compiler, the
source application and its distribution disks alone.

| Measurement per image | Inputs | Original cycles | Trial cycles | Reduction |
|---|---:|---:|---:|---:|
| Unsigned division, binary mode | 5,687 | 24,333,525 | 8,718,198 | 64.17% |
| Division, decimal flag set | 5,687 | 15,151,202 | 5,597,495 | 63.06% |
| Integer display, binary mode | 65,536 | 1,299,488,662 | 592,064,458 | 54.44% |

Standalone and ReadyOS have identical cycle totals. Each display
run made 266,810 division calls. Average cycles per field fell from
19,829 to 9,034. These numbers cover the measured functions only.
They exclude workbook loading, interactive latency and grid traversal.
The [record](optimization/round319-sheet-trial.json) includes addresses,
source and binary hashes, fault diagnostics and VICE manifests by hash.

## What changes

The original PHA/PLA sequence differs from the private benchmark.
Keep Y untouched, retain the count in its existing byte and normalize
the decimal-sensitive first subtraction as in [R317](COUNTDOWN_R317.md).
Pass the dividend bit through carry and hold the high remainder in X.
Two pushes and pops retain the last hardware stack payloads, the
shifted low quotient and high remainder before subtraction. Publish
both scratch results at exit. This matches the return state even when
the code after a call can inspect those bytes.

The replacement occupies 140 of 253 bytes. Fill the remaining 113
bytes to preserve all later addresses. PRG sizes stay at 35,058 and
36,679 bytes. The loop lives at different addresses in the two images.
Seven local labels are replaced after excluding outside symbolic
references. All other labels remain exact, 2,141 standalone and
2,213 ReadyOS. Every byte outside the original routine is unchanged.

## Behavior checks

* Peddle checks binary division against unsigned host arithmetic,
  including division by zero. Decimal-mode checks compare against
  the original CPU behavior. Both exercise varying incoming flags,
  Y and stack depth. The checker compares registers, flags, stack
  pointer and all RAM outside the edited code at return.
* The complete signed word domain passes through `digits.decimal`.
  Each value has one field of width 3–6, a varying offset and a
  normal or reverse mask. Compare the text, sign, overflow markers
  and color against an independent formatter. Also compare the order
  and contents of display writes. Every case was faster.
* Five corruptions per image exercise carry, shifts, the stack
  payload, trip count and final carry. All ten were rejected.
* The [VICE replay](optimization/round319-sheet-vice.py) changes two
  sectors on each private disk copy, checks a full PRG readback and
  runs the first 15 steps of an adapted worksheet plan in each
  environment. Enter 7 in A1, A1*3 in B1 and B1/3 in C1. The plan
  checks the formula display and the reverse-video 7 at screen
  address 1245. Both runs passed with no degraded steps.

## Conditions for compiler selection

The addressed intervals are [$0d98,$0e95) and [$1726,$1823).
Preserving the surrounding layout limits the code footprint to
audit. Outside symbol references alone cannot rule out reads or
writes to that space, computed entry points or asynchronous observers.
The standalone image has 264 indirect Y accesses across 57 owners
and 70 inline assembly blocks. ReadyOS has 268 across 61 owners
and 79 blocks. Three routines account for 93 such accesses in each
image. Start with grid movement and expression reduction and evaluation.

[Oscar64 tracks the origin of addresses through loop blocks](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L23621-L23691).
It retains a base on a self-derived address update, discards facts
on incompatible redefinitions and clears facts when loop structure
is unknown. ZeroPage already has literal and owned pointer origins in
`source_access_ranges.zig`. Bind these to native low/high carriers,
including index and carry bounds, before allowing a fixed-region
consumer. Account separately for IRQ, REU, banking and external
assembly calls. Preserve the existing fallback wherever evidence
runs out. The trial supplies a performance target for this work.

## Replay

Use the compiler at `06b556d`, ReadyOS Precog 0.5 assets, the
pinned assembler and a built VICE task runner. Use a fresh output
directory. The adverse tests intentionally abort their subprocesses.

```sh
out=$(mktemp -d)
ulimit -c 0
ZEROPAGE_COMPILER="$PWD/zig-out/bin/zp64c" python3 -B scripts/build_spreadsheet.py \
  --target both --test-fixtures --output-dir "$out/images"
python3 -B AgentWorking/optimization/round319-sheet-probe.py \
  --images "$out/images" --output "$out/trial"
python3 -B AgentWorking/optimization/round319-sheet-vice.py \
  --images "$out/images" --output "$out/trial" \
  --runner build/vice-harness/ViceTasks.Binary/bin/Debug/net8.0/ViceTasks.Binary.dll
```
