# Absolute stores with a known Y

Round 104 uses a reaching literal Y to replace `STA abs,Y` with
`STA abs` at the same effective address. The scan follows immediate LDY
and wrapping INY/DEY within a straight-line code region. Alternate entries,
calls and unknown Y effects clear the fact. The rewrite keeps Y setup,
all CPU flags and the order of writes. It removes an indexed dummy read
only when both bus addresses lie in ordinary RAM outside the resident
image. The standalone layout and public-entry guards also apply.

| Workload | PRG bytes | R103 Peddle cycles | R104 Peddle cycles |
| --- | ---: | ---: | ---: |
| Odd constant multiply, 262 inputs | 317 | 119,341 | 116,721 |
| Managed-scratch multiply, 262 inputs | 353 | 106,241 | 103,621 |
| Bounded reduction, 33 inputs | 635 | 128,592 | 128,394 |

The multiply pass converts ten stores per run. The original prototype
covered eight. The last two publish the masked result. Bounded reduction
converts six stores per run. Page-cross copy reproduces its prior binary
and timing. The managed multiply restores ten claimed zero-page bytes
on all inputs with the same working storage and peak stack use.

Across 302 builds, four PRGs change and save 17 cycles in total. Every
image keeps its size, labels, non-code section sizes and zero-page
allocation. All 103 module and placement controls and the three
tic-tac-toe layouts reproduce their previous binaries.

Native Peddle replay checks all 256 Y values and all 256 stored bytes
at four bases. All 262,144 pairs preserve CPU state and write the same
byte to the same address. Each removes one RAM read and one cycle.
The final compiler passes 990 compiler and runner tests, 849 host
cases, 74 section checks, 96 demos, two sample apps and eight report
tests. VICE ran 236 fresh steps across the new multiply check and 28
changed prior focused inputs. The 97 standard and 25 other focused
inputs matched saved VICE runs.

Four end-to-end assembly assertions now expect the same ordered writes
with absolute operands. The host runner passed against the exact
compiler later used by the green unit run.

[Build verification](optimization/round104-build-verification.json) ·
[Per-program deltas](optimization/round104-comparison.md) ·
[Native replay](optimization/round104-native-known-index-stores.json) ·
[Calibration](optimization/round104-calibration.json)

Two Y initializers in the matched multiply become dead after this pass.
The assembled removal prototype saves four bytes and another 1,048
cycles. The exact R105 compiler and measurement baselines are saved.
[Dead index prototype](optimization/round104-dead-index-prototype.json)
