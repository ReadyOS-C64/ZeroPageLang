# R310 • Specializing the first iteration of a rotated loop

The default compiler saves **53 bytes and 459 cycles per board** in
each game compared with [R309](RECURRENCE_CLONE_R309.md) at `e18958d`.
The [measurement record](optimization/round310-recurrence-seed.json)
includes hashes, timings, resources, unchanged controls and a separate
software-stack experiment.

| Measurement | Original before → after | Idiomatic before → after |
|---|---:|---:|
| PRG bytes | 6,344 → 6,291 | 6,509 → 6,456 |
| Loaded bytes | 6,342 → 6,289 | 6,507 → 6,454 |
| Mapped code bytes | 5,982 → 5,929 | 6,151 → 6,098 |
| Keyboard cycles, 272 cases | 13,574,336 → 13,225,955 | 13,502,137 → 13,153,756 |
| Board cycles, 4,608 cases | 42,294,176 → 40,179,104 | 42,916,256 → 40,801,184 |
| Cell cycles, 81,920 cases | 130,508,152 → 126,739,832 | 130,508,152 → 126,739,832 |
| Display cycles, 10,240 cases | 165,645,296 → 160,945,136 | 165,733,872 → 161,033,712 |

Each binary cell saves 51 cycles, with 23 from argument forwarding
and 28 from loop entry. Each decimal cell saves 41. Keyboard cycles
fall 2.57% and 2.58%, board cycles 5.00% and 4.93%. The isolated
kernel rows are unchanged. Static frames remain 243 and 239 bytes,
scratch 19 bytes, read-only data 85 bytes and runtime data one byte.
Hardware peaks remain 16 bytes for keys and six for board rendering.
The pass adds no zero-page use or stack reservations.

Against the same sources in [R278](optimization/round279-loop-calls.json),
PRGs are 16.32% and 15.90% smaller. The keyboard suites use 34.31%
and 34.43% fewer cycles and the board suites 49.41% and 49.03% fewer.
All comparisons here are between ZeroPage revisions.

## Reasoning behind the transformation

[Oscar64's loop header transformations](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L20039-L20071)
separate a known first visit from repeated checks. In this backend
the rotated binary backedge already bypasses the old header. Its
only incoming binary index is zero. Rebuild the finite mask producer
and original header, check counter initialization and all entries,
then send the initial base directly into A/X with Y zero. Four
skipped stores are overwritten at the rotated exit. Keep the original
decimal helper and require it to preserve D. Repeat the status-setting
arithmetic on the decimal path to match C and V at its call boundary.

Four parameter bytes can be stored when their producers first run.
The intervening private leaf may read only its own arguments and must
preserve X. Recheck distinct RAM slots and both surrounding packets.
This removes five loads, one jump and three fill bytes. Replacing
50 bytes of dispatch with 18 accounts for the rest. The placement
search charges every surviving branch against its original page
cost and requires the new branch to stay within a page. A failed
proof keeps the already compacted R309 code. The optimization is
limited to the closed, private display recurrence with the existing
occupancy proof. Public interfaces and stack code are unaffected.

## Verification

* [Native replay](../scripts/verify_recurrence_seed.py) reconstructed
  every PRG byte including 115 and 116 retained relative branches
  and 349 and 278 changed absolute operands. Peddle checks both sides
  of the reordered code, all registers and flags at joins, exact
  event order outside the changes, the moved argument bytes at their
  former stores, and absence of reads until skipped bytes are replaced.
  Calls, parameters, physical return addresses, display accesses and
  final memory retain the existing checks. Fresh compilation reproduced
  the same proof. All 18 damaged binaries failed as expected.
* Main domains passed 1,394,214 pairs with no slower case. Additional
  suites passed 20,480 display, 131,072 prefix, 262,144 export,
  399,036 occupancy per game and 147,834 static call pairs.
  All 26 benchmark profiles retained identical binaries and timings
  across 17,086 cases including paired static and stack calls.
* Only the two games changed among 41 CLI and 552 production images.
  The 45 installed outputs matched. The 362-entry host corpus saved
  106 bytes with all 356 timings and 853 module sidecars unchanged.
  The 319 comparable R137 sources total −9,924 bytes and −136,465
  host cycles. Game suite cycles are tracked separately.
* ReleaseSafe passed 1,805 tests. Host emulation passed 247 language,
  571 rejection, nine runtime failure and 109 smoke cases. All 46
  Python tests, report tests, 96 demos, 74 section checks and both
  spreadsheet builds passed. Normal CLI game images passed 46
  interactive VICE steps with normal KERNAL keyboard and interrupts.

## Next experiment on nested frames

[Oscar64 checks the callee graph before specializing stack storage](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L18916-L18994).
ZeroPage's shared word leaf has two physical frame bases. The nested
caller saves its original FP at offsets 8 and 9 even though the two
leaf contexts only read offsets 0–5 and 10–15. A single interval
across both contexts can falsely cover the link.

| Workload, 224 inputs | Static bytes / cycles | Stack bytes / cycles | Experimental stack bytes / cycles |
|---|---:|---:|---:|
| Word sum | 303 / 3,127,648 | 360 / 3,826,112 | 350 / 3,698,240 |
| Word expression | 340 / 4,917,856 | 391 / 5,552,384 | 381 / 5,424,512 |

The [assembly probe](optimization/round310-link-probe.py) removes just
the two writes and immediate loads. Each stack profile saves 127,872
cycles in 10,656 iterations without moving either frame. Observed
write high water remains 14 and 16 bytes. These potential savings
are excluded from the compiler results above. Check every call site
and every effective read before changing the compiler.
