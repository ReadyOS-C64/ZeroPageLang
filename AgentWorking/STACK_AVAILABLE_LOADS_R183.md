# R183: redundant reads in private stack helper control flow

R183 removes an indirect private-arena LDA only when its actual address is
proved and every predecessor path already loaded the same stable byte into A.
Y setup, stores, allocations, labels, raw calls and physical stack events remain.
All tentative deletions must also have dead N/Z definitions against the complete
removed set. No incoming register promise or new calling convention is added.
This extends the register/load-availability and whole-program facts researched
from Prog8 and Oscar64; no competitor was rebuilt or ranked this round.

| Existing profile | PRG bytes R182 → R183 | Protocol cycles R182 → R183 |
| --- | ---: | ---: |
| Original stack branch | 346 → 344 | 1,633,029 → 1,587,924 (2.762% fewer) |
| Default-entry stack branch | 346 → 344 | 1,633,029 → 1,587,924 (2.762% fewer) |

Each existing 257-case protocol has 12,100 calls and 9,021 second comparisons.
The removed LDA costs five cycles per second comparison: 45,105 cycles saved.
Every case reproduces its independent integer oracle and exact expected saving.
Twenty-four separate traces at counts 0/1/255 cover both entry profiles, both
conventions and branch/nested workloads; no retained branch/index page effect
contributes. The other twelve original profiles and all six supplementary public
static/stack examples stay unchanged. All twenty source inputs are archived.

Working RAM, software reservations and hardware/software high-water marks agree.
The branch software frame remains three bytes inside its reservation of 256 bytes;
working RAM remains 24 bytes and peak hardware stack 6 bytes. There is a measurable
zero-page activity improvement: timed kernels touch four distinct bytes instead
of six, dropping the FP pair ($F9/$FA). Total distinct zero-page use stays six
because startup initializes FP; the reservation is retained. This is reduced
runtime activity, not reclaimed zero-page allocation. All other profile
footprints agree. The report retains both actual half-open timed ranges.

The 344-program corpus changes one existing branch-stack fixture: 183→181 bytes,
10,253→9,958 cycles (295 saved). Independent labels inserted before all selected
old instructions reassemble byte-identically to the real PRGs. Decoding actual
B1(pointer),Y opcodes and pointer bytes accounts for every saved byte: one
corpus read (two bytes) and two separately counted benchmark reads (four bytes).
The corpus instruction trace attributes all 295 cycles to 59 omitted reads, with
no branch/index page effect or allocation/padding contribution. There is no
measured size or timing regression. Common R137–183 totals across 321 programs
are 5,211 bytes and 69,561 cycles saved. All 103 module/placement PRGs and 818 module/
disk sidecars agree.

The target survived earlier fixed-address rewriting because converting its
2 byte indirect load to a 3 byte absolute load would grow the block; LDY #2 is live
on return in the upper branch arms. R183 keeps LDY and removes only the load.
Production reuses the existing source-private arena guard and pointer certificate,
then checks complete predecessors back to real matching loads. Register changes,
aliased/unknown writes, missing producers, external interior entries and
unresolved backedges reject a value proof. Matching loads may lie on separate
arms. Original-assembly value predicates plus pointwise value preservation justify
simultaneous deletions; full removal-aware flag demand prevents deleted definitions
from falsely killing another deletion's live N/Z. Source/public/module/placement
and physical image/stack observer guards remain.

The literal predecessor graph is shared with earlier private-entry passes and
now includes unsectioned literal incoming controls as well as same-scope
fallthrough. The external-call successor regression remains covered; a new
unsectioned interior-call test checks the shared graph. No emitted source/helper
label or counter is introduced. Earlier private-entry gains remain unchanged
through the entire corpus and original profile comparisons.

Verification uses a separate Python main/callee byte interpreter. It starts
unknown at actual main, resolves literal/alias equates that VICE label files omit,
joins branch paths and interprets actual calls. Unknown writes invalidate memory
facts; no source FP annotation or production pointer certificate supplies an
address. A separate forward relational byte proof starts at actual matching
loads and meets all predecessors, keeping memory versions distinct. Exact edits
allow only whole indirect LDA deletion and retain every Y setup/other raw line.
Complete source facts come from the unchanged full CLI frontend/import loader.

All 1,284 Zig tests and 14 report tests pass, including ten new tests for the shared
CFG and stack-read behavior. Targeted tests cover distinct/aliased stores,
one-edge clobbers, actual FP/Y drift, valid compensated drift, missing producers,
loops, calls, live flags, multiple tentative definitions and physical observers.
The pointer certificate conservatively forgets an INC-written pointer byte;
the compensated-drift positive uses a known literal store and restores FP.

Fresh Peddle execution covers 139,264 distinct source cases across the two changed
original stack profiles. The same 139,264 cases rerun with the stronger engine,
comparing all 256 hardware-stack bytes and the complete ordered stack bus, modulo
only validated real JSR return-byte identities. Every non-JSR write clears identity.
These stronger reruns are separate from distinct source domains. Another 7,856,128
unchanged domains transfer prior independent oracles only after complete current
phase-specific source/frame/control/call protocols and image/source/planner
identities match the saved after phase. Native engines are reused byte-identically.
Forty-eight false read certificates, six stale source protocols and an extra
PHP/PLP sequence are rejected; eight hardware protocol categories pass.

Full host coverage passes: 229 language passes, 571 compile failures,nine runtime
failures and 109 smoke cases. All 74 section-marker round trips, actual-main,
overflow, original calibration and 12 primary hot profiles pass. Focused VICE
runs the actual stack branch source at seed FFFF/sample 159/count 255 and checks
the independent recurrence result with normal interrupts enabled.

Host compiler timing is separate: local alternating Debug medians on branch-stack
increase 106.4→115.7 ms (+8.83%). Other sampled medians range−1.23% to+0.98%; raw
samples and concurrent host load are retained. The new pointer analysis runs only
for programs containing stack indirect operands. This local cost is not a target
CPU slowdown.

The immutable [record](optimization/round183-stack-available-loads.json),
[comparison](optimization/round183-comparison.md), implementation patch, source
copies and verification drivers retain prior/pre-optimization baselines. The
record explicitly permits the measured timed-ZP decrease while requiring equal
reservations, total distinct use and stack peaks. Calibration compiler phases
are selected by frozen SHA rather than inherited display labels. Timing traces
attribute removed indirect-load cycles to indexed accesses, not ordinary loads.

Compiler SHA256:
`12cb19d0e68e81bb1b236a34847d123ac09f3d10c1d4caa8e06ad626eb1529e3`.

Next measured target is an idempotent STY zeropage_stack_sp+1 after each branch
helper return. Independent before-store analysis finds old byte $C8 and Y=$C8
in every abstract returning context. Actual 84/F8 bytes and current 255/80 call
profiles show 765/240 cycles at that one site. Preserve LDY (Y/NZ are live), and
prove source-private ownership/observers plus actual pointer bytes before
removing any store. The potential is two bytes and 36,300 instruction cycles in
the existing protocol; no rewrite or net saving is claimed yet. Cross-page
restores can need this store and must remain. See NEXT_FEATURE_PLAN.md.
