# Word arithmetic with a zero low literal byte

Round 139 specializes private stack-frame addition and subtraction of literal
words divisible by 256. In the binary source ABI, adding or subtracting zero
leaves the low byte unchanged and supplies a known carry/borrow to the high
operation. Load the high byte, perform immediate ADC/SBC with CLC/SEC, put the
result in X, then load the unchanged low byte into A. This avoids the low-byte
math scratch round trip and retains the existing parameter/local offsets.

This is target instruction selection: a 6502 word is a pair of byte operations,
and known operand bits can remove one operation and its temporary traffic.
The earlier Oscar64/Prog8 reference work motivates selecting byte operations
and immediate modes directly rather than treating every word as an opaque
host-sized value. No external compiler implementation is copied.

Only literal words and existing eligible private numeric frame slots qualify.
The existing private-frame and movable-image proofs gate the specialization.
Unknown expressions, nonzero low literals, frame operands and memory/register
observers keep their existing paths. Frames and configured reservations retain
their sizes. Caller-clobbered Y and private scratch contents may differ. Results
in A/X, arithmetic flags and balanced hardware stack remain intact. The normal
D-clear source ABI is required; this does not add a BCD contract.

The assembled prototype improved the stack leaf benchmark by 12 PRG bytes and
1,344 Peddle cycles. The complete current-compiler results, corpus checks and
next candidate are recorded in the Round 139 comparison and verification
reports under `AgentWorking/optimization/`.

| Matched workload | Stack PRG bytes | Stack Peddle cycles | Static PRG / cycles |
| --- | ---: | ---: | ---: |
| Branching accumulator | 269 → 245 | 16,325 → 15,086 | 170 / 9,412 |
| Leaf accumulator | 256 → 244 | 18,701 → 17,357 | 168 / 10,045 |
| Nested update | 540 → 540 | 38,190 → 38,190 | 290 / 16,046 |

The branching stack workload uses 8.9% fewer bytes and 7.6% fewer cycles;
the leaf stack workload uses 4.7% fewer bytes and 7.2% fewer cycles.
All static counterparts remain unchanged. Stack and static variants retain
their frame sizes, hardware-stack peaks, measured software-stack high-water
marks and configured capacities. [Full comparison](optimization/round139-comparison.md)

Four of 323 matched programs shrink and all four run faster, saving 144 bytes
and 2,774 Peddle cycles. The new word correctness fixture accounts for 96 bytes
and 170 cycles; the 322 preexisting programs save 48 bytes and 2,604 cycles.
The baseline uses the frozen R138 compiler and snapshot plus a fresh baseline
run for that new fixture. Every paired source/import hash matches.
All non-code section sizes, zero-page records and label sequences match;
103 module/placement PRGs and 818 sidecars or disk payloads are byte-identical.

Verification passes: 1,024 Zig tests, 14 report tests, 74 assembler section
checks, 208 host language-pass cases, 566 compile-fail, nine runtime-fail and
109 smoke cases. A fresh focused VICE case wraps `$FF5A + $8100` to `$805A`
through an exact-fit four-byte frame at `$C8FF`. The 96 standard demo binaries
are unchanged from R138; no duplicate VICE batch is needed for them.

Native Peddle replay checks 1,048,576 cases: every input word at aligned and
page-crossing bases, covering addition/subtraction of `$8100`, `$FF00` and
zero, compound updates, and a nonzero-low-byte control. A/X/P/SP and the live
software pointers match the baseline, mathematical results match an independent
modulo-word oracle, and no case becomes slower. Observer unit tests preserve
stack, pointer and resident-image fallbacks. The test fixtures use first-class
`memory` declarations and `callconv(.stack)`.
[Native evidence](optimization/round139-native-word-page-math.json),
[hashes and VICE manifest](optimization/round139-word-page-math.json).

The same 321 programs measured before R137 now total 717 fewer PRG bytes and
4,052 fewer Peddle cycles. The two added correctness fixtures are excluded
from this cumulative figure. The original historical Tic Tac Toe sizes remain
20,205 bytes for the application and 50,811 for the pure core; current values
are 7,518 and 3,567. These historical differences include language, source and
ABI evolution and are not attributed to these three passes.
[Controlled resumed-work comparison](optimization/rounds137-139-comparison.md)

The next measured candidate forwards a final scalar assignment directly into
an immediately following return. Two assembled prototypes remove the local
store/reload round trip: 17 bytes and 34–36 cycles for a word, eight bytes and
15–16 cycles for a byte. They match A/X/P/SP, returned values and software
pointers across 262,144 native cases. Before integration, prove the returned
slot is the exact private scalar target, preserve truncation and return width,
retain calls and early-return cleanup, and keep observable layouts unchanged.
[Return-forwarding prototypes](optimization/round139-next-return-forwarding-prototype.json)
