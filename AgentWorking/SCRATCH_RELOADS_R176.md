# R176: remove proved redundant compiler scratch reloads

R176 is enabled and verified. It removes an adjacent same-register load of the
byte just written to compiler-owned ordinary RAM. The store, allocation and
all source values remain. The actual resolved byte must agree, the full scratch
section must be visible RAM, and N/Z must die on every CFG continuation under
the maximal set of removed loads. Unknown storage, indexed operands, interior
entries/events, ROM/MMIO, physical image/stack observers and module/fixed
placements retain fallback. Exported arbitrary inputs require no specialization:
the immediately preceding store itself proves the value.

| Example/scope | PRG bytes | Mean cycles | Cycle improvement | Working RAM | HW peak | Live software allocation |
| --- | --- | --- | --- | --- | --- | --- |
| Public static helper | 124 → 121 | 49.5 → 45.5 | 8.08% | 9B | 1B | 0B |
| Public entry through stack bridge | 319 → 316 | 290.5 → 286.5 | 1.38% | 12B | 5B | 3B |
| Static whole main | 124 → 121 | 168.5 → 164.5 | 2.37% | 9B | 5B | 0B |
| Stack-bridge whole main | 319 → 316 | 425.5 → 421.5 | 0.94% | 12B | 9B | 3B |

Public-entry means cover 65,536 input/register-context cases each; whole-main
rows cover 69,632. Each invocation saves exactly four cycles. All memory/stack
footprints remain unchanged; the stack example reserves 256B despite its live
3B allocation. Prefix 253 fills the arena exactly and improves 296.5 → 292.5
cycles. Prefix 254 traps before entering the kernel, with unchanged timing.
Both examples use the same static arithmetic helper; the second passes its
argument through a genuine private software-stack bridge. Direct stack shifts
and exported stack functions remain outside the supported subset.

Together R175–176 reduce that helper from 52 → 45.5 cycles (12.5%). This is a
helper measurement, not a whole-application or corpus-wide percentage.

All fourteen original static/stack/default-entry/expression benchmark images
and cycles match R175. The 344-image corpus has one change: the bitwise-shift
fixture loses six bytes and eight cycles, with no regressions. The original
321-image R137–176 aggregate is now 4,724 PRG bytes smaller and 64,241 cycles
faster. All 103 module/placement images and 818 module/disk artifacts agree.
These cumulative totals sum individual fixture runs, not one program's speedup.

Independent Python verification proves exact load deletion, the preceding same
register/byte store, real map-owned scratch geometry and all-path N/Z demand.
The full typed source verifier retains parameters, local assignment events,
returns, caller prefixes, frame/link ownership and ordinary RAM equality.

Moving code changes actual JSR return bytes. The stronger public verifier
validates each JSR's real stack addresses and raw PC+2 bytes before assigning
their call identity. It compares all 256 hardware-stack cells and every ordered
read/write; non-JSR writes clear identity. PHA/PLA/PHP data stay physically exact.
There is no blanket inactive-stack mask. A deliberate extra PHP/PLP pair keeps
the oracle result and raw A/X/Y/P/call state equal, yet fails the hardware check.
Additional protocol tests reject wrong JSR addresses/values, altered ordinary
stack bytes, corrupted tagged RAM and false non-JSR identities.

Verification passes 1,218 Zig tests, 14 report tests, full host (229 language
pass, 571 compile-fail, nine runtime-fail, 109 smoke), 74 section fixtures and
a focused two-step VICE run. Fresh Peddle evidence is 2,097,152 primitive pairs
and 532,480 complete source pairs: **2,629,632** total. Raw primitives exercise
all 65,536 input words under eight status contexts, including 1,048,576 D-set
cases across A/X/Y and live-N/Z fallback packets. Unchanged historical source
domains transfer 6,397,952 SHA-checked old oracle cases; these are not counted as
fresh. Additional main/boundary/timing probes stay separate. The prototype's
earlier direct-kernel evidence is historical and not added to these counts.

Compiler SHA:
`f693b98d549c87cc88033c29c7ed3423c72408db0368fbe57c8448e601b983e8`.
The [frozen record](optimization/round176-scratch-reloads.json) includes full
before/after size, performance, memory, host compilation samples, source patch
and verifier evidence. Its generator replays byte-identically. No competitor
was rebuilt. The generated comparison document's inherited R175 headline is
a template typo; its filename, compiler hashes and paired snapshots identify
R176, and its measured values are correct.

Next arithmetic target: track low A bounds through immediate LDA/AND and LSR
alongside the existing zero-X proof. If A < 128, a widened left shift can retain
ASL/TAY or ASL/PHA/PLA with all flags exact, instead of requiring dead flags.
Preserve actual PHA/PLA events and stable scratch numbering; measure both source
conventions and all existing controls before enrolling it.
