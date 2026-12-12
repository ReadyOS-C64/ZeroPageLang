# R309 • Reclaiming the out-of-line recurrence copy

The default compiler removes **87 bytes per game** from the
[R308](PRIVATE_ARGUMENTS_R308.md) images at `24aeb0c`. Both PRGs
match the packed experiment byte for byte. The [record](optimization/round309-recurrence-clone.json)
includes source and image hashes, the 26 paired profiles, timings,
resource counts, negative controls and a separate setup experiment.

| Measurement | Original before → after | Idiomatic before → after |
|---|---:|---:|
| PRG bytes | 6,431 → 6,344 | 6,596 → 6,509 |
| Loaded bytes | 6,429 → 6,342 | 6,594 → 6,507 |
| Mapped code | 6,059 → 5,982 | 6,228 → 6,151 |
| Mapped read-only data | 95 → 85 | 95 → 85 |
| Keyboard cycles, 272 cases | 13,574,336 unchanged | 13,502,137 unchanged |
| Board cycles, 4,608 cases | 42,294,176 unchanged | 42,916,256 unchanged |
| Cell cycles, 81,920 cases | 130,508,152 unchanged | 130,835,832 → 130,508,152 |
| Kernel cycles, 610,275 cases | 52,153,459 unchanged | 52,377,906 → 52,173,106 |

The idiomatic selector moved from `$16ff` to `$16e7`. The indexed
read now stays on the same page for all nine inputs. The decimal
fallback and isolated helper tests benefit. Normal keyboard and
board runs retain their R308 timings. Hardware peaks, static frames
(243 and 239 bytes), scratch (19 bytes), runtime data (one byte),
zero-page use and reservations are unchanged.

Against [R278](optimization/round279-loop-calls.json), the same two
sources now save 1,174 and 1,168 PRG bytes, 32.58% and 32.70% of
keyboard cycles, and 46.75% and 46.38% of board cycles. Those figures
compare ZeroPage revisions.

## Why it is safe to remove the copy

Rotation left a private 53-byte helper behind. The binary loop uses
its step table directly and the decimal path calls the real source
function. The compiler checks that the previous code terminates and
no external branch, jump or call enters the removed interval. Both
table declarations survive verbatim. The adjacent fills account for
24 code bytes and ten read-only bytes. The two tables move by 24
and 77 bytes. All frame contents remain live.

The incoming image has already passed the closed-program, occupancy,
indexed access and alias checks. The new pass rechecks selector and
step guards, rejects extra indexed uses within the interval, and
requires both complete table ranges to fit their new pages. It packs
the remaining functions using the incoming post-branch PCs and
rechecks final addresses and labels. The unplaced 53-byte trial
slowed every keyboard case. No page regression is accepted.

## Verification

The [native check](../scripts/verify_recurrence_clone.py) maps all
surviving bytes using R308 instruction widths and ownership. It
reconstructs 118 and 119 relative branches and relocates 405 and
407 absolute operands. It checks every PRG byte including the inline
load bypassed by the rotated backedge. The only ignored data suffix
is ten bytes of literal zero fill. Removed instructions have no
candidate PC. Executing any one of them fails lockstep comparison.

The unmodified R306 Peddle engine checked 1,394,214 main pairs,
20,480 display, 131,072 prefix and 262,144 export pairs. Two runs
agreed, including all 18 real binary corruption tests. The previous
R308 replay also reproduced its checked-in results. Both game
occupancy checks passed 399,036 cases each. Static calls passed
147,834 pairs. All 17,086 timing inputs across the 26 control
profiles were unchanged, including the software-stack cases.

Only two of 41 CLI images and two of 552 production images changed.
All 45 installed comparisons, both spreadsheet builds, 96 demos,
74 section checks, 46 Python tests and report tests passed. Host
checks passed 247 language, 571 rejection, nine runtime failure and
109 smoke cases. The 362-entry corpus saved 174 bytes. All 356
timings and 853 module sidecars were unchanged. The 319 sources
matching R137 now total −9,818 PRG bytes and −136,465 host cycles.

The full ReleaseSafe suite passed 1,805 tests. VICE passed all 46
interactive steps on normal installed-equivalent game images with
KERNAL keyboard input and interrupts enabled.

## Next speed experiment

[Oscar64 moves loop header checks onto backedges](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L20039-L20071)
and [identifies single-entry recurrence state](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L22023-L22056).
After rotation only the first binary iteration reaches the old
header. It always starts at zero. A [Peddle experiment](optimization/round309-seed-probe.py)
moves four stores to existing register producers, keeps X across
the color call and skips a redundant jump. That saves 157,113
cycles per keyboard suite. Entering the binary loop with its known
seed brings the total to 348,381 cycles per suite, or 2.57% and
2.58%. These trials retain fill to separate timing from size.

The experiment compares 272 binary keyboard inputs, including game
state, all 12 scratch bytes and CPU at 1,251 GETIN stops per game.
It does not establish the decimal path, intermediate register
liveness, all bus reads or general safety. No trial gain is counted
in R309.
