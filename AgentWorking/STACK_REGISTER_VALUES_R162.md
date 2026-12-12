# R162: available byte values in private software arenas

The original nested stack workload now forwards values already held in A/X/Y
through fixed software-arena cells. It drops from 561 to 534 PRG bytes and
5,664,921 to 5,405,775 cycles across the unchanged 225-case primary profile:
4.81% smaller and 4.57% fewer cycles. Branch and leaf also shrink. The matching
static profiles remain byte-identical to R161. Existing `memory {}` and
`callconv(.static/.stack)` artifacts supply policy; no syntax or flags were added.

| Primary profile | R161 → R162 bytes | Peddle cycles | Fewer cycles |
| --- | ---: | ---: | ---: |
| Static branch | 329 → 329 | 1,520,053 → 1,520,053 | 0% |
| Static leaf | 263 → 263 | 1,362,885 → 1,362,885 | 0% |
| Static nested | 377 → 377 | 3,030,741 → 3,030,741 | 0% |
| Stack branch, 257 cases | 363 → 353 | 1,699,697 → 1,696,613 | 0.18% |
| Stack leaf, 225 cases | 304 → 295 | 1,694,385 → 1,692,135 | 0.13% |
| Stack nested, 225 cases | 561 → 534 | 5,664,921 → 5,405,775 | 4.57% |

The six separate default-entry controls have the same stack deltas and retain
all static costs. The separate expression-chain stack pair saves 288 → 279
bytes / 1,426,385 → 1,424,135 cycles (0.16%); its static counterpart stays
247 bytes / 1,127,045 cycles. Both expression rows use 225 calls. The original
arithmetic/reduction/copy calibration remains 308/629/495 bytes and
114,101/128,262/46,499 cycles across 626 calls. No competitor was rebuilt or
re-ranked; each source family retains its own saved baseline.

All 344 corpus artifacts have paired R161 and R162 measurements. Thirty-three
shrink by 325 bytes, saving a net 1,449 stepped cycles. No image grows. Two
fixtures shrink but each takes three extra cycles: `stack_literal_expressions`
saves six bytes; `word_low_zero` saves thirteen. Separate actual-instruction
traces reproduce both old/new host cycle totals and assertion counts. Their
only timing-category change is +3 branch page-crossing cycles each; base branch,
indexed-access and all other instruction cycles match. Keep these regressions
visible, rather than asserting universal speedup from code shrink.

The original 321-source pre-R137 cohort is cumulatively down 3,000 PRG bytes /
49,790 cycles. This is a sum over heterogeneous fixtures, not an application
speedup percentage. Newer sources retain their separately frozen baselines.

## Storage and machine proof

The pass extends R156's existing value numbers to exact numeric bytes only in
a proven private C000-D000 software arena. R161's private-source, hardware/image
observer and unique configured SP/FP binding checks remain prerequisites for
stack policies. Canonical symbolic resident cells and numeric arena bytes have
distinct key types; no synthetic storage frame is invented. A symbolic frame
must lie wholly outside the arena before the two key types imply disjointness.
Equal numeric bytes alias; distinct numeric bytes are disjoint. A write
invalidates overlapping memory facts, while the old value in a register stays
a different value. Unknown aliases cannot be classified as private RAM.

All stores and source slots remain. Loads may become a legal A/X/Y transfer or
a known byte literal. A redundant load disappears only when its N/Z result is
dead under the maximally removed candidate set. Calls, labels/control entries,
processor-mode and hardware-stack effects, unknown memory and indirect/indexed
accesses still clear facts. SP/FP field accesses themselves are not forwarded.
Additional public roots, modules, placements and source observers retain
fallback. All-static behavior and the older image-proof consumers are unchanged.

The first draft improved branch and leaf but left nested untouched because its
whole-image audit rejected the overflow BRK. The final pass uses a separate
opt-in audit that shares the existing branch-layout recognizer for exactly the
complete runtime `zeropage_stack_overflow_trap: BRK; JMP self` section. Every
trap instruction, guard and edge stays. Arbitrary BRK/RTI, extra entries or
instructions, wrong owners and code/physical-stack observers still decline.
The general image audit is not relaxed for other optimizers. Trapped tests stop
at trap entry; this does not claim identical KERNAL BRK-handler timing or a
stable displayed machine PC after private code is relocated.

Resident working bytes remain 24/19/19 for primary stack branch/leaf/nested;
written arena high-water remains 3/6/19. Allocated software peaks stay 3/7/20,
and each original arena reserves 256 bytes. Primary lifecycle hardware peaks
stay 6/6/8 bytes; timed software-pointer plus runtime ZP use stays six bytes.
Expression stack stays 19 working bytes, four written/five allocated bytes and
six lifecycle hardware bytes. Static data, all source frames, scratch sections
and every physical zero-page claim are identical. Smaller images occupy fewer
loaded RAM bytes; data and arena capacity have not been reclaimed. The report
independently compares emitted STA/STX/STY/INC/DEC sequences across all corpus
pairs, alongside maps, source hashes, labels, peaks and section ownership.

## Verification and references

Final verification passes 1,116 Zig tests plus 14 report tests; the full host
suite has 229 language passes, 571 compile failures, nine runtime failures and
109 smoke cases. All 74 section-marker fixtures remain byte-neutral. All 103
module/placement PRGs and 818 module/disk sidecars stay identical.

The native source-role engine now also compares raw A/X/Y/P/SP at actual stack
callee entry and RTS, before caller cleanup can mask flags. Typed parameter
entry, live source writes, initialized source cells, returns, activation order,
parent links, allocated ownership, restored SP/FP and caller canaries remain
checked. Final machine state, ordered ports and ordinary RAM agree. Even the
finally dead arena bytes have zero differences in every R162 native pair.
The existing D-clear source ABI applies.

- Fourteen original profiles: 974,848 pairs; every word seed at count one and
  sixteen edge seeds at every byte count.
- Four exact-fit placements: 278,528 pairs. Leaf uses seven bytes and nested
  twenty; C8FD/E0 crosses a page, F7/F9 placements end exactly at D000.
- Nine unchanged mixed-expression wrappers, known FP plus four ambiguous-FP
  caller prefixes: 2,949,120 pairs. Includes recursion, reverse constants,
  general and commuted arithmetic, byte and widening results.
- Live source locals across a child call in five FP/prefix contexts: 327,680
  pairs. Total native pairs: 4,530,176.
- Twelve additional complete-program boundary pairs check zero/one/255 loop
  counts at C8FD under E0/E2 and F7/F9. Nineteen bytes must overflow at nonzero
  counts; twenty bytes fit. Results use an independent recurrence; actual
  allocation peaks, hardware restoration and both arena canaries are checked.
- One focused two-step VICE plan runs the original nested recurrence at FFFF/FF
  in an exact-fit twenty-byte C8FD/E0 arena under normal interrupts.

The first four native families use the same R160/R161 source text and oracles;
only separately placed boundary variants change addresses/capacity. This round
changes no ALU recipe. R160's independent raw arithmetic CZNV oracle remains
historical evidence and is not counted again as new R162 work.

Oscar64's pinned `NativeRegisterData::SameData` distinguishes zero-page,
absolute and indexed value identities, including linker object and alias flags.
This informs retaining precise address identity and invalidating aliases rather
than matching instruction spelling alone. Prog8's pinned
`optimizeUnneededTempvarInAdd` shows the value of eliminating staged load/add
traffic. R162 independently extends the existing available-value engine and
keeps stores, with explicit private domains and N/Z proof. No upstream code is
copied. References remain Oscar64 revision
`443e3232275d43e02928c5f39681ccf4186afeb8` and Prog8 revision
`f5981a9817b8c855ebb82478cee968001b3aa4cd`, in the saved optimization research.

Alternating Debug compiler subprocess samples excluding the assembler show
static examples -0.16% to +0.22%, spreadsheet +0.18%, game -0.39%. Small stack
examples cost +8.36% to +13.07% (about 5.4–8.1 ms) for the additional proof/state
work. Raw local samples and dispersion are retained; these are compiler wall
times, not target CPU results or a statistical guarantee.

Frozen compiler SHA-256:
`d033bc8fae640d7d39a0c1aa9814395d8d2b39975bd9a8c9f7d4c7fa71d5cfaa`.
Immutable manifests, patch, corpus comparison, trace evidence and native/VICE
proofs are `AgentWorking/optimization/round162-*`. Raw images, scripts, commands,
logs and before/after compilers are under `build/opt-after/round162/`. The
superseded draft compiler and matrices and deliberately stopped partial host
run are retained in `draft-without-trap-audit/`; final gates use only the final
compiler. No earlier round is rewritten.

Next target: the original nested driver's still-word-sized byte-bound counter.
Prove the actual SP/FP initialization/update packets stay in a domain disjoint
from the resident counter, including indirect effective addresses and known
nonreturning overflow edges. Reuse the exact trap recognizer and whole-image
audit; do not certify a pointee merely from its pointer's name. Keep canonical
counter/header/latch and removal-aware X/flag requirements. The two three-cycle
page penalties are a separate future layout target, not a correctness blocker.
