# Direct operands for private stack byte arithmetic

Round 138 selects immediate or frame-relative operands for byte addition and
subtraction, including compound updates. Previously the emitter loaded the RHS,
wrote it to frame math scratch, loaded the LHS, and read scratch back. A literal
or a stable private scalar slot can feed ADC/SBC directly. Calls, computed RHS
expressions, unknown slots, externally visible frames and memory/register
observers retain general evaluation. A computed expression can still contain
an eligible inner operation. This introduces no language syntax or flags.

The target-aware lesson is to select real 6502 operand modes before allocating
traffic for virtual temporaries. Oscar64's pinned `NativeCodeGenerator.cpp`
selects immediate ADC operands in `LoadConstantToReg`; Prog8's pinned
`optimizeUnneededTempvarInAdd` removes a store/load/add scratch round trip.
ZeroPage applies this principle during typed frame emission, with its own
observer and operand-stability proofs. Research copies are in
`build/optimization-research/`, pinned by the existing manifests.

Only numeric byte parameters, locals and hidden slots within the live frame
qualify. Literal integers and characters use their existing byte representation.
The emitter retains CLC/SEC, arithmetic order and A results. It adds no hardware
stack traffic and does not change frame layouts or configured reservations.
Y is caller-clobbered; private math scratch need not receive the staged RHS.
Ordinary source arithmetic retains the D-clear ABI.

| Workload | PRG bytes before → after | Peddle cycles before → after |
| --- | ---: | ---: |
| Stack main loop | 125 → 109 | 350 → 260 |
| Static caller, byte stack helper | 140 → 132 | 166 → 151 |
| Stack caller, byte stack helper | 218 → 210 | 302 → 287 |
| Recursive stack demo | 303 → 295 | 1,061 → 1,001 |
| New arithmetic correctness fixture | 700 → 636 | 1,040 → 903 |

Eleven of 322 matched builds shrink and all eleven run faster, saving 256 PRG
bytes and 1,055 Peddle cycles. The baseline is the frozen Round 137 compiler
and snapshot, plus a fresh replay of the new fixture using that compiler.
All paired source/import hashes match. On the 321 existing programs alone,
this pass saves 192 bytes and 918 cycles. Across R137 and R138 that common
corpus saves 669 bytes and 1,448 cycles. These are corpus sums.
[Complete comparison, including static/stack benchmarks](optimization/round138-comparison.md)

All six existing ABI benchmarks match R137. Their arithmetic kernels are words;
the byte operations in their harnesses use static frames. This pass makes no
claim of improving those word kernels. Their static frame sizes, hardware
stack depth, software stack high-water marks and reservations are recorded.
All non-code section sizes and zero-page records match, as do all 103 saved
module/placement PRGs and 818 DLL sidecars or disk payloads. Label sequences
remain unchanged.

The full host suite passes: 207 language-pass, 566 compile-fail, nine
runtime-fail and 109 smoke cases. The 1,022 Zig tests, 14 report tests and
74 assembler section checks pass. All four changed standard demos pass VICE.
Native Peddle verification covers 525,824 differential executions: every byte
operand pair for add, subtract, compound updates and computed expressions at
both aligned and page-crossing frame bases, plus every byte for literal,
character and self-subtraction cases. Results, A/X/P/SP and restored pointer
bytes agree with the baseline; no tested pair is slower. Unit checks preserve
the fallback for stack, zero-page and resident-image observers, and evaluate
call operands before loading the LHS.
[Native results](optimization/round138-native-byte-math.json),
[artifact hashes and VICE manifests](optimization/round138-byte-math.json).

Historical size context remains separate: Tic Tac Toe is 7,518 bytes compared
with its saved original 20,205-byte image. Language, source and ABI changes
between those points prevent attributing that difference to these passes.
The fresh per-round comparisons above are the controlled optimization evidence.

The next assembled prototype handles word constants whose low byte is zero.
Only the high byte needs arithmetic, eliminating the low-byte math scratch
round trip. The stack leaf benchmark saves 12 PRG bytes and 1,344 Peddle cycles,
with identical result and A/X/P/SP at its assertion hook. Prove every word value,
carry/borrow, high-byte wrap and observer fallbacks before integration.
[Next prototype](optimization/round138-next-word-page-prototype.json)
