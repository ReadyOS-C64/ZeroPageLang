# Size and target memory through R68

The November 9 R3-before baseline and R68 have matching inputs for 239
original programs. Their PRGs total 296,968 → 266,486 bytes, a reduction
of 30,482 bytes (10.3%). Of those, 122 shrank, 110 held their size, and
seven grew. The R67-to-R68 round alone saves 322 bytes across 51 of 301
programs and preserves all 301 zero-page layouts and all 103 saved module
and placement binaries.

| Same-source program | PRG R3 → R68 | Reduction |
| --- | ---: | ---: |
| Full Tic Tac Toe | 9,866 → 7,518 B | 23.8% |
| Idiomatic Tic Tac Toe | 9,890 → 7,677 B | 22.4% |
| Tic Tac Toe core | 6,767 → 4,013 B | 40.7% |
| High-level buffered greeting | 2,247 → 1,906 B | 15.2% |

The full game occupies 9,868 → 7,520 bytes of image plus four fixed
zero-page bytes. Function code drops from 9,516 to 7,136 bytes and
compiler scratch drops from 18 to 16 bytes. Static frames stay at 243
bytes and are already in the image. The high-level buffered greeting owns
3,024 outside-image buffer bytes and six fixed zero-page bytes in both
builds. Including those gives 5,275 → 4,934 bytes (6.5%). The current
full-game and buffered-greeting PRGs match their R63 artifacts exactly.

| Core configuration | Loaded image | Claimed zero page | Restore snapshot in image | Image + zero page | Peak hardware stack |
| --- | ---: | ---: | ---: | ---: | ---: |
| R3 default | 6,765 B | 4 B | 0 B | 6,769 B | 15 B |
| R68 default | 4,011 B | 4 B | 0 B | 4,015 B | 14 B |
| R68 KERNAL / scratch | 4,022 B | 8 B | 4 B | 4,030 B | 16 B |
| R68 KERNAL / scalars | 3,696 B | 46 B | 42 B | 3,742 B | 16 B |

The default core retains 237 bytes of static frames and cuts resident
scratch from 10 to 4 bytes. The scalar policy trades 42 additional
zero-page bytes and two extra peak stack bytes for 273 fewer combined
image and zero-page bytes versus R68 default. It saves and restores the
42 borrowed bytes on normal entry and return. Scratch-only costs 15
combined bytes versus default. Both policy differences compare current
source configurations. R68 saves 32 image bytes per policy versus R67,
with the same claims, restore snapshots and measured stack peaks.

| Calibration workload | PRG R3 → R68 | Resident working data in image | ZP bytes touched | Peak added hardware stack | Timed CPU cycles |
| --- | ---: | ---: | ---: | ---: | ---: |
| Odd constant multiply | 933 → 500 B | 40 → 8 B | 2 → 2 | 8 → 7 B | 1,789,984 → 229,774 |
| Bounded reduction | 1,474 → 676 B | 48 → 28 B | 2 → 2 | 6 → 5 B | 2,883,021 → 141,810 |
| Page-crossing copy | 488 → 509 B | 32 → 24 B | 2 → 4 | 6 → 6 B | 533,799 → 48,989 |

Loaded images exclude the two-byte PRG header and include resident data
and restore snapshots. Each program loads separately. Core stack peaks
come from Peddle runs through the pass hook. They exclude IRQ, ROM and
post-pass cleanup. These measurements cover the named programs. Suite-wide
software-stack and heap high-water usage remain unmeasured.

[Same-source sizes](round3-before-to-round68.md) ·
[Fresh core stack and map proof](round68-core-memory.json) ·
[Full-game map proof](round47-tictactoe-memory.json) ·
[Buffer accounting](overall-memory-through-round40.md) ·
[R3 calibration](../../build/compiler-calibration-agent/zeropage-measurements.json) ·
[R68 calibration](../../build/opt-after/round68/calibration/measurements.json)
