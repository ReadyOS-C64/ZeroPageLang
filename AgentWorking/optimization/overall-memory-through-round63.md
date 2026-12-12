# Size and target memory through R63

The November 9 R3-before baseline and measured R63 build have matching input
hashes for all 239 original programs. Their PRGs total 296,968 → 266,781 bytes,
a reduction of 30,187 bytes (10.2%). Of the 239 programs, 122 shrank, 110 held
their size, and seven grew. Each program loads separately.

| Program | PRG before | PRG R63 | Reduction |
| --- | ---: | ---: | ---: |
| Tic Tac Toe | 9,866 | 7,518 | 23.8% |
| Idiomatic Tic Tac Toe | 9,890 | 7,677 | 22.4% |
| Tic Tac Toe core | 6,767 | 4,058 | 40.0% |
| High-level buffered greeting | 2,247 | 1,906 | 15.2% |

The full Tic Tac Toe app's loaded image plus four fixed zero-page bytes
falls from 9,868 to 7,520 bytes. Its resident static frames remain at 243
bytes, scratch drops from 18 to 16 bytes, and function code falls from 9,516
to 7,136 bytes. The high-level greeting still owns 3,024 outside-image buffer
bytes and six fixed zero-page bytes. Including both gives 5,275 → 4,934 bytes
(6.5%). The default game core's resident frames remain at 237 bytes, scratch
falls from 10 to 4 bytes, and its measured hardware-stack peak falls from
15 to 14 bytes through the Peddle pass hook.

| Current game core policy | Loaded image | Claimed ZP | Restore snapshot in image | Image + ZP | Peak hardware stack |
| --- | ---: | ---: | ---: | ---: | ---: |
| Default | 4,056 | 4 | 0 | 4,060 | 14 |
| KERNAL / scratch | 4,067 | 8 | 4 | 4,075 | 16 |
| KERNAL / scalars | 3,741 | 46 | 42 | 3,787 | 16 |

The scalar policy saves 273 bytes of combined image and zero page compared
with default. It uses 42 additional zero-page bytes, which are snapshotted in
the image and restored on normal return. Scratch-only costs 15 combined
bytes. The five app and core PRGs match their R47 memory proof byte for byte.

## Matched calibration workloads

| Workload | PRG R3 → R63 | Resident working bytes in image | ZP bytes touched | Peak added hardware stack | Timed CPU cycles |
| --- | ---: | ---: | ---: | ---: | ---: |
| Odd constant multiply | 933 → 579 | 40 → 8 | 2 → 2 | 8 → 7 | 1,789,984 → 265,930 |
| Bounded reduction | 1,474 → 676 | 48 → 28 | 2 → 2 | 6 → 5 | 2,883,021 → 141,810 |
| Page-crossing copy | 488 → 509 | 32 → 24 | 2 → 4 | 6 → 6 | 533,799 → 48,989 |

R63 alone saves 90 bytes on odd multiplication, split into 78 code bytes
and six two-byte private parameter cells. The timed run still touches two
zero-page bytes and adds seven hardware-stack bytes at peak. The 297-program
R62-to-R63 corpus comparison saves 42 bytes across two fixtures. All physical
zero-page layouts and all 103 saved module and placement control PRGs match.

Loaded image bytes exclude the two-byte PRG load-address header. Resident
working data and restore snapshots in the image are already included. Claimed
zero page comes from the map and default pointer conventions. Calibration
zero-page figures come from CPU accesses across the supplied cases. Stack
figures are scoped to the measured runs. Shared C64 workspace, IRQ and ROM
stack, and suite-wide software-stack and heap high-water usage have no
cumulative measurement here. Configured arena capacity is tracked separately.

Evidence includes [same-source sizes](round3-before-to-round63.md),
[R63 changes](round63-comparison.md), [R63 corpus checks](round63-corpus-invariants.json),
[app maps and core stack proof](round47-tictactoe-memory.json),
[earlier buffer accounting](overall-memory-through-round40.md),
[R3 calibration](../../build/compiler-calibration-agent/zeropage-measurements.json),
and [R63 calibration](../../build/opt-after/round63/calibration/measurements.json).
