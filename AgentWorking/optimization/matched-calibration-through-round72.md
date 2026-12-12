# Matched compiler calibration through R72

The same frozen benchmark routines run under the same Peddle protocol.
Each compiler reads identical input bytes and must match the independent
output oracle. Cycle totals cover the benchmark routine and its internal
calls. PRG sizes include the launcher and the two-byte load address.

| Workload | Cases | ZeroPage R3 bytes / cycles | ZeroPage R72 bytes / cycles | Oscar64 -Os bytes / cycles | Prog8 stock bytes / cycles |
| --- | ---: | ---: | ---: | ---: | ---: |
| Odd constant multiply | 262 | 933 / 1,789,984 | 491 / 226,630 | 349 / 91,383 | 522 / 183,662 |
| Bounded reduction | 33 | 1,474 / 2,883,021 | 676 / 141,810 | 463 / 138,045 | 743 / 396,345 |
| Page-crossing copy | 18 | 488 / 533,799 | 509 / 48,989 | 226 / 105,630 | 373 / 203,431 |

Oscar64 -O3 matches -Os on multiplication and reduction. Its copy
uses 238 bytes and 102,084 cycles. The pinned Prog8 no_sysinit profile
saves 73 launcher bytes per image and has the same timed results as
stock. The native harness shims the fixed Prog8 launcher ROM calls
outside the timed benchmark routine.

ZeroPage touches two, two and four zero-page bytes respectively in
the timed routines. Oscar64 -Os touches six, 12 and ten. Stock Prog8
touches eight, 14 and eight. The R72 replay reproduces 1,252 saved
competitor case timings and all twelve footprint records. It also
runs 313 matching ZeroPage cases. The multiplication calibration has the
largest remaining cycle gap in this set. Its emitted word shift
bridges repeatedly transfer the high byte through A.

[Frozen R3 measurements](../../build/compiler-calibration-agent/zeropage-measurements.json) ·
[R72 ZeroPage measurements](../../build/opt-after/round72/calibration/measurements.json) ·
[Replayed comparator measurements](../../build/opt-after/round72/competitor-replay.json) ·
[Pinned tool and source details](../../build/compiler-calibration-agent/REPORT.md)
