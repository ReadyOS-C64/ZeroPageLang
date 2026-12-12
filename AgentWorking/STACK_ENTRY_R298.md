# R298 · Reuse incoming stack arguments in A and X

Compared with [R297](DISPLAY_SLOTS_R297.md) at `a92593f`, the compiler
now emits both images predicted by the earlier assembly experiment.
[Measurements](optimization/round298-stack-entry.json) include the
named cycle pairs, PRG hashes, memory use, fault injections and VICE
cases. See [replay instructions](../docs/testing.md#replaying-r298-stack-entries).

| Workload | Inputs | PRG bytes | Peddle cycles | Fewer cycles | Working bytes | HW peak |
|---|---:|---:|---:|---:|---:|---:|
| Branch stack | 257 | 310 → 307 | 1,424,970 → 1,376,570 | 3.40% | 16 | 6 |
| Branch static | 257 | 294 | 1,512,045 | 0% | 19 | 7 |
| Nested stack | 225 | 480 → 475 | 144,802 → 143,260 | 1.06% | 13 | 8 |
| Nested static | 225 | 447 | 138,290 | 0% | 23 | 9 |

Branch stack now uses 8.96% fewer cycles than static and costs 13
additional bytes. Nested stack costs 4,970 more cycles and 28 more
bytes than static. The 256-byte software arenas, working bytes and
hardware stack peaks remain unchanged. Loaded RAM falls by 3 and 5
bytes respectively. Timed stack write high water remains 3 and 16
bytes. The native checker includes the launcher's two extra stack bytes.

Of 14,708 timed cases across eight static/stack pairs, 447 improved
and none slowed down. The six changed discovery PRGs represent three
source variants of each stack workload. Count each gain once. Both
game images and Spreadsheet are unchanged. All 552 production artifacts
match R297. This round makes no new cross-compiler comparison.

## Why the reload is redundant

[Oscar64's native load and store forwarding](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L19532-L19570)
keeps an effective-address fact only if all incoming paths agree.
ZeroPage checks every machine reference to a private function label.
Each must be a direct JSR associated with an actual source call.
The compiler also checks the physical software frame, the parameter
offset and width, FP and SP, and the absence of fallthrough.

For a byte, the caller loads A and writes the parameter using STA.
The store and JSR leave A and NZ unchanged. For a widened input, the
caller first loads zero into X and also stores X into the high byte.
The entry LDX would set NZ, then LDA would restore the same NZ already
set by the caller's LDA. Both operations can go. This saves four
cycles on 12,100 branch calls and six on 257 nested calls. The call,
parameter bytes, source declarations and return instructions remain.

A private declaration using `callconv(.stack)` remains a reachability
root. Main, exported functions, module and placement paths, managed
zero page and stack or image observers are excluded. The pass reuses
the existing branch placement check, then reconstructs the proposed
image and compares every retained PC against its predicted position
and every retained FP, SP and memory access range against its original
proof. No new ABI, memory reservation or syntax is required.

## Verification and history

Peddle compared 71,041 branch and 71,009 nested before/after pairs.
Each workload adds 69,632 binary and 1,152 decimal-mode cases to its
original domain. The checker compares incoming and returning registers,
flags, arguments, frame contents, hardware stack pushes and returns,
and the ordered port and software-stack traffic. Only the old matching
entry read can disappear. Each pair must save exactly the predicted
cycles for its dynamic call count. Both binaries produce the same
observable decimal-mode results. The binary language contract remains
D clear. All nine damaged images failed as expected.

The installed compiler reproduced all 45 checked images and the entire
entry proof. Static controls covered 147,834 pairs and word stack
controls 139,968 pairs, with identical cycle counts and ten additional
faults detected. The historical R294 nested replay still passed.

| Host fixture | PRG bytes | Cycles |
|---|---:|---:|
| Branch stack | 179 → 176 | 8,928 → 8,608 |
| Nested stack | 224 → 219 | 10,399 → 10,111 |
| Direct byte arithmetic, arena at `$c8fd` | 310 → 307 | 409 → 401 |

The host corpus saved 11 bytes and 616 cycles across 362 inputs,
356 timed. The 319 unchanged-source R137 comparisons saved 8 bytes
and 608 cycles this round, cumulatively 9,165 bytes and 134,933 cycles.
The third fixture is outside that historical cohort. The two previously
changed sources and provisional R274 figures remain separate.

All 1,783 ReleaseSafe tests, 46 Python tests and five report steps
passed. The host runner checked 247 language passes, 571 compile-time
rejections, nine runtime failures and 109 smoke cases. All 853 module
sidecars matched. The assembler checked 96 demos and 74 section
fixtures. Both Spreadsheet disk formats built. VICE passed 144 cases
in 16 launches with normal IRQs, including static and stack variants of
each workload. All 32 steps succeeded without degraded checks.

## Next measurement

[Oscar64's loop register wraparound](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L51243-L51308)
distinguishes the first entry from the repeated edge. A separate
[assembly experiment](optimization/round298-loop-probe.py) keeps the
state high byte in X and the counter in A. Moving the counter load
ahead of the stack header preserves the first iteration after SP setup.

| Branch trial | Static bytes | Static cycles | Stack bytes | Stack cycles |
|---|---:|---:|---:|---:|
| R298 | 294 | 1,512,045 | 307 | 1,376,570 |
| Carry X | 288 | 1,462,617 | 301 | 1,327,142 |
| Carry A | 291 | 1,462,617 | 307 | 1,328,170 |
| Carry both | 285 | 1,413,189 | 301 | 1,278,742 |

The combined experiment improved all 257 cases in each ABI. It checks
output and sampled native calls. Full path, flag and alias proofs are
still needed. None of the trial savings are included above.
