# R163: byte induction through proved software-stack pointers

The original nested stack workload now uses the existing byte-bound induction
rewrite despite its indirect frame links. Its unchanged primary source falls
from 534 to 512 PRG bytes and 5,405,775 to 5,125,671 cycles across 225 calls:
4.12% smaller and 5.18% fewer cycles. No language feature, memory policy, flag,
calling convention, or frame allocation was added. Existing first-class
`memory {}` and `callconv(.static/.stack)` declarations remain the inputs.

| Primary profile | R162 → R163 PRG bytes | Stepped Peddle cycles |
| --- | ---: | ---: |
| Static branch | 329 → 329 | 1,520,053 → 1,520,053 |
| Static leaf | 263 → 263 | 1,362,885 → 1,362,885 |
| Static nested | 377 → 377 | 3,030,741 → 3,030,741 |
| Stack branch, 257 cases | 353 → 353 | 1,696,613 → 1,696,613 |
| Stack leaf, 225 cases | 295 → 295 | 1,692,135 → 1,692,135 |
| Stack nested, 225 cases | 534 → 512 | 5,405,775 → 5,125,671 |

The six separate default-entry controls show the same nested stack gain and
retain their other costs. The separate expression static/stack pair stays
247/279 bytes and 1,127,045/1,424,135 cycles across 225 calls each. All fourteen
profiles remain in size/performance analysis, using their frozen source-family
baselines. The three original arithmetic/reduction/copy calibrations retain
308/629/495 bytes and 114,101/128,262/46,499 cycles across 626 calls. Competitors
were not rebuilt or re-ranked.

Across the existing 344-source corpus, only ABI `nested_stack.zp64` changes:
-22 bytes / -1,256 cycles. No corpus image grows or slows relative to R162.
R162's two three-cycle branch-page penalties remain in that prior baseline;
they have not silently been corrected or removed from history. The original
321-source pre-R137 cohort is now down 3,022 bytes / 51,046 cycles. This sums
heterogeneous fixtures and is not a single application speedup percentage.

The primary nested stack profile keeps 19 working data bytes, a 256-byte arena,
19 written arena bytes, 20 allocated software bytes, six timed ZP bytes and an
eight-byte lifecycle hardware-stack peak. All source slots and physical claims
match. Its static counterpart keeps 35 working bytes. Both resident counter
bytes remain, with the initial high-zero store; the low-only INC/CLV latch no
longer rewrites an already-zero high byte. Code occupies 22 fewer loaded RAM
bytes; data and arena capacity are not reclaimed.

## Proof design

`stack_pointer_proof.zig` starts from unknown registers and memory at actual
main entry. It follows emitted instructions, not a frame annotation or inferred
pointer name. A finite interprocedural constant analysis tracks A/X/Y, C/Z/N/V,
actual fixed ZP equates, arena bytes and canonical resident cells. Literal and
alias bindings must be unique. Named resident frames must remain ordinary low
RAM, and a fixed numeric address cannot silently alias an imprecisely placed
symbolic frame. Untracked disjoint external data reads have unknown values.

The analysis models recognized loads, stores, transfers, binary ADC/SBC,
comparisons, simple logical/index operations and hardware saves conservatively.
PLA loses its abstract value; unknown effects do not invent a constant.
Branches with unknown conditions take both successors. Joins retain a constant
only if all incoming paths agree. Loops converge by losing facts, rather than
by assuming an iteration count or executing selected sample inputs. Calls follow
actual emitted source bodies and merge their returns, preserving saved-parent
link values only when actual stores and loads prove them. Recursive/unknown
calls decline; an actual RTS-only helper has no software-memory/register effect.
Unsupported opcodes/addressing, aliases, unknown pointer/index or an exhausted
analysis budget retain the old lowering. Current bounds are 8,192 tracked cells
and 8,000,000 copied cells across the analysis; these are internal proof resource
limits, not compiler flags or language limits.

Only actual SP/FP indirect-Y instructions whose complete effective address is
inside the private arena in every reached context receive a raw-line permission.
The R155/R161 closed-call proof independently requires ordinary resident counter
bounds disjoint from that arena and all ZP fields. Other loop-analysis consumers
receive no certificate and keep their old rules. Exact canonical overflow edges
terminate an abstract path; arbitrary BRK/RTI and malformed packets do not qualify.
The final R162 opt-in whole-image/trap/physical-observer audit must still pass.
Public/module and source image/arena/ZP/hardware observers retain fallback. This
is closed-program proof under the existing binary-mode source ABI, not a foreign
entry-state or BCD arithmetic contract.

There was also a pipeline obstacle: a program containing the overflow BRK reaches
this pass before stack-aware branch shortening. Its guard is BCC-body/JMP-done,
rather than the already-shortened BCS-done form. The matcher accepts both exact
unsigned guards and explicitly checks the additional legal header-to-body edge.
All statement/helper labels keep their spelling and order. Canonical zero
initialization, byte bound, unit latch, every incoming edge and every body/callee
write remain checked. Removal-aware X-demand still accounts for every header
and latch instruction that disappears. The allocated word and initial high-zero
store remain; low INC plus CLV retains the prior high-ADC overflow result.

The initial unit setup attempted to embed an example outside the Zig module
root, then used unoptimized emission with the wrong guard stage. Final units
read the real example from the project root and use the existing pre-leaf
pipeline checkpoint. A copied frozen R162 pass fails all three new positive
cases at this canonical stage; the final pass accepts them. Corrupted pointer
initialization, parent links, unknown Y, forged equates, foreign/recursive calls,
malformed traps and inverted/noncanonical split guards are rejected. All failed
setup/diagnostic logs are retained, without weakening the final proof.

## Verification and reference lessons

Final verification passes 1,123 Zig tests plus 14 report tests; full host has
229 language passes, 571 compile failures, nine runtime failures and 109 smoke
cases. All 74 section-marker fixtures stay byte-neutral. All 103 module/placement
PRGs and 818 module/disk sidecars remain identical.

The unchanged strengthened Peddle engine checks raw A/X/Y/P/SP at stack-callee
entry and RTS before caller cleanup, alongside typed source parameters, live
writes, initialized locals, returns, activation order, saved links, caller
canaries and actual allocated ownership. Final full machine state, ordered
ports and ordinary RAM match; even finally dead arena bytes have zero differences
in every R163 native pair. Its source/binary hashes are recorded as reused R162
infrastructure; the target compiler changes independently.

- Original fourteen profiles: 974,848 paired inputs.
- Four exact-fit page/end placements: 278,528 pairs. Leaf stays byte-identical;
  nested gains at C8FD/E0 and CFEC/F7, with the same twenty-byte allocation.
- Nine unchanged expression wrappers, five FP/prefix contexts: 2,949,120 pairs.
- Live source locals in five FP/prefix contexts: 327,680 pairs.
- Separate mixed-caller profile: 278,528 pairs. Main calls the original benchmark
  directly and through an active stack relay, forcing ambiguous source FP context.
  Native benchmark entry is checked at caller prefixes 0/7/127/193, exhausting
  word seeds at count one and all byte counts for sixteen edge seeds.

Total native pairs: 4,808,704. The additional mixed-caller profile supplements
the original sources and does not replace any primary comparison. Twelve further
complete-program boundary pairs check counts 0/1/255 under E0/E2 and F7/F9:
twenty bytes fit, nineteen bytes trap at nonzero counts, with exact results,
allocated peaks, restored hardware state and both arena canaries checked.
Insufficient-arena images stay byte-identical to R162. The first harness still
required every image to shrink, a leftover R162-specific assertion; it was changed
to assert byte-identical fallback for insufficient arenas and actual shrink for
exact fit. Numerical behavior checks were unchanged. Traps stop at entry before
BRK, making no claim about KERNAL BRK-handler timing or displayed code addresses.
One focused two-step VICE plan passes the original nested FFFF/FF recurrence in
an exact-fit C8FD/E0 arena with normal interrupts.

Oscar64's pinned `NativeRegisterDataSet::Intersect` retains a register constant
only when incoming data agrees; its range-aware wrapping decisions informed
R155. R163 applies these lessons through an independent emitted-byte constant
lattice, actual pointer/link effects and the existing range-bounded counter
rewrite. Prog8's staged-load elimination remains the reference for R162's
available-value pass, which runs after this shorter counter packet. No upstream
code was copied. Pinned reference revisions remain Oscar64
`443e3232275d43e02928c5f39681ccf4186afeb8` and Prog8
`f5981a9817b8c855ebb82478cee968001b3aa4cd` in saved local research.

Frozen target compiler SHA-256:
`9b638b9652dd2768b935dc3b60b84c3313d1f50ee3b282174e74316aac8e1282`.
Immutable snapshots, patch and native/VICE evidence are
`AgentWorking/optimization/round163-*`; raw artifacts, actual before/after
compilers, commands and logs are `build/opt-after/round163/`. Compiler subprocess
wall-time samples are recorded separately from target CPU timing. Earlier reports
are unchanged.

Alternating Debug compiler wall-time medians change -0.25% to +0.71% for the
static examples, -0.48% / -0.63% for the large spreadsheet/game controls, and
-0.37% to +0.55% for the other small stack examples. The nested primary source
costs 73.354 → 82.077 ms (+11.89%); the smaller ABI nested fixture costs
57.233 → 64.540 ms (+12.77%) for the new analysis. Raw local samples and
dispersion are retained. These are compiler subprocess wall times excluding
the assembler, not target CPU timing or statistical guarantees.

Next target: the emitted `SP + required <= arena_end` guard inside the original
nested update. The new pointer analysis can support proving sufficient capacity
in every actual incoming context. Remove only a recognized always-safe guard
packet whose A/X/flag outputs are dead or exactly preserved; retain all demanded
CPU outputs, frame slots, overflow fallback and final image/source observer
checks. The current guard is still present, so the next size/cycle opportunity
comes directly from measured output rather than a new favorable benchmark.
