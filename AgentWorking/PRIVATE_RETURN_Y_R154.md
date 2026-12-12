# R154: borrow Y across unobserved private returns

The word-save pass now follows a bounded private call graph. A function is
eligible only when its original complete body never consumes Y and each
callee has the same proven property. Its returned Y must be overwritten at
every call site, or flow through another Y-independent private caller whose
returned Y is also unobserved. The proof reaches a concrete overwrite; roots
never acquire a dead-return fact. Recursive effect cycles and unknown callees
do not establish the property.

Every new Y read is dominated by that bridge's own TAY. High-byte loads or TXA
overwrite TAY's N/Z before use; TYA refreshes the same low-byte N/Z as PLA.
Carry, overflow and decimal behavior retain the original high operation.
Ordinary operands, complete image/control layout and physical-stack observer
checks remain. Entirely static policies can use the pass; software stacks,
stack/auto policies, modules, placements and additional exports keep fallback.
Frames, parameters, root symbols and return registers do not move or change.

All incoming calls count, including callers whose code is otherwise unused.
Cross-scope jumps, interior entries, unsectioned aliases and implicit fallthrough
prevent a private-return fact. The alias/fallthrough regression failed during
the implementation audit and is now explicitly rejected. Function summaries
require an explicit terminal instruction and exclude nonordinary SP writes.
The final guarded compiler reproduces all initially measured calling images;
all final verification was repeated after the guard was added.

| Primary workload | R153 → R154 aggregate cycles | Fewer cycles | PRG bytes | Lifecycle hardware peak |
| --- | ---: | ---: | ---: | ---: |
| Static branching, 257 cases | 1,576,451 → 1,540,151 | 2.30% | 341 → 341 | 7 → 6 |
| Static leaf, 225 cases | 1,826,995 → 1,730,515 | 5.28% | 299 → 299 | 5 → 4 |
| Static nested, 225 cases | 3,719,172 → 3,526,500 | 5.18% | 421 → 421 | 7 → 6 |
| Stack branching, 257 cases | 1,699,697 → 1,699,697 | 0% | 363 → 363 | 6 → 6 |
| Stack leaf, 225 cases | 1,974,905 → 1,974,905 | 0% | 326 → 326 | 6 → 6 |
| Stack nested, 225 cases | 5,664,921 → 5,664,921 | 0% | 561 → 561 | 8 → 8 |

The static profiles save 325,452 aggregate cycles. Their three/three/six static
PHA sites become zero; branching executes one selected arm per iteration.
Working RAM stays 27/25/35 bytes and timed ZP stays two bytes. Declared/physical
ZP maps, software reservations and touched tails match. This pass improves
execution and peak hardware stack without reducing PRG size.

The separate default-entry controls also improve: branching 1,534,261 →
1,497,961 cycles, leaf 1,730,885 → 1,634,405 and nested 3,623,190 → 3,430,518.
They retain their 272/251/373-byte PRGs, frames and ZP footprints. Their hardware
peaks fall 7/5/7 → 6/4/6. Default stack controls are byte-identical. These remain
a separate source-policy profile rather than a replacement for explicit ABI
benchmarks.

Relative to the new profiles' R151 starting point, primary branching/leaf/nested
now use 2.98%/11.90%/8.55% fewer cycles. They save 12/15/15 PRG bytes across
R152–154. The hardware peaks have fallen 7/7/9 → 6/4/6. These cumulative results
use unchanged source hashes and remain separate from the older corpus.

Verification passes 1,074 Zig tests, 14 report tests, the full 223 language-pass /
571 compile-fail / nine runtime-fail / 109 smoke host suite, and 74 assembler/
section checks. Five new unit tests cover private return chains through loops,
root and observer boundaries, every caller, recursive effects, mixed policies,
interior entries, unsectioned aliases and fallthrough. All 2,828 primary and
default-entry matrix calls pass independent oracles and trace checks.

Native Peddle verification executes 811,008 baseline/current pairs across the
six changed static images. Every 16-bit seed is tested at count one in both
decimal modes; sixteen edge seeds also cover every byte count in binary mode.
Binary tests use independent integer oracles. The 393,216 decimal-mode pairs
check exact prior/current behavior, not source-language BCD conformance.
A/X/Y/P/SP, port event order, live caller bytes, ordinary RAM and owner-relative
writable cells match. Cells begin nonzero and four entry-SP contexts have enough
room for calls. Only inactive hardware-stack bytes and executable image bytes
are excluded from RAM equality. Native entry peaks exclude the pending caller
frame counted in the primary lifecycle metric; both decline one byte.

One combined VICE probe runs all three algorithms with real C64 interrupts and
checks their results before setting the border. Paired assembly confirms the
additional private-loop Y selections. The final plan passes both steps.

Of 338 paired legacy images, three bounded-reduction fixtures improve 2,145
cycles each with unchanged sizes; all other PRGs match. Every label sequence,
non-code section shape and ZP layout matches. All 103 module/placement controls
and 818 saved sidecar/disk artifacts match. The original 321-program R137–154
history is now −2,183 PRG bytes / −36,843 cycles. The three separately frozen
native calibration sources reproduce their R153 binaries and timings across
626 fresh executions; their bounded-reduction source is a different profile
from the three improved host fixtures. No competitor ranking was refreshed.

The final Debug compiler's host cost was measured separately from target CPU
performance. Small static examples show about 3.8–4.8 ms additional median
`asm` time, roughly 4.8–5.3%, including process startup and file writes. The
large spreadsheet/tic-tac-toe and stack controls show no material increase in
these local samples. Ten measured pairs per small example and three per large/
stack control follow two warm-up pairs, with alternating phase order and raw
dispersion retained. These are indicative local timings, not statistical
performance guarantees. The extra analysis cost is an explicit tradeoff.

Frozen evidence, the source/test patch, native C++/Python proof and paired
snapshots are in `AgentWorking/optimization/round154-*`. Full artifacts, logs,
entry-audit failure and host-cost samples are in `build/opt-after/round154/`.

Next prioritize runtime byte-bound induction in the leaf/nested drivers. Prove
zero initialization, a u8 bound, at most one unit increment per guarded path,
all writes/call effects/entries and lack of escaping aliases before omitting
word-high work. Retain the allocated word and its zero high byte where needed.
The old high ADC also defines flags: removing it can change V even when the
numeric result is identical. Preserve the relevant flags or prove their uses
dead, and retain exact boundary behavior in native verification. Private
parameter traffic and masked arithmetic remain other measured targets.
