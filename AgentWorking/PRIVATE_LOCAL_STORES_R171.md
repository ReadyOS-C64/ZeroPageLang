# R171: private local dead stores

The late optimizer now removes STA/STX/STY publications to complete unread
private static scalar locals. Every producer remains: a value used in A/X can
still be needed even when its source local no longer needs a RAM copy. Actual
AST frame plans identify local kind/type/width; the storage model checks the
real owner, ordinary resident bounds, whole object and unique labels. Parameters,
returns, saved links, compiler scratch and coalesced source aliases remain.
All allocations and source/control labels remain too.

The pass audits every retained direct read/RMW and address/data escape, including
other helpers and branches. A closed unknown-main-entry emitted-byte proof then
certifies every other effective address as disjoint. R171 extends the existing
numeric access bounds to ordinary external RAM as well as private arena accesses;
this does not grant private membership. Unknown/unvisited addresses, effects,
recursion and budgets decline. Whole-program source/image/physical observation,
exports beyond main, modules/DLLs and placements retain the existing fallback.
A read of either word half retains both halves' writes. Pointer and aggregate
locals remain outside this increment. No syntax, ABI or memory policy changes.

| Primary workload | Static PRG bytes | Stack PRG bytes | Static cycles | Stack cycles |
| --- | ---: | ---: | ---: | ---: |
| branch | 329 | 346 | 1,520,053 | 1,633,029 |
| leaf | 257 → 251 | 285 | 1,277,125 → 1,191,365 | 1,583,135 |
| nested | 353 → 323 | 441 | 2,688,213 → 2,260,053 | 3,893,136 |

Static nested is 15.93% faster and 8.50% smaller. Three delta pairs and one
adjusted/right pair each disappear: ten byte stores, thirty bytes and forty
cycles per iteration, totaling 428,160 cycles in the original matrix. Static
leaf is 6.72% faster and 2.33% smaller, removing one adjusted pair: six bytes /
eight cycles per iteration, totaling 85,760 cycles. Static branch and every
stack image match R170 byte-for-byte.

The separate default-entry static branch/leaf/nested controls are
268/221/315 bytes and 1,479,919/1,268,125/2,657,805 cycles. Only nested changes:
six bytes / 85,632 cycles (3.12%). Its different lowering still reads the other
locals, so it does not get the primary thirty-byte gain. Default stack matches
primary stack. Expression static/stack remain 247/275 bytes and
1,127,045/1,400,895 cycles. All fourteen original source hashes match R170.
Competitors were not rebuilt or re-ranked.
Cycle figures are Peddle-stepped 6502 CPU cycles; VIC/CIA/ROM timing is excluded.

Primary static working RAM stays 27/25/35 bytes; hardware lifecycle peaks
6/4/6; timed ZP two bytes. Primary stack working RAM stays 24/19/19, hardware
6/6/8, written software 3/6/19, allocated 3/7/20, reserved 256 at C800 and
unchanged timed/lifecycle ZP coverage. Default and expression reservations also
match. During the timed workload, distinct resident bytes written fall
24 → 22 for primary leaf and 34 → 28 for primary nested. These are write-coverage
changes, not allocation savings. PRG loading still initializes reserved data.
The primary matrices avoid 21,440 / 107,040 byte write operations respectively.

Across 344 saved images, 28 shrink/run faster: -372 bytes / -876 aggregate
cycles, with no measured growth or slowdown. The corpus loses 124 static store
instructions. Over the same 321 original pre-R137 programs the cumulative result
is -4,568 bytes / -61,438 cycles. Later fixtures remain separate. The three old
calibrations reproduce unchanged in 626 calls. All 103 module/placement PRGs and
818 sidecars are byte-identical. Every retained instruction, label, allocation
and non-elided write is checked against the prior round; marked replacements
must resolve to the original owned byte store. Independent direct-read and map
checks supplement the production effective-address certificate.

Behavior proof keeps the computed local values:

- Assembly has zero-byte assignment comments at precisely the omitted stores.
  The verifier independently obtains source-local facts from emitter inventory,
  validates ordinary frame/label ownership and rejects ambiguous aliases. It
  checks that only the selected stores disappeared, adds test-only labels and
  requires the annotated PRG to be byte-identical to the measured image.
- The old emulator records actual physical stores. The new emulator captures
  actual A/X/Y at marker PCs and compares the entire ordered assignment stream.
  Logical shadows replace physical comparison only for those specifically
  proved write-only cells; every other resident/external byte remains exact.
- Zero-width markers can share an address with a subsequent branch target.
  Original source target order determines which writes a taken edge bypassed;
  ordinary fallthrough executes the appropriate marker events. A supplemental
  real leaf arithmetic probe branches between a low/high pair and covers both
  paths across all word seeds and byte counts.
- Generic call/return registers and existing stack/source roles remain exact.
  A separate stronger comparator replays the three changed static profiles and
  branch-edge probe, rejects actual reads of selected cells, and compares each
  selected logical byte at every JSR/RTS. Return markers execute before snapshots.
  It checks 11,911,168 boundary byte values in 278,528 additional paired replays.
- Wrong old low/high physical store opcodes, wrong/missing new markers and a
  wrong edge threshold all fail assignment verification while final results,
  raw registers/call states and ordered I/O still match. These five negative
  controls prove the source-value checks add coverage beyond output equality.

Positive gates: 1,179 Zig tests plus fourteen report tests; full host suite
(229 language pass, 571 compile-fail, nine runtime-fail, 109 smoke); 74 section
checks; 6,397,952 compiler/source/ABI pairs; 5,517,312 retained raw word primitive
pairs; 69,632 supplemental assignment-edge pairs; 278,528 stronger replays;
sixteen original actual-main pairs; twelve complete boundary pairs; fifteen
instruction timing traces; and focused two-step VICE on the changed static
nested algorithm with ordinary interrupts. The four positive paired execution
families total 12,263,424; the stronger replay inputs overlap the base cases.
Decimal mode remains outside the D-clear arithmetic ABI. All original runtime
probe and exported arbitrary-prefix cases remain. Timing traces explain the
benchmark gains entirely by removed stores; no new page penalty occurs.

Seven focused units cover full word/type ownership, writes/flags/producers,
partial and cross-helper reads, joins/loops, escapes, unknown addresses/effects,
parameter/scratch retention, public/observer guards and coalesced labels. Initial
stale boolean composition expectations, a mistaken PHP-negative expectation
and the coalesced-label red test are retained. PHP/PLA is kept unchanged: plain
store removal does not alter status. No behavior assertions were weakened.

The immutable history audit caught a verifier filename collision: iterating
source frames overwrote the case name used for assignment manifests. The fix
keeps a separate case id, and the complete native/edge/mutation/stronger suites
were rerun before accepting the record. Preserve unique case ids independently
of owner/function names. The original failure and helper are archived.
A compact supplemental VICE source spelling was also rejected by frozen R170;
the accepted generator uses existing formatter-style dereference spacing.
That is a preexisting frontend limitation, not an optimization regression.

Alternating local Debug compile medians: static branch/leaf/nested
+3.18%/+7.12%/+7.79%; spreadsheet +0.49%, game +5.62%; ABI nested +2.29%;
branch/leaf/nested stack +3.53%/+3.20%/+2.16%; expression stack +2.92%.
Raw dispersion is retained. These assembly-generation subprocess samples
exclude 64tass and overlap background host/native validation. They are indicative
local wall time, not statistical or target-cycle claims. A second analysis of
changed assembly adds host work; do not reuse earlier raw-line certificates.

Reference lessons: Oscar64 pin 443e3232275d43e02928c5f39681ccf4186afeb8,
`NativeCodeGenerator.cpp` IsUsedResultInstructions (857) and block backwards
demand/removal (near 16318); Prog8 pin f5981a9817b8c855ebb82478cee968001b3aa4cd,
`prog8-AsmOptimizer.kt` symbolic-I/O double-store warning and alias helpers
(405–462). Local pinned files are under `build/optimization-research/`. The
technique uses memory liveness alongside register effects, with ZeroPage's
stronger typed ownership and observers. No upstream implementation is copied.

Frozen after compiler SHA-256:
`d8d625a1f6f8544eac83ab5f17f4fbba99d8c8e06ddf2821dcf1c9e5a9277e40`.
Forty-two immutable report/proof/source/patch artifacts:
`AgentWorking/optimization/round171-*`. Raw compilers, commands, metadata and
logs: `build/opt-after/round171/`. Report generation must replay byte-identically.
Next use the same proof for actual private arena locals, extending active-frame
value/ownership checks. See PRIVATE_ARENA_DSE_PLAN.md. Static storage reclamation
and finer per-store liveness are separate later targets.
