# Matched compiler calibration through R82

The same frozen inputs and output oracle are used for each compiler.
Cycles cover the benchmark routine and its internal calls. PRG size
includes the launcher and load address. Oscar64 and Prog8 figures use
the pinned R72 replay.

| Workload | Cases | ZeroPage R3 bytes / cycles | ZeroPage R82 bytes / cycles | Oscar64 -Os bytes / cycles | Prog8 stock bytes / cycles |
| --- | ---: | ---: | ---: | ---: | ---: |
| Odd constant multiply | 262 | 933 / 1,789,984 | 403 / 157,200 | 349 / 91,383 | 522 / 183,662 |
| Bounded reduction | 33 | 1,474 / 2,883,021 | 664 / 141,054 | 463 / 138,045 | 743 / 396,345 |
| Page-crossing copy | 18 | 488 / 533,799 | 509 / 48,989 | 226 / 105,630 | 373 / 203,431 |

The default ZeroPage routines touch two, two and four zero-page
bytes. Oscar64 -Os touches six, 12 and ten. Stock Prog8 touches
eight, 14 and eight. Prog8's optional no_sysinit profile removes
73 launcher bytes per image and keeps the same timed cycles.

ZeroPage's managed multiplication profile uses 436 PRG bytes and
145,410 timed cycles. The routine touches eight zero-page bytes.
Normal entry and return restore ten borrowed bytes and take
128,904 combined cycles across the 262 cases.

Bounded reduction is within 2.2% of Oscar64 -Os on measured cycles.
The copy takes 53.6% fewer cycles than Oscar64 -Os. Oscar64's
multiplication remains 65,817 cycles ahead of the default ZeroPage
build, and its PRGs remain smaller for all three workloads.

[R82 default measurements](round82-calibration.json) ·
[R82 managed measurements](round82-managed-calibration.json) ·
[Pinned comparator replay](matched-calibration-through-round72.md)
