# Round198: general dead CPU results

The final backend pass removes a pure instruction only when every register and
physical status bit it writes dies before a real or source-level consumer.
It closes the candidate's own loop-backedge kill and every later deletion before
querying an earlier producer. Memory and stack operations, SP reads/writes,
mode/control barriers and NOP remain. Public/module/placement, inline-assembly,
image and hardware observer guards remain; effective frame artifacts govern
private stack proof. No language, calling convention or allocation changes.

Twelve of345 corpus programs shrink26B and save821 measured cycles:

| Fixture under tests/fixtures/emu/lang/pass/ | Bytes | Cycles |
|---|---:|---:|
| apps/spreadsheet_numbers | -2 | -24 |
| integration/tictactoe_core | -1 | -252 |
| optimization_reference/affine_reduction | -2 | -6 |
| optimization_reference/counted_struct_byte_copy | -3 | -8 |
| optimization_reference/literal_pointer_io | -3 | -4 |
| optimization_reference/scalars_tictactoe_core | -1 | -268 |
| optimization_reference/stack_reverse_literal | -2 | -2 |
| optimization_reference/zero_page_tictactoe_core | -1 | -245 |
| parity/abi/stack_direct_byte_conditions | -3 | -4 |
| parity/arrays_for_switch/for_loops | -2 | -2 |
| parity/scalars/bitwise_shifts | -4 | -4 |
| parity/scalars/operator_precedence_extra | -2 | -2 |

Actual traces explain812 instruction cycles and nine net branch-page cycles.
The scalar tic-tac-toe variant gains16 branch-page cycles; its ZP variant loses
seven through layout, while still saving245 overall. Indexed-page effects are
zero. No measured program grows. These small code savings come from LDX/LDY,
DEY/INY and CMP/CPX results; the broader arithmetic/shift/flag families have
primitive coverage without a claimed production gain this round.

All20 calling profiles are byte-identical. Both static and stack conventions,
original14, retained4 and masked2 stay in the matrix. R197 benchmark values and
memory usage remain current; no calling benchmark speedup is claimed for R198.
Working data, ZP use, hardware peaks, software high-water and reservations stay
equal throughout the measured corpus. The saving is resident code. Common321
exact-input R137–198 totals:-5,831B/-77,630cy, distinct from the345 round totals.

An independent checker allows only an explicit list of pure NMOS instructions,
replays full-output source-aware def/use in reverse order and rejects any
missing physical memory/stack operation. Source publications still consume
complete values in their declared registers. A dead arithmetic operation must
lose A, C, N, Z and V to actual later definitions; decimal-mode arithmetic is
never approximated to justify deletion. Live comparisons, PHP/status readers,
source events, unknown boundaries, labels/cycles and all exits retain demands.

Verification passed:

- 1,376 Zig tests,14 report tests and160 targeted tests.
- Full host suite on both measured and rebuilt final Debug compiler:230 language
  passes,571 expected compile failures,nine expected runtime failures,109 smoke
  cases.74 section-marker fixtures pass.
- 1,900,544 fresh primitive pairs:29 families, every byte/status input pair and
  four rotating SP contexts including wrap (not a full SP Cartesian product).
 26 opcode families cover immediate loads/logic/arithmetic/comparisons, copies,
  index updates, accumulator shifts/rotates and flag definitions. Real cleanup
  definitions kill all removed outputs. A chain, retained owned store and
  retained read-to-clear MMIO read complete the grid. Independent endpoint
  A/X/Y/P/SP, full hardware page, owned bytes and all exposed data read/write
  events agree; arbitrary decimal status inputs are included.
- 32 independent static negatives/26 positive controls. A runtime negative
  omitting an unused read-to-clear access fails on physical events/device state
  despite equal final CPU. No register or hardware masking is used.
- Sixty benchmark and twelve complete changed-corpus paired instruction traces.
- Exactly487,424 prior R197 strong source pairs transfer over all20 unchanged
  PRG/assembly/label images and complete maps except output path. Every prior
  proof/input hash is checked; the intentionally changed pipeline is compared
  to its immutable R197 archive and exact before backup. Zero fresh source
  pairs are claimed for this transfer; current calibration/traces run separately.
- Two VICE steps execute all four original golden assertions, expressed as
  ordinary typed conditions, in a shrinking literal-pointer IO variant with
  normal interrupts. Other converted main variants did not shrink and were
  stopped before VICE; they are not reported as changed-source VICE coverage.
- 103 module/placement PRGs and818 module/disk sidecars remain identical.

Three assembly tests expected dead outputs. Affine tests now expect the removed
CPX and overwritten Y initializer. The byte arithmetic-selection test now writes
both results to volatile RAM so it still tests selected arithmetic. These are
test-only edits. They change Debug compiler identity, so the final compiler
reruns the full host suite and regenerates all365 measured corpus/profile
images with exact PRG/assembly/label equality and complete maps except output
path. Dependency-module fixture arguments come from the actual host runner.
The published after snapshot names these final artifacts and compiler identity;
original measurements retain their actual binary identity.

Measured R197 baseline:
`ea3386c6f7827e4f2c87c67c8670aede73cf7fed42fc45cdcba957fe6741b8b9`.
Measured R198 compiler:
`d03f1a30b53ab3e7367d3aa5460e3417583b60678ef622ec0b109179d5643b99`.
Installed final R198 compiler, bound by all365 emission comparisons:
`169e24fcffd8726e887f3c169617ea3dacbe530a27eb6510d98faa2e1e2fc32e`.

Pinned Peddle's PLA dummy-read callback gap stays outside physical bus coverage;
vendored emulator code is unchanged. Host compilation latency was not measured.
There is no competitor ranking claim. Oscar64's backwards required-result
analysis informs the technique; source events and private-image gates are
ZeroPage-specific obligations.

Evidence: [record](optimization/round198-dead-cpu-results.json),
[comparison](optimization/round198-comparison.md),
[implementation](optimization/round198-implementation.patch).
