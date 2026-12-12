# Matched compiler calibration through R76

All entries use the same frozen input and output oracle. Cycles
cover the benchmark routine and internal calls, with startup and
teardown measured separately. PRG size includes the launcher and
the two-byte load address. The competitor artifacts and timings
come from the pinned R72 replay.

| Workload | Cases | ZeroPage R3 bytes / cycles | ZeroPage R76 bytes / cycles | Oscar64 -Os bytes / cycles | Prog8 stock bytes / cycles |
| --- | ---: | ---: | ---: | ---: | ---: |
| Odd constant multiply | 262 | 933 / 1,789,984 | 462 / 198,334 | 349 / 91,383 | 522 / 183,662 |
| Bounded reduction | 33 | 1,474 / 2,883,021 | 674 / 141,708 | 463 / 138,045 | 743 / 396,345 |
| Page-crossing copy | 18 | 488 / 533,799 | 509 / 48,989 | 226 / 105,630 | 373 / 203,431 |

The R76 default multiplier touches two zero-page bytes during the
timed routine. With declared KERNAL scratch it touches eight, the
same count as stock Prog8. The managed build measures 488 PRG bytes
and 181,566 timed cycles, and the other 128,904 cycles across 262
runs cover startup and teardown. It restores all ten borrowed
bytes on normal return. Oscar64 touches six zero-page bytes during
multiplication and still has the largest timing advantage in this
set. Prog8's pinned no_sysinit option saves 73 launcher bytes per
image and keeps the same timed cycles.

[R76 default calibration](round76-calibration.json) ·
[R76 managed calibration](round76-managed-calibration.json) ·
[Pinned comparator replay](matched-calibration-through-round72.md)
