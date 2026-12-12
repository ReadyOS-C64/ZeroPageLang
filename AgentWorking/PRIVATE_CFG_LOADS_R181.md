# R181: caller-proved loads through private control flow

R181 extends R180's incoming byte facts into private static helpers. A load can
be omitted only when its register still equals the exact owned byte (or literal)
from every actual caller, along every predecessor path from the real entry, and
its N/Z effects are dead. All stores, allocations, labels, calls and stack events
remain. This extends the Oscar64 call-graph and Prog8 register-availability
techniques already researched for R180; no competitor was rebuilt this round.

| Existing source profile | PRG bytes R180 → R181 | Protocol cycles R180 → R181 |
| --- | ---: | ---: |
| Static branch | 326 → 314 | 1,471,653 → 1,387,169 (5.741% fewer) |
| Default-entry static branch | 265 → 262 | 1,431,519 → 1,395,435 (2.521% fewer) |

The primary profile deletes three arm-local high-byte loads (one executes per
call) and a repeated sample load before the second comparison. Default entry
already uses a different high-byte sequence and deletes just the sample load.
Each protocol has 257 cases and 12,100 helper invocations; the second comparison
executes 9,021 times. Savings are therefore 4×(12,100+9,021) and 4×9,021 cycles.
Twenty-four separate traces at counts 0/1/255 reproduce both source oracles and
saved cycle totals, with no branch-page contribution in these benchmark cases.

The other twelve original profiles, including every stack variant, are unchanged.
All six supplementary public static/stack sources remain in the comparisons.
Working RAM, software-stack reservations, hardware/software peaks and timed/total
zero-page footprints agree for every paired profile. This pass saves code;
it does not reclaim another RAM object or change either calling convention.

The 344-program corpus improves 17 images: 78 fewer PRG bytes and 406 fewer
measured cycles, with no size or cycle regression. Twenty-six loads are removed
after proving 47 actual caller edges. Independent labels inserted at the deleted
instructions reassemble byte-identically to the frozen old PRGs; decoding their
actual opcodes accounts for all 78 bytes (26 absolute loads). The two benchmark
profiles separately save 15 bytes (five absolute loads).

The corpus instruction trace exposes layout effects: executed load deletions
save 416 cycles, while retained branch-page penalties increase by a net ten.
Oscar64 bounded reduction adds twelve page-penalty cycles but still saves twenty
cycles overall; two other fixtures each lose one page penalty. Scalar if
expressions saves six bytes in unexecuted paths and its sole measured cycle gain
comes from layout. Retained branch bases and all other executed instruction
cycles agree. These effects are retained in the record, not attributed to loads.
Across the common 321-program R137 pre-optimization corpus, cumulative savings
are 5,198 bytes and 69,258 measured cycles. All 103 module/placement control PRGs
and 818 module/disk sidecars agree.

The path proof rejects clobbers on either side of a join, aliases, calls, stack
operations, unknown effects, external interior entries and unresolved backedges.
Repeated same-value loads preserve the predicate, but the walk still reaches
every actual caller; an earlier local reload cannot manufacture a caller fact.
The old entry-only stage runs first, preserving its existing gains when the new
simultaneous N/Z candidate set must conservatively retain a definition. Explicit
ABI/public/module/placement roots, mixed-stack programs, inline assembly and
physical image/stack observers remain guarded. Owned cells remain below $A000.
No new source syntax, compiler flag or register-passing ABI is introduced.

Verification includes 12 new unit tests (1,265 Zig tests plus 14 report tests),
the full 229 language passes / 571 compile failures / nine runtime failures /
109 smoke cases, 74 section-marker round trips, and focused VICE (two steps).
The CFG external-call fallthrough regression was observed failing before its
fix: unresolved calls must retain their successor edge so they cannot silently
disappear from a join. The independent assembly verifier indexes labels outside
section comments, including test hooks, and rejects unscoped interior entries.

There are 139,264 distinct freshly executed Peddle pairs for the two changed
original source domains. The same pairs execute again with the stronger engine:
all 256 hardware-stack bytes and the entire ordered stack bus agree, modulo only
validated actual JSR return-byte identities. Every non-JSR write clears identity.
The additional executions are not counted as new distinct input domains.
Another 7,856,128 unchanged domains transfer prior independent oracles only after
both current phase images and complete source/frame/control/call protocols match
the saved after phase. Thirty-one false path certificates, six stale protocol
transfers and an extra PHP/PLP sequence are rejected; eight hardware protocol
categories pass. Actual-main, overflow, original calibration and hot profiles
remain covered. Host compiler timing dispersion is recorded separately. Alternating Debug
compiler subprocess medians increase120.8→127.3ms for static branch (+5.39%),
113.9→117.0ms for leaf (+2.73%), and147.7→150.5ms for nested (+1.91%).
Larger/stack controls range−1.08% to+0.59%; raw samples and concurrent host load
are retained. These local compile costs are not target CPU cycle gains.

Independent inventory jobs now use unique per-output/phase temporary Zig module
paths. Four verifier processes can run concurrently without modifying a shared
metadata module; actual records and complete source protocols must still match.
This is process parallelism in the main thread, not delegated agent work.

The immutable [record](optimization/round181-private-cfg-loads.json),
[comparison](optimization/round181-comparison.md), patch, twenty complete source
copies, binary-width/branch-page proofs and verification drivers preserve both
the prior round and pre-optimization baselines. The compiler SHA256 is
`ea912099d655ecd081117a3ad99167342cddb6308f26822e70e4a2db9a04782f`.

Next measured opportunity: default-entry branch's high-byte LDA instructions can
potentially become TXA because incoming X retains the same high byte. This needs
an exact cross-register value proof and full flags/call/stack verification before
claiming its expected two-byte/two-cycle saving per executed site.
