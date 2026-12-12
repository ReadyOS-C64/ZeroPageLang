# R164: eliminate proved-safe stack capacity guards

The original nested stack workload drops from 512 to 489 PRG bytes and
5,125,671 to 4,922,295 stepped cycles across its unchanged 225 primary calls:
4.49% smaller and 3.97% fewer cycles. The runtime capacity packet is removed
only when every actual incoming stack pointer fits and all packet register/
flag outputs are dead. Frame reservations, links and parameter stores remain.
No language feature, compiler flag, memory policy or calling convention changes.

| Primary profile | R163 → R164 bytes | Peddle cycles |
| --- | ---: | ---: |
| Static branch | 329 → 329 | 1,520,053 → 1,520,053 |
| Static leaf | 263 → 263 | 1,362,885 → 1,362,885 |
| Static nested | 377 → 377 | 3,030,741 → 3,030,741 |
| Stack branch, 257 cases | 353 → 353 | 1,696,613 → 1,696,613 |
| Stack leaf, 225 cases | 295 → 295 | 1,692,135 → 1,692,135 |
| Stack nested, 225 cases | 512 → 489 | 5,125,671 → 4,922,295 |

The six separate default-entry controls show the same nested gain; their other
rows retain R163 costs. The expression-chain static/stack pair remains 247/279
bytes and 1,127,045/1,424,135 cycles across 225 calls each. Both conventions and
all fourteen profiles remain in analysis. The original three arithmetic/
reduction/copy calibrations retain 308/629/495 bytes and
114,101/128,262/46,499 cycles across 626 calls. No competitors are rebuilt or
re-ranked, and no original source profile is replaced.

Ten of the existing 344 corpus images shrink by a total 444 bytes, saving a net
1,787 cycles. No image grows or runs slower relative to R163. Improvements cover
nested calls, word comparison, expression values, known-base bridges, scratch
widths, mixed arguments, exact-fit frames, stack-to-stack bridges and Y-result
fixtures. The original 321-source pre-R137 cohort is cumulatively down
3,266 bytes / 52,183 cycles. These heterogeneous sums are not an application
speedup percentage. The two older R162 three-cycle branch-page penalties remain
in their recorded baseline; they are not hidden or reclassified as fixed.

The primary nested profile retains 19 resident working bytes, a 256-byte arena,
19 written/twenty allocated software bytes, six timed ZP bytes and an eight-byte
lifecycle hardware-stack peak. Every profile's data sections, source slots,
scratch sections, reservations, physical ZP claims and hardware/software peaks
match. Loaded RAM falls by the code reduction; data and arena capacity are not
reclaimed. The record checks exact emitted STA/STX/STY/INC/DEC sequences across
the entire corpus, in addition to maps, labels, source hashes and frame metrics.

## Safety proof

R163's emitted-pointer interpreter now records SP bounds at each raw instruction.
It accumulates every reached call/loop context, retaining minimum and maximum
known values. An unknown pointer byte poisons that instruction's bound; an
unvisited instruction never qualifies. This is derived from actual main entry,
byte stores, arithmetic, saved links and real call/return effects, not from a
pointer's name or frame metadata. The existing 8,192-cell / 8,000,000 copied-cell
analysis budgets and unsupported-effect fallback remain. Certificates are for
one immutable assembly. The new pass re-proves its own late-stage input after
earlier rewrites instead of reusing R163's stale raw-line indices.

The matcher checks the complete emitted add/compare/branch packet, exact SP
fields, byte immediates, source-declared arena end, runtime-trap target and one
consistent guard ID. The wide host check requires minSP >= arena_start and
maxSP + required <= arena_end without target wrapping. No unknown or unreachable
context can enable removal. Alternate interior entries and unrelated references
to the overflow label reject the candidate. Both guard labels and every statement/
helper label retain their spelling and order.

The original page-aligned limit packet has BEQ after its low-byte CPX. A nonzero
low limit also needs the following BCC, which admits lower low bytes when high
bytes are equal. Both exact compiler forms are supported. A missing lower-than
branch is rejected: the original can trap even though a mathematical capacity
check says the sum fits. Tests cover equality and one spare byte, as well as
malformed names, changed carry setup/comparisons, unknown/overflowing/wrapping
pointers, alternate entries, public/observer paths and forged bindings.

Capacity safety alone does not authorize deletion. The existing CFG query must
prove A/X/C/N/Z/V dead after the retained ok label. Every candidate guard is marked
removed before querying any candidate, so another disappearing packet cannot
supply a convenient kill. Calls, returns and CPU flag observers remain demand
boundaries. Live A/X stores, carry-consuming arithmetic and PHP retain the guard.
A test with two safe callers verifies combined bounds; an unknown-input branch
with one trapping and one safe caller must retain the check, even if the safe
context is processed later.

Every source/frame/link/pointer store stays. The final R162 private whole-image,
physical-stack and canonical-overflow audit still applies. Public/module,
placement, source code/arena/ZP/hardware observers and unknown effects retain
fallback. The canonical BRK/self-jump runtime packet remains, even where now
unreferenced. No KERNAL BRK-handler timing or stable displayed code-address claim
is made. Ordinary source execution retains the existing binary-mode ABI.

The first candidate matched only page-aligned limits. Its full host and primary
matrices passed, but exact-fit C8FD boundary verification showed no expected
elision because that actual guard had the extra BCC. The final matcher handles
both forms; the strengthened missing-branch test also prevents treating a
noncanonical trapping packet as a successful capacity check. The earlier
compiler, completed draft checks and raw relocated artifacts remain under
`build/opt-after/round164/draft-page-aligned-limit/`. All final gates were rerun
with the final compiler. The old backend unit that expected a runtime guard for
a proved exact fit now checks the original combined link/callee requirement at
the real pre-leaf checkpoint, and checks retained labels/link stores/call plus
removed guard in final output. Its original failure log is retained.

## Verification and reference lessons

Final gates pass 1,130 Zig tests plus 14 report tests; full host has 229 language
passes, 571 compile failures, nine runtime failures and 109 smoke cases. All 74
section-marker fixtures stay byte-neutral. All 103 module/placement PRGs and
818 module/disk sidecars remain identical.

The unchanged source-role Peddle engine checks actual stack-callee entry and RTS
A/X/Y/P/SP, typed parameters, live writes, initialized locals, returns, activation
order, saved links, restored SP/FP, caller canaries and allocated ownership.
Ordinary RAM and final full machine state match, with ordered ports. Even
finally dead arena bytes have zero differences in every pair.

- Fourteen original benchmark profiles: 974,848 paired inputs.
- Six independently named placements: 417,792 pairs. Leaf uses seven bytes;
  nested uses twenty-byte exact fit and twenty-one-byte sufficient arenas.
  C8FD/E0 exercises page crossings and equal/lower low-byte limits; F7/F9
  placements end at D000. Both guard forms and a one-byte-spare case improve.
- Nine unchanged expression wrappers in five FP/prefix contexts: 2,949,120 pairs.
- Live locals across child calls in five contexts: 327,680 pairs.
- The retained mixed static/active-stack caller profile at prefixes
  0/7/127/193: 278,528 pairs.

Total: 4,947,968 native pairs. They exhaust word seeds at count one and all byte
counts on sixteen edge seeds in benchmark families; word wrappers exhaust their
arguments. Twelve additional complete-program boundary pairs check zero/one/255
iterations under both E0/E2 and F7/F9. Twenty bytes fit; nineteen bytes trap at
nonzero counts. Results use an independent recurrence, and peaks, hardware
restoration and both arena canaries match. Insufficient-arena images remain
byte-identical to R163. One focused two-step VICE plan passes the original nested
FFFF/FF recurrence in an exact-fit twenty-byte C8FD/E0 arena with normal interrupts.

Oscar64's native register-set intersection and flag/change classification
inform the separation of known capacity from dead output effects. Prog8's
`optimizeStoreLoadSame` explicitly guards flag-sensitive branch uses; R164 uses
a final CFG demand proof for every affected flag/register instead of assuming
that a removed check's values are irrelevant. This is independent code; no
upstream implementation was copied. Pinned local research remains Oscar64
`443e3232275d43e02928c5f39681ccf4186afeb8` and Prog8
`f5981a9817b8c855ebb82478cee968001b3aa4cd`.

Alternating Debug compiler subprocess medians show static examples +0.06% to
+0.71%, large spreadsheet/game controls +0.52% / +1.86%, and other small stack
examples -1.15% to -0.56%. Nested primary costs 81.806 → 91.859 ms (+12.29%);
ABI nested costs 64.537 → 73.162 ms (+13.36%) with the extra analysis. Raw local
samples and dispersion remain; these exclude the assembler and are not target
CPU timings or statistical guarantees.

Frozen compiler SHA-256:
`7372b74cb04cd74d8f3525d08d71a885907dc029fd940944a252d15f5ed42e5c`.
Immutable corpus snapshots, patch, calibration, native and VICE evidence are
`AgentWorking/optimization/round164-*`. Raw artifacts, commands, compiler binaries
and logs are `build/opt-after/round164/`. No prior-round report is overwritten.

Next target: the remaining SP/FP indirect argument/link traffic in the original
nested packet. Export exact effective addresses only when all actual contexts
agree, specialize eligible indirect operands, and remove Y setup only with final
Y/N/Z demand proof. Preserve the Y value demanded at calls/returns and every
memory store. Bound size changes per basic block so branch spans cannot grow.
Ambiguous addresses and externally observable contexts keep their old lowering.
The now-unreferenced canonical trap is a separate later helper-pruning target.
