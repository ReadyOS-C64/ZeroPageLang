# R166: constant private stack pointer updates

The original nested stack benchmark falls from 485 to 472 PRG bytes and
4,579,767 to 4,365,687 stepped cycles across its unchanged 225 primary calls:
2.68% smaller and 4.67% fewer cycles. The three remaining pointer arithmetic
packets now use immediate low/high values when every actual context agrees.
Both pointer stores, frames and demanded CPU values remain.

| Primary profile | R165 → R166 PRG bytes | Peddle cycles |
| --- | ---: | ---: |
| Static branch, 257 cases | 329 → 329 | 1,520,053 → 1,520,053 |
| Static leaf, 225 cases | 263 → 263 | 1,362,885 → 1,362,885 |
| Static nested, 225 cases | 377 → 377 | 3,030,741 → 3,030,741 |
| Stack branch, 257 cases | 352 → 352 | 1,660,313 → 1,660,313 |
| Stack leaf, 225 cases | 295 → 295 | 1,692,135 → 1,692,135 |
| Stack nested, 225 cases | 485 → 472 | 4,579,767 → 4,365,687 |

The separate default-entry matrix has the same nested gain and unchanged other
rows. Its static controls retain 268/221/333 bytes and
1,479,919/1,268,125/2,914,701 cycles. The expression-chain pair remains
247/279 bytes and 1,127,045/1,424,135 cycles. All fourteen original profiles
remain in size, timing and memory analysis against frozen R165, without source
substitution. Original arithmetic/reduction/copy calibration retains
308/629/495 bytes and 114,101/128,262/46,499 cycles across 626 calls. No competitors
are rebuilt or re-ranked in this round.

Fourteen of 344 corpus pairs shrink and run faster, saving 486 PRG bytes and
2,213 aggregate cycles. No image grows or runs slower relative to R165. The
prior word-comparison tradeoff is recovered: 24,508 → 24,220 cycles, now 159
below R164. Independent stepping separates -32 instruction cycles and -256
branch page penalties. The R165 +129 result remains in its immutable history;
R166 changes both instructions and placement. Corpus sums are heterogeneous,
not an application's speedup percentage.

All data/source/scratch sections, frame sizes, pointer bindings, ZP reservations
and hardware/software peaks match. Primary stack branch/leaf/nested retain
24/19/19 resident working bytes, six timed ZP bytes, 3/6/19 written software
bytes, 3/7/20 allocated bytes and 6/6/8 lifecycle hardware peaks. Arena capacity
remains 256 bytes at C800. Loaded RAM shrinks only with the code. The corpus
record checks exact STA/STX/STY/INC/DEC sequences, in addition to all maps,
source hashes and labels. R165's address specializations are already baseline.

The original 321-source pre-R137 cohort is cumulatively down 3,600 bytes /
55,784 cycles. R165's recorded slowdown and the two older R162 page penalties
remain in history, with each later round measured against its actual predecessor.

## Proof and implementation

The emitted-byte interpreter now accumulates separate SP and FP bounds at each
actual instruction. Unknown incoming bytes poison the corresponding fact;
unvisited or differing contexts never qualify as a constant. Bounds are facts
about real stores, arithmetic, saved links, joins and calls from actual main
entry, not assumptions about a source frame or a preferred caller.

The new pass matches exactly seven emitted instructions: CLC/SEC; pointer-low
LDA; immediate ADC/SBC; SP-low STA; pointer-high LDA; immediate ADC/SBC; SP-high
STA. Both reads must name the same SP or FP; both stores must name actual SP.
The two arithmetic operations must agree with the carry setup. All instructions
share a source code scope; labels or other interior entries break the match.
Comments remain. Immediates must be bytes and bindings must match the declared
private arena. The pass proves its own actual late-stage assembly, after R165.

The incoming pointer and wide result must lie within the arena, including its
one-past end, with no target wrapping or subtraction underflow. The replacement
writes identical low/high bytes in the same order. Final A and N/Z come from
the same resulting high byte; X/Y and other flags are untouched. If C is demanded,
CLC/SEC reproduces its known result. If false V is demanded, CLV reproduces it.
Demanded true V declines because the CPU has no SETV instruction and an extra
memory read is not justified. Dead C/V setup may disappear under the final CFG
query. This is binary arithmetic under the documented D-clear source ABI.
Every accepted packet shrinks, preserving labels and relative branch spans.

The source-private domain, physical-stack, whole-image and canonical runtime
trap audits still apply. Public/module, source arena/code/ZP/hardware observers,
unknown aliases/effects, mixed/unknown callers, malformed packets and exhausted
proof budgets keep the original code. No pointer store, source/frame byte,
reservation, public interface, compiler flag or language feature changes.

Eight new unit tests cover live and independently dead C/V, exact stores, low
carry, FP subtraction/borrow, exact-fit end, wrapping/out-of-arena/unreachable
packets, unknown/ambiguous SP and FP contexts, malformed arithmetic and interior
labels, public/observer paths and forged bindings. The disabled-pass failures
remain. An old backend bridge test expected ADC/SBC text in final output; it now
checks that exact bridge at the real pre-leaf checkpoint and retains the ordered
final parameter/link/SP-store/call/return checks. Its original failure is saved.

Oscar64's known-register identities and agreement-only merges continue to inform
the actual-context proof. Prog8's flag-sensitive peepholes reinforce separate
C/V demand. This is independent implementation, with no copied upstream code;
pinned local reference revisions remain those recorded in R165.

## Verification and host cost

Final gates pass 1,145 Zig tests plus fourteen report tests; full host has 229
language passes, 571 compile failures, nine runtime failures and 109 smoke cases.
All 74 section-marker fixtures remain byte-neutral. The 103 public/module/
placement PRGs and 818 module/disk sidecars remain identical.

The unchanged source-role Peddle engine checks actual callee entry/RTS
A/X/Y/P/SP, typed parameters, ordered live source writes, initialized locals,
returns, activation order, saved links, restored pointers, ordinary RAM and
caller/arena canaries. All final states match, including zero differences in
finally dead frame bytes. Fourteen original profiles cover 974,848 paired inputs;
six placements 417,792; word wrappers 2,949,120; live locals 327,680; mixed caller
contexts 278,528. Total: 4,947,968 native pairs. Unknown/mixed contexts retain the
old packets, rather than specializing one preferred caller.

Twelve separate complete-program pairs check zero/one/255 iterations, exact fit
and one-byte-short overflow with relocated SP/FP and page-crossing arenas.
Insufficient-arena images remain byte-identical to R165. A focused two-step VICE
plan passes the original nested FFFF/FF recurrence in the twenty-byte C8FD/E0
arena with normal interrupts. The fresh 626-call older calibration is unchanged.

Alternating Debug compiler subprocess medians retain raw samples and dispersion.
Static examples range -0.10% to +0.32%; spreadsheet/game controls -0.80% / +0.04%;
branch/leaf/expression stack controls +0.62% / +1.40% / +1.21%. Affected ABI nested
costs 83.719 → 92.401 ms (+10.37%), primary nested 102.923 → 114.000 ms (+10.76%).
These exclude 64tass and are local wall times, not target CPU timings or statistical
claims. Additional proof work has a host cost; sharing analysis in future must
preserve immutable-input validity.

Next target remaining SP/FP byte reloads in save/copy/restore packets. Replace
only a byte agreed across all actual contexts with an equivalent immediate load,
retaining A/X/Y/NZ and every store. A singleton word bound proves either byte;
minimum and maximum in one page prove a constant high byte. Equal endpoint low
bytes alone do not prove agreement across pages. Unknown or genuinely varying
bytes keep fallback. Re-prove the exact input and measure all fourteen profiles.
The unused canonical trap remains a separate helper-pruning size opportunity.

Frozen compiler SHA-256:
`dfaa78e3248db5ea8f6435dada14467804578a9bc983dc8e37d0135ddef124eb`.
Immutable evidence is `AgentWorking/optimization/round166-*`; raw compilers,
commands, artifacts and logs are under `build/opt-after/round166/`.
