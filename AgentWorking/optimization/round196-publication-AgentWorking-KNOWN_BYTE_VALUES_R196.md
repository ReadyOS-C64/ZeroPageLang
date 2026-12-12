# Round196: known byte values and neutral logical operations

The late backend tracks A/X/Y constants within a basic block. With A=0,
ORA/EOR operand becomes LDA operand; with A=255, AND operand becomes LDA operand.
The operand and addressing mode stay identical. Every actual memory read is
retained, including MMIO, numeric indexed and canonical indirect reads. Reverse
source-aware liveness then removes dead pure A producers. No data allocation,
parameter width, source artifact or language syntax changes.

| Same-source benchmark | PRG bytes | Aggregate Peddle cycles | Fewer cycles |
|---|---:|---:|---:|
| Masked static | 282→280 | 1,263,785→1,242,345 | 1.696% |
| Masked stack | 317→315 | 1,570,695→1,549,255 | 1.365% |

Each saves two cycles per call. Both conventions remain measured over all450
sampled calls per compiler. The original fourteen profiles and four retained
parameter profiles are byte-identical. Working RAM stays26/24B for masked
static/stack, hardware peaks6/8B, and stack written high-water4B inside its256B
reservation. ZP use, reservations and all other measured memory metrics agree.

Seven of345 corpus programs shrink17B and save58 measured cycles:

| Fixture, relative to tests/fixtures/emu/lang/pass/ | Bytes | Cycles |
|---|---:|---:|
| apps/spreadsheet_numbers | -1 | -24 |
| optimization_reference/stack_reverse_literal | -1 | -2 |
| parity/abi/stack_expression_values | -2 | -2 |
| parity/abi/stack_return_forwarding | -2 | -2 |
| parity/scalars/bitwise_shifts | -6 | -20 |
| parity/scalars/operator_precedence_extra | -2 | -4 |
| parity/unit_lowering/optimization_direct_operands | -3 | -4 |

Actual instruction traces account for46 cycles; improved branch-page placement
in bitwise_shifts contributes12. Indexed-page effects contribute zero. The
spreadsheet helper drops TXA when X is known zero, retaining the actual high
quotient read as LDA instead of ORA. No measured image grows. Common321 exact
source-input R137–196 totals are -5,801B/-76,803cy; the345-program round total
must not be added wholesale to that smaller common set.

Constant facts reset at labels, calls, barriers and unknown/source boundaries.
Register transfers, wrapping INX/DEX/INY/DEY, immediate logic and accumulator
ASL/LSR can supply facts. ADC/SBC and carry-dependent rotates remain unknown.
Removal closes each candidate's own backedge kill and checks its entire write
mask, including carry/overflow where applicable. Source publications, physical
stack operations and real register/flag consumers remain. Pure immediate ADC
may disappear only when every output is killed by real later instructions.
Module/public/placement, image and hardware observer gates stay in force.

Verification passed:

- 1,365 Zig tests,14 report tests and170 targeted tests.
- Full host suite:230 language passes,571 expected compile failures,nine
  expected runtime failures,109 smoke cases;74 section-marker fixtures.
- 417,792 freshly executed source pairs across six retained/masked domains:
  139,264 changed and278,528 unchanged. Each domain covers every word seed at
  count1 and16 edge seeds at every byte count, with four rotating SP contexts.
- The source proof reuses the exact R193 strong binary and source, retaining raw
  A/X/Y/P/SP, every source publication/read point/full word, RAM, ports, active
  frames and all hardware bytes/events. Existing real JSR return-address
  identity normalization remains; no private-Y or hardware-lifetime relaxation
  is added or needed this round.
- 2,162,688 primitive pairs:33 families, every byte/status pair per family,
  four rotating SP contexts (not a full SP Cartesian product). Actual production
  assembly is executed. All raw registers/flags/SP and256 hardware bytes agree;
  no CPU writes are allowed. Ordered actual data-read callbacks agree. A fake
  read-to-clear MMIO device also checks read count and final device state.
  Absolute indexed families cover page crossing; indirect-X samples two safe
  pointer slots rather than claiming all pointer layouts.
- Sixteen independent static negatives/four positive controls and three runtime
  negatives reject wrong facts, missing physical read points, corrupt unread
  formal high bytes and a real omitted MMIO read even with equal final CPU.
- Sixty benchmark and seven complete changed-corpus paired instruction traces.
- Four VICE steps across the matched masked static and stack sources, with
  normal interrupts and independent expected integer results.
- 103 module/placement PRGs and818 module/disk sidecars remain identical.

Pinned Peddle's PLA dummy-read callback gap remains outside physical-bus
coverage claims; vendored emulator code is unchanged. Host compilation latency
was not measured this round. There is no competitor ranking claim.

The exact R195 baseline compiler is
`1b969792ceeb7bf97f1c767807ce6865fa886dfeb4c84ff494e7fed5bada8aa8`.
The measured and installed R196 compiler is
`8ba54e4f54414e81b195621ab5ce8ec8683c7d58b8622f27a623af7ead6732ae`.
Evidence: [record](optimization/round196-known-byte-values.json),
[comparison](optimization/round196-comparison.md),
[implementation](optimization/round196-implementation.patch).
