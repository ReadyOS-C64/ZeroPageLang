# R189: readonly parameters across balanced hardware temporaries

R189 removes another private word-parameter copy when later arguments or the
inlined arithmetic body contain balanced PHA/PLA operations. Every original
push/pop, register/flag producer and source snapshot remains. The two removed
absolute stores save six code bytes/eight cycles; reclaiming the exact private
word adds two data bytes. No calling convention or language feature changes.

| Same-source pair, R188→R189 | PRG bytes | Cycles | Resident working RAM |
| --- | ---: | ---: | ---: |
| Existing ABI static leaf fixture |140→132|7,989→7,477|2 fewer bytes|
| Existing XOR assertion fixture |298→290|75,756→70,572|2 fewer bytes|
| New matched shared-XOR/static API |293→285|1,623,609→1,536,321|28→26 B|
| New matched shared-XOR/stack calls |399→399|2,699,637→2,699,637|26→26 B|
| New direct two-argument XOR/static API |277→269|1,339,923→1,252,635|26→24 B|
| New direct addition/static API |289→281|1,467,465→1,381,705|28→26 B|

The existing fixtures improve6.41% and6.84%. The new static profiles improve
5.38%,6.51% and5.84%, respectively. New profiles are independently compiled by
both immutable compilers from identical sources; their larger word-returning
API boundary is part of the source, not an old benchmark replacement. The
original14 primary/default/expression rows and six public sources are identical
to R188. In particular the original primary static leaf remains230 B/955,525cy;
its R188 gain is retained, not claimed again.

The345-pair corpus changes only the two fixtures:16 PRG bytes/5,696 cycles,
including four allocated data bytes. Every common pre-optimization input hash
matches exactly; the321 R137–R189 rows now total-5,494 B/-71,867cy. New calling
profiles remain separate from those older corpus totals. No new Oscar64/Prog8
comparison or ranking is made. The R185 pinned comparison remains historical.

## Proof and scope

The relative hardware-temporary window begins at the actual argument loads and
ends at inline_end. Plain PHA increments depth; plain PLA must match an earlier
push within this window. Depth must finish at zero and remain below256. These
instructions access only$0100–$01FF, disjoint from the complete ordinary-RAM
source and target words above$0200. All original operations remain, so no
register, flag, stack byte or push/pop value is reconstructed by the compiler.

PHP/PLP, SP access, underflow, live temporaries, calls, branches/interior entries,
unknown indirect/indexed accesses and caller-word mutation remain barriers.
The R188 source type/privacy, canonical load/store pair, global reference/alias/
address closure and exact allocation proof remain. Root/module/DLL/placement/
observer and managed-parameter boundaries retain their guards. The new matched
stack sample is measured and verified; this optimization still requires an
all-static standalone program.

The shared XOR samples use the same function graph, static XOR core and
word-returning static API. Only the parameter convention of workload_step and
its required source-owned stack reservation differ. Word bitwise arithmetic
inside stack functions remains explicitly unsupported; both variants delegate
it to the same supported static helper. The separate direct static fixtures
exercise two-argument preparation and both XOR and addition. The source-owned
memory/callconv declarations and all original examples are preserved.

## Verification and accounting

- 1,328 Zig tests and14 report tests pass. Full host:230 language passes,
571 compile failures,9 runtime failures,109 smoke cases;74 section fixtures pass.
- 278,528 fresh full-hardware source pairs cover the four new calling profiles:
every word seed at count1 and16 edge seeds at every byte count, with four raw
hardware-SP contexts. XOR uses an independent native low/high-byte/carry model;
addition retains the independent closed-form leaf oracle. Both phases compare
raw A/X/Y/P/SP, actual calls, typed source values, snapshot read events, ordinary
RAM, all256 hardware bytes and ordered hardware-stack bus events. These source
cases use the existing D-clear arithmetic ABI.
- Unchanged original/source protocols transfer6,397,952 private and1,597,440
public oracle pairs; these are not fresh executions. Existing R188 aliases keep
their full read-point protocols in both phases. They are re-bound from actual
loads, virtual publications, stable storage and body reads, not accepted from
the alias comment. Protocol identity uses the logical source cell name rather
than an incidental table index.
- 22 broken alias premises/four corrupted runtime read protocols reject. Another
27 negative stack/retained-snapshot/protocol/bridge certificates reject; four
balanced positive controls pass. Six stale source protocols reject; an extra
actual PHP/PLP trace rejects despite equal result/raw ABI; eight hardware
identity categories pass. The ordinary/strong R188 comparators are unchanged.
- The new stack sample exposed a saved-FP link in a real stack-to-static call.
Source policies and real JSR PCs now bind that bridge in its test plan. The
existing strong engine checks exact FP/SP, saved FP bytes and arena bounds
before covering those two bytes. Omitting the point reproduces the guard
failure; no arena mask or engine relaxation is used. Control.order is a target
source line, so originating JSRs must be found from their actual annotated PCs.
- Actual deleted STA/STX opcodes, operands and widths are decoded through
byte-identical test-label assembly. New profiles are independently stepped at
FFFF with zero/one/255 counts; every other opcode count, including PHA/PLA,
agrees. All900 sampled new calling cases save exactly8cy per executed alias
iteration, with zero net page effect. Independent complete corpus traces also
reproduce exact host cycles/instructions/interceptions and every word assertion;
the old copy stores execute64 and648 times, explaining all5,696 saved cycles.
- Two focused normal-interrupt VICE plans pass four steps total atFFFF/255,
checking the shared and direct XOR results against2173.103 module/placement
PRGs and818 sidecars/disk artifacts remain identical. Software reservations,
written high water, hardware peaks and ZP claims/access sets remain equal.

Debug host compile medians vary approximately-1.16% to+2.28% in the small static
controls and-0.94% to+0.23% elsewhere, with raw alternating-order samples kept.
These local host timings are separate from target CPU gains.

Compiler SHA: `c37189e5674500165ce23afbf432eb440397fddbdd46b4254679cc6c188430cc`.
See [the immutable record](optimization/round189-balanced-parameter-alias.json),
[before](optimization/round189-before.jsonl),
[after](optimization/round189-after.jsonl) and
[implementation](optimization/round189-implementation.patch).
