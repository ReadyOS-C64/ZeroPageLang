# R167: proved SP/FP byte loads

The original stack branching/leaf/nested workloads improve 1.46%/1.27%/1.47%
over frozen R166, with identical PRG sizes. Actual SP/FP byte loads become the
same immediate value only when every reached source context agrees. This keeps
the destination register, N/Z and all other register/flag outputs exact, while
saving one cycle per load. No store, frame, pointer binding or reservation moves.

| Primary profile | R166 → R167 PRG bytes | Peddle cycles |
| --- | ---: | ---: |
| Static branch, 257 cases | 329 → 329 | 1,520,053 → 1,520,053 |
| Static leaf, 225 cases | 263 → 263 | 1,362,885 → 1,362,885 |
| Static nested, 225 cases | 377 → 377 | 3,030,741 → 3,030,741 |
| Stack branch, 257 cases | 352 → 352 | 1,660,313 → 1,636,113 |
| Stack leaf, 225 cases | 295 → 295 | 1,692,135 → 1,670,695 |
| Stack nested, 225 cases | 472 → 472 | 4,365,687 → 4,301,463 |

The six separate default-entry controls show the same stack gains. Their static
rows retain 268/221/333 bytes and 1,479,919/1,268,125/2,914,701 cycles. The separate
expression-chain stack pair retains 279 bytes and improves 1,424,135 → 1,402,695
cycles (1.51%); its static counterpart retains 247 bytes / 1,127,045 cycles.
All fourteen profiles remain measured, with unchanged source inputs and both
calling conventions. The older three arithmetic/reduction/copy calibrations
retain 308/629/495 bytes and 114,101/128,262/46,499 cycles across 626 calls.
No competitor rebuild or source substitution is part of this round.

Of 344 corpus pairs, 28 run faster, saving 1,716 aggregate cycles. Every PRG
size, instruction count, label address and section map matches. No timing
regression occurs. The record admits only LDA/LDX/LDY SP/FP-to-immediate changes
in the complete instruction stream, keeping exact STA/STX/STY/INC/DEC sequences.
The original 321-source pre-R137 cohort is cumulatively down 3,600 bytes /
56,562 cycles. Heterogeneous cycle sums are not one application's speedup percentage.

Data, arena capacity, allocated/written software bytes and hardware peaks match.
Primary stack branch/leaf/nested retain 24/19/19 resident working bytes,
3/6/19 written arena bytes, 3/7/20 allocated software bytes, 6/6/8 lifecycle
hardware peaks and their 256-byte C800 reservation. Timed leaf and expression
profiles now touch four ZP bytes rather than six: F9/FA FP reads disappear from
the measured region. All six lifecycle ZP bytes and all reservations remain;
this reduces traffic, without reclaiming those cells. Branch/nested timed ZP
coverage remains six. The record initially assumed equal timed coverage; the
saved failure led to explicit touched-set checks for exactly F9/FA.

## Proof and reference lessons

One immutable emitted-byte certificate now plans both R166 pointer arithmetic
packets and pointer-byte loads. Loads inside a replaced packet are ignored;
other substitutions and packet-boundary pointer stores remain semantically
identical. No certificate crosses a pipeline edit, and no second interpreter
run is added for nested examples that already need packet proof. A CFG query
is constructed only when packet candidates exist.

Only ordinary LDA/LDX/LDY of the actual uniquely bound SP/FP low/high fields
qualify. A singleton word bound proves either byte; minimum and maximum in one
page prove the high byte alone. Equal low endpoints across pages do not prove
low-byte agreement. Unknown/unvisited/out-of-arena facts, mismatched bindings,
public/module/source physical/arena/code/ZP observers and unknown effects retain
fallback. All instruction widths stay unchanged, so this pass moves no branch
across a page. The underlying proof retains the existing D-clear source ABI.

Six focused tests cover all three registers, live flags/branches, stores,
partial high agreement, cross-page ambiguity, unknown-context poisoning followed
by a known caller, unreachable code, malformed operands, public/observer guards
and combined packet/load planning. Packet-only tests retain their narrow wrapper;
the production entry plans both features. One old bridge unit expected an FP
memory reload; it now checks the exact immediate and retained ordered SP stores,
calls and cleanup. Its original failure remains.

Oscar64's immediate register facts and agreement-only intersection inform the
byte proof. Prog8's `optimizeStoreLoadSame` guards branch-sensitive flags; R167
retains the load and reproduces N/Z exactly. Local references remain Oscar64
`443e3232275d43e02928c5f39681ccf4186afeb8` and Prog8
`f5981a9817b8c855ebb82478cee968001b3aa4cd`. No upstream code was copied.

## Caller-context verification

The first native local-state run failed when injecting private `root` at prefix
seven in a C8F9 arena. Its unchanged source actually creates prefixes zero/four:
the two-byte relay frame plus a two-byte saved-FP link creates four. The new
high-byte specialization exposes the mismatch when synthetic prefix seven
crosses the page. This was a test-entry scope error, not a valid source-program
failure. The failed log is retained rather than erased.

Keep private context specialization tied to real callers. The original private
fixtures are unchanged and are now exercised at both actual prefixes. Eight
additional executions start those original programs at actual `main`, vary
initial flags/registers, directly record the zero/four entries and compare all
terminal registers and every non-code memory byte. Separate exported root and
benchmark variants retain the entire old zero/seven/127/193 matrix. Both compiler
versions must emit identical PRGs for those public variants; they retain general
addressing and all frame protections. No arbitrary public caller case was dropped.
This expands the proof instead of constraining optimization to a forged private
entry state. Exported/public versus private-call-context rules already govern
absolute frame accesses; an ABI-policy retention root alone is not evidence
that an injected machine state is reachable from the source.

Final checks pass 1,151 Zig tests plus fourteen report tests; full host has 229
language passes, 571 compile failures, nine runtime failures and 109 smoke cases.
All 74 section-marker fixtures remain byte-neutral. All 103 module/placement
PRGs and 818 module/disk sidecars remain identical.

The independent Peddle comparator covers raw callee entry/RTS A/X/Y/P/SP, typed
parameters, ordered live source writes, initialized locals, returns, activation
order, saved links, restored pointers, ordinary RAM and caller/arena canaries.
All states match, including zero final dead-frame byte differences:

- Fourteen original profiles: 974,848 pairs.
- Six page/ZP/arena placements: 417,792 pairs.
- Unchanged word wrappers: 2,949,120 pairs.
- Private actual-context and exported local controls: 458,752 pairs.
- Private actual-context and exported nested controls: 417,792 pairs.

Total: 5,218,304 native pairs. Eight additional original-main pairs establish
real caller contexts. Twelve complete exact-fit/overflow pairs now compare
terminal registers and every non-code byte, including physical-stack bytes.
Guards remain on trapping paths, though proved loads inside them can specialize;
old byte-identity expectations are replaced with stronger actual-state checks.
Both pointer placements, zero/one/255 iterations, independent result recurrence
and canaries pass. A focused two-step VICE plan passes the original nested
FFFF/FF recurrence in the twenty-byte C8FD/E0 arena with normal interrupts.

Alternating Debug subprocess medians are static -0.91% to -0.31%, spreadsheet/
game +0.02% / -0.36%, affected ABI nested +0.30%, primary nested -0.45%.
Branch/leaf/expression stack cost +8.36%/+9.27%/+8.05% because their old fast path
did not need packet proof. Shared proof keeps nested host cost near baseline.
Raw dispersion remains; measurements ran alongside separate native proofs,
exclude 64tass and are indicative wall times, not target CPU/statistical claims.

Frozen compiler SHA-256:
`262f6fe4e26d55767b74a0b87208489d12cf19ff083e39001d76ecf58e512941`.
Immutable snapshots, patch and evidence are `AgentWorking/optimization/round167-*`;
raw compilers, logs, commands and artifacts remain `build/opt-after/round167/`.

Next target arithmetic scratch traffic in `workload_mix` and `workload_update`.
The mix stores a computed word, loads the other word and adds the stored word:
commuting that final binary addition can retain A/X and remove both reloads while
keeping the scratch stores and exact C/V/N/Z. Two word self-add packets can use
ASL/ROL when final V is proved dead. Validate ordinary private operands and
alias/entry/flag guards before enabling either; preserve every store and measure
both conventions. The unreferenced canonical trap remains a separate size target.
