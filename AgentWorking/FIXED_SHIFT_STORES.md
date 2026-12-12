# Fixed-address word shift stores

Round 103 emits two absolute stores for a word shift whose original
stores share `Y=1` and target adjacent fixed bytes. The low-byte ASL
still feeds the high-byte ROL through carry. TXA overwrites the N/Z
from LDY before any consumer. The control-flow query proves that every
outgoing path kills Y before reading it. It treats all candidate
packets as transparent to Y so one edit cannot rely on a removed kill.

Each indexed store used to read the uncorrected page before writing.
The pass bounds both old dummy addresses and both effective addresses
to ordinary RAM outside the resident image. It preserves low-byte then
high-byte write order and uses the existing standalone layout and
public-entry guards.

| Workload | R102 PRG bytes | R103 PRG bytes | R102 Peddle cycles | R103 Peddle cycles |
| --- | ---: | ---: | ---: | ---: |
| Matched odd-constant multiply, 262 inputs | 319 | 317 | 120,389 | 119,341 |
| Managed-scratch multiply, 262 inputs | 355 | 353 | 107,289 | 106,241 |
| Word-store streaming regression | 404 | 402 | 562 | 558 |

The matched multiply saves four cycles per input. Its two timed
zero-page bytes, eight resident working bytes and four peak stack bytes
match R102. The managed version retains eight timed zero-page bytes,
12 resident working bytes and six peak stack bytes. It restores all
ten claimed zero-page bytes in every input case. Bounded reduction and
page-cross copy reproduce their R102 binaries and timings.

Across 302 builds, only the word-store streaming regression changes.
All 103 module and placement controls are byte-identical. All 302
builds retain their labels, non-code section sizes and physical
zero-page allocations. All three tic-tac-toe layouts are byte-identical
and reproduce their 42 Peddle assertions and cycle counts.

The native bus replay exercises all 65,536 input words at four
destination pairs, including crossings on the low and high stores.
It checks 524,288 eliminated RAM reads, both ordered writes, CPU
state after the next Y kill and the four-cycle saving. The compiler
passed 988 compiler and runner tests, 849 host cases, 74 section-marker
checks, 96 demos, two sample apps and eight report tests. VICE ran
139 fresh steps across the new kernel and 16 prior focused cases.
The 97 standard and 36 other focused inputs matched saved VICE runs.

[Build verification](optimization/round103-build-verification.json) ·
[Per-program deltas](optimization/round103-comparison.md) ·
[Native bus replay](optimization/round103-native-shift-stores.json) ·
[Calibration](optimization/round103-calibration.json)

Oscar64's saved odd-multiply output uses direct stores for the other
fixed result bytes too. A second hand-assembled candidate changes
eight more stores while keeping their Y setup. It keeps the 317-byte
PRG and reduces the 262-input total from 119,341 to 117,245 cycles.
Production selection needs a reaching-Y proof across the add/subtract
tails and the same ordinary-RAM dummy-read bound for each store.

[Next multiply prototype](optimization/round103-direct-store-prototype.json) ·
[Oscar64 assembly](../build/compiler-calibration-agent/artifacts/oscar64-size/odd_constant_multiply/workload.asm)
