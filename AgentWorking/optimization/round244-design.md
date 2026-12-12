# R244: source-bound finite parity membership

The actual original and idiomatic Tic renderer improve by 0.407%/0.401%
across the retained 4,608-case full-byte cohort. The explicitly labeled subset
of 54 existing samples whose Cell bytes are 0..2 and cursor is 0..8 improves
2.090%/2.061%; 36 improve and 18 stay exact. No sampled case regresses.
These are renderer timings, not whole-game elapsed improvements. The subset
is not a new timing run or all possible legal game states. Preserve both
cohorts and denominators. Frozen record/installation evidence determines
acceptance. Broad goal active; main thread only.

## Technique and proof

`parity_membership.zig` recognizes an original boolean return expression that
compares one full u8 parameter against the ordered finite set `{0,2,...,last}`.
It accepts at least three terms, with `last<=254`. Nested ordinary if-return
bodies are supported. Arbitrary values, side-effecting expressions, different
variables/types or nonprogressions retain normal output. The original AST,
full parameter values, frame allocations and every real call remain intact.

Reuse the complete regional source/native/control/origin/observer certificate.
The selected actual native block must load the same owned ordinary 0200+ RAM
byte, compare zero first and branch to a retained SEC/JMP-to-one fast path.
Its full old decision permits only that ordinary byte load, literal LDA/CMP,
SEC, BEQ/BNE/JMP and one final RTS. Every instruction, including unreachable
ones, is checked. All branches stay inside the decision. Any retained external
control entering the removed middle, unknown source notes or unsupported
effect declines. No public/configured/placed/stack/module/DLL admission changes.

The production pass evaluates every original byte and both incoming carry
states (512 cases). Source result and complete affected A/C/N/Z must agree;
the whitelisted instructions preserve X/Y/V/D/I/SP and all memory. The initial
LDA kills arbitrary incoming A/N/Z. In particular the current disjunction
materializer sets C on its false path too: C is not the boolean result.
Candidate mismatch, cycle, unknown instruction or escaping branch declines.

Keep the original LDA/CMP-zero/BEQ and its entire zero fast-path suffix at the
same physical addresses. Replace only the slow middle with six instructions:
`CMP #(last+1); BCS original_false; AND #1; EOR #1; SEC; JMP original_done`.
The unsigned bound protects all 256 byte values; it does not narrow the source
domain. The branch displacement is proved from exact restricted instruction
widths. All original middle labels remain in assembly order, with unreachable
NOP padding before the original fast suffix. This replaces 57 old decision
bytes by 12 new instruction bytes plus 45 NOP bytes, preserving subsequent
instruction addresses. NOPs keep the existing strict code-region parser
authoritative; no new directive parsing exception or fresh label is needed.
Independent exhaustive interpretation rejects execution of any padding NOP.

The map's code-label alias order changes when unused labels share an address;
normalize that list for comparison, preserving exact label membership and every
other map field. Assembly label ordering/identifiers stay exact. All source
entries/RTS, actual JSR sites/targets, data/frame/table allocations and the
original zero/suffix addresses remain exact. No source semantic/ABI exception,
flags, source rewriting, logical call substitution or CPU/parameter masking.

## Measurements

| Complete renderer | R243 cycles | R244 cycles | Fewer |
|---|---:|---:|---:|
| Original, all 4,608 samples | 146,906,186 | 146,308,554 | 0.407% |
| Idiomatic, all 4,608 samples | 147,524,510 | 146,932,214 | 0.401% |
| Original, labeled 54 valid-game samples | 1,735,902 | 1,699,614 | 2.090% |
| Idiomatic, labeled 54 valid-game samples | 1,745,136 | 1,709,172 | 2.061% |

This changes X-glyph membership decisions; other glyphs stay exact. Empty-board
startup remains 39,056/39,036 cycles. Deterministic ROM-stub key replay totals
30,617,534→30,523,902 and 30,597,249→30,504,453; retain the environment scope.
The 741,347-sample helper cohorts improve 66,136,457→66,116,743 and
66,231,627→66,211,423 cycles with no regression, including complete u8/ambient
flag controls. Do not present those small aggregate figures as a standalone
helper speedup across only the affected cases.

PRGs remain 7,518/7,677 bytes; working allocation 260/248 bytes. Spreadsheet
is byte-exact at 35,058 bytes. Existing `.fill` totals stay 420/469 bytes, with
45 additional bytes of unreachable interior NOP padding per renderer. This
does not save PRG, loaded RAM, arenas, capacity, frames, ZP or hardware-stack
allocation. Peaks stay renderer7/startup11/key-replay16/isolated-helper3 bytes.

## Verification and history

Three new tests cover both complete applications/AST/types/calls/ordered labels,
changed truth/carry/effects/interior entries/cycles and source/public/physical
observer fallbacks. Final source-bound CLI is
`42992d05b8562527c699749e2708d9975d167ce32a11dc085428f8fb5a5ff050`.
1,604 unit tests, full host suite, 74 assembler section fixtures, 1,492,518
native pairs and one two-app 46-step interactive normal-IRQ/KERNAL VICE batch
pass. Independent actual CLI source inventory binds the shared pre-membership
stage to saved R243 normal assembly and the shared rewrite to final output.
Independent complete instruction reconstruction and 512-byte/carry truth/flag
cases per app bind exactly the stated edit, addresses and original typed ABI.

Reuse the exact unmodified prior Peddle checker with a newly bound plan selecting
ZERO private-formal projections. Every ordinary/source/formal/HW write stays
fully ordered, every source entry/RTS raw AXYP/SP and full own formals matches,
all actual own return bytes are checked, and complete final data compare. All
31 source functions are observed per app and independent Board glyph/color
oracles remain. Raw hardware-page differences are zero in every mode, stronger
than only return-role correspondence. Wrong upper bound/parity/omitted SEC
faults must fail, including the otherwise-correct-result missing-carry fault.

All 34 original static/stack profile and first-class paired-example emissions
are fresh exact controls; accepted 7,070/2,048 prior timings are explicitly
reused by exact PRG/assembly/labels/maps. Preserve 117 source/ABI/arena/ZP
artifacts, 103 module images/818 sidecars, all original/prior/additive baselines
and every historical short-case regression. Of 356 corpus inputs only the two
full app images change, at unchanged sizes. All 350 host timings/354 other
images stay exact; original321 history remains −6,654B/−124,290 host cycles,
with 35 additive inputs separate.

Development diagnostics are retained. The first negative test used original
numeric labels against the idiomatic source; it now uses the matching fixture.
An audit-only source-name field was overwritten by an ABI-loop local variable;
it was corrected before freezing. Exact execution-relevant binding rows, plans,
images, faults and logs were checked unchanged; prior metadata and explicit
refresh provenance remain. No test execution is falsely counted as repeated.

## Next highest-impact increment

Prefer a shared loop-capture high-zero consumer next: positive ranges below
256 repeatedly materialize the full capture word's zero high byte. Prove the
actual counter/capture/entry/native write/alias contracts, publish that high
byte once with the existing zero preheader value, and remove the dead body
LDA-zero only when its A/N/Z are killed before all consumers. Keep the full
usize/u16 capture and its low writes. Estimate approximately 450 cycles per
Board here; confirm from actual output, not a gain claim. This should reuse
R242/R243 proof machinery more economically than another admission-only round.

Then compare private pure-helper high-store coalescing, residual stack/recurrence
work and broader regional admission of the existing single-call leaf inliner.
The current leaf inliner rejects complete apps with inline assembly and lacks
general multi-return admission; explicit callconv/static entries remain roots
and the real-call ABI examples must stay genuine. A stronger transform needs
an explicit source/native no-observer/lifetime or logical private-call proof;
never ignore intermediate writes, SP, flags or hardware bytes without it.
Measure a ReleaseSafe host verification profile as a separate throughput
experiment before broad adoption: current Debug unit/CLI gates take minutes.
Do not change target results, source flags or public interfaces to speed checks.
