# R174: cheaper shifts with a known zero high byte

R174 specializes a general AX word shift when X is locally proved zero.
ASL/TAY/BCC/INX replaces ASL/TAY/TXA/ROL/TAX/TYA, saving one byte and four or
five cycles. The compiler requires C/N/Z dead on every continuation. A/X/Y,
other flags, SP, all memory events and source assignment values stay identical.
This does not change source syntax, memory policy, parameter calling conventions
or allocation.

| Original primary workload | R173 → R174 bytes | Peddle cycles R173 → R174 | Cycle reduction |
| --- | ---: | ---: | ---: |
| Static nested | 317 → 316 | 2,260,053 → 2,208,565 | 2.28% |
| Stack nested | 411 → 410 | 3,464,976 → 3,413,488 | 1.49% |

Both nested matrices save 51,488 cycles. Default static nested is 312 bytes /
2,606,317 cycles (the same cycle saving); default stack nested matches primary
stack. Static branch/leaf stay 329/249 bytes and 1,520,053/1,191,365 cycles;
stack branch/leaf stay 346/279 and 1,633,029/1,497,375. Default static branch/
leaf and both expression-chain profiles also match R173. All fourteen original
source hashes remain. Resident working RAM, ZP, software/hardware stack
allocations, reservations and actual writes are unchanged.

Independent instruction traces account for the complete gain. Source helper
inputs are loop indices zero through count−1. The replacement removes eight
fixed cycles, adds a two/three-cycle BCC and executes INX only when input≥128.
Savings are therefore `4*count + min(count,128)`. At counts 0/1/255 they are
0/5/1,148 cycles. All other timing categories, including page penalties in these
benchmarks, match. The raw matrix separately covers the inserted BCC crossing
a page, which reduces the best case gain from five to four cycles.

The saved 344-program corpus has two smaller programs, totaling four bytes /
255 cycles saved. No program grows or slows. Original 321-program R137–174
cumulative savings are 4,718 bytes and 64,142 cycles. These short corpus totals
are kept separate from the long-running benchmark matrices.

## Eligibility and ABI

A straight-line local reaching definition must prove X zero. Labels, different
scopes, calls, unknown effects or an X write invalidate that fact. The six-op
window must have no interior control entry or source/debug event. The CFG proof
keeps all outputs live at calls, returns and unsupported boundaries, and checks
both sides of conditional flow. It cannot rely on flag definitions removed by
another candidate packet. Unknown X or live C/N/Z retains the original packet.

New labels use `zeropage_shift_high_zero_N_done`, a counter independent of source
if/while and helper labels. Every old label remains. Fixed placements, modules/
DLLs and physical image/hardware-stack observers retain conservative fallback.
An exported function can use the pure register rewrite without a private-input
assumption when the actual packet qualifies and the boundary proof succeeds.

An actual exported byte-to-word shift/add source is retained separately as a
control: it currently lowers to ASL/PHA/TXA/ROL/TAX/PLA and stays byte-identical
at 120 bytes. All 65,536 AX-context seeds pass its independent `2*byte+1` oracle
and raw ABI check. This form is not optimized by R174. Its old temporary hardware
stack write makes extending the proof a distinct next step; do not hide that
memory difference behind a broad inactive-stack mask.

## Verification and history

Nine unit tests bring the total to 1,202 Zig tests, with fourteen report tests.
They cover live flags/status snapshots, both CFG continuations, raw return
flags, real callee X clobber plus a later reload, unknown/high-nonzero X, interior
labels/records, V preservation, adjacent packets, public function shape and
physical observers/collisions. Full host coverage remains 229 language pass /
571 compile-fail / 9 runtime-fail / 109 smoke; 74 section fixtures pass.

The independent Python audit recognizes every changed packet and exact new
branch/label, proves the old reaching zero X and C/N/Z demand through the old
CFG, and checks every other instruction/data/label plus retained allocation
geometry. Native checks retain source-local assignment values, initialized
locals, parameters, returns, exact generic JSR/RTS state, callers and ordinary
RAM. Six corruptions must fail: two source assignment changes despite equal
result/ABI/I/O and four X/flags/increment proof changes.

Actual production-pass raw output has 41,943,040 fresh paired executions: five
8,388,608-case matrices for double, adjacent quadruple, live-C, live-N/Z and
unknown-X. They cover every AX context, eight incoming status combinations
including D, four Y edges and four code bases. They check exact A/X/Y/P/SP,
hardware-stack bytes, no target writes, one input read and an independent word
oracle. Source ABI tests remain D-clear; raw shifting includes 20,971,520 D-set
pairs without claiming decimal arithmetic support for the language.

Of 6,397,952 compiler/source/ABI input domains, 557,056 changed-image pairs are
freshly executed and 5,840,896 unchanged domains transfer their saved R173
oracle only after exact image, assembly, symbol, source-plan and input-protocol
identity. Prior logs, plans, metadata and actual images are checked against
immutable SHA inventories. These are separately reported, never counted as new
Peddle execution. Adding the 65,536 fresh exported-source control gives
42,565,632 fresh raw/source/control pairs this round. Sixteen original-main,
twelve boundary and fifteen timing pairs remain additional checks. Focused
VICE passes. Every report and source snapshot is frozen and replayable.

Host Debug asm compilation medians rise about 3.83% for primary static nested
and 5.15% for primary stack nested in these local samples; controls are roughly
flat. The pass adds a graph/CFG analysis. Alternating measurements, dispersion
and concurrent-load limits remain in the raw evidence; target cycle gains are
independently measured.

Reference lesson: Oscar64's pinned NativeCodeGenerator.cpp checks required C/Z
state before treating shifts/rotates as unused (roughly lines 1,020–1,080) and
propagates branch flag demand (around 1,210–1,250). Prog8's pinned AsmOptimizer.kt
warns that load removal before a branch requires the right CPU flag provenance
(around 610–630). Use register facts and flag demand together; matching algebra
alone is insufficient. Pins remain Oscar64 443e3232275d43e02928c5f39681ccf4186afeb8
and Prog8 f5981a9817b8c855ebb82478cee968001b3aa4cd. No upstream code is copied.

Before compiler: R173 `76cc37e1b03143c6e83ae51b4872780f39beb5e74225632040020adef03df6e7`.
After compiler: R174 `58a0dddb125c12b1af9d5b956fca688ca7d1db939c1d07e736605029b4f0fc99`.
Raw artifacts: `build/opt-after/round174/`. Durable report/harness/patch snapshots:
`AgentWorking/optimization/round174-*`, alongside the earlier separate prototype.

Next measure the PHA/PLA shift form in exported functions. A first rewrite
can keep both PHA/PLA and replace only TXA/ROL/TAX with BCC/INX: the packet
stays six bytes and may save two or three cycles, preserving every actual
temporary-stack write/read and SP transition. PLA restores the original N/Z,
so only C needs a dead-output proof. This is not a shipped gain. Removing the
stack pair itself could later save two bytes / nine or ten cycles but requires
a precise proof for its omitted temporary byte; do not broaden memory masks. Per-store backward liveness and safe C64 effect summaries remain queued.
