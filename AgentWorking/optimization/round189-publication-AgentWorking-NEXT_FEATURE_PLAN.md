# Next Optimizer Work: Forwarded Snapshots and Affine Data Flow

R189 is verified/frozen. Balanced PHA/PLA windows now permit the same readonly
private word coalescing without deleting any hardware operation. Two corpus
fixtures save16 B/5696cy with4 B actual data reclaimed; the new XOR fixture is
298→290 B/75756→70572cy. New same-source R188/R189 profiles: shared XOR/static
293→285 B/1623609→1536321cy; direct XOR/static277→269 B/1339923→1252635cy;
direct addition/static289→281 B/1467465→1381705cy. Matched XOR/stack399 B/
2699637cy stays identical. Each changed static row loses6 code+2 data bytes;
all page effects, ZP claims and stack footprints remain equal. Original14
profiles/six public sources remain identical to R188. Common321 exact-input
R137–189 totals-5494 B/-71867cy.1328 Zig+14 reports/fullhost230+571+9+109/
74sections/four VICE steps pass.278528 fresh full-hardware source pairs; reused
private/public protocols are separate. [R189](BALANCED_PARAMETER_ALIAS_R189.md).
Compilerc37189e5674500165ce23afbf432eb440397fddbdd46b4254679cc6c188430cc.

The next concrete traffic target is in the original nested benchmark, which
remains312 B/2144341cy. Inspect actual workload_update assembly first. It
publishes STA workload_update_left; STX workload_update_left+1 and immediately
copies those same live A/X values with STA workload_mix_word; STX ...+1. The
inlined pure mix reads that formal while left remains unchanged through later
argument evaluation and inline_end (and is read again afterward). The current
new coalescer requires LDX actual+1/LDA actual immediately before the snapshot,
so it deliberately misses this forwarded publication. The older
leaf_coalescing.zig already recognizes a publication form in its narrower
one-param/one-return proof: reuse its lesson, not a broad gate removal.

Extend the exact snapshot alternatives to a complete adjacent actual STA/STX
publication followed by the complete formal STA/STX. Keep the actual publication,
all raw flags/registers and every source event. Equality begins only after both
actual bytes are stored; no alternate entry, clobber, alias or mutation may
intervene. Audit whole source/target allocations and all references as before.
Tests must reject mismatched high-byte registers, partial/interleaved writes,
source/target overlap, caller changes during later arguments/body, and public/
configured/module/observer cases. Extend independent source/read/allocation
certificates from actual old publication instructions and addresses; full raw
CPU/source/ordinary-RAM/hardware checks stay. Reuse the original14 profiles and
all four new parameter profiles with both conventions and immutable R189
baseline. Unimplemented ceiling for primary/default nested:6 code+2 data bytes
and8cy/iteration (~85632 aggregate instruction cycles), subject to actual
eligibility and layout effects; no gain is claimed yet.

A related later target is mix_salt: LDX #0/LDA workload_update_input publishes
its word, but only the low formal byte is read. Do not assume the actual word's
high byte equalsX from its type. Either prove the value from all actual callers
or make a precise per-byte read-alias certificate while retaining the complete
logical parameter snapshot. Source params must keep their declared values even
when only some physical bytes are needed.

Then address the larger affine gap to Oscar: carry index*4 by4 and salt by1
instead of recomputing their word arithmetic each iteration. Inspect real
producer/source events before choosing the pass. workload_update's delta is
already virtual storage, but its i/2i/4i assignments remain logical consumers;
do not erase those values or bypass their proof. Derive them from certified
stable values if adding source reconstruction, independently of production IDs.
Keep zero/one/255 trips, overflow, repeat calls, loops, clobbers/escapes, public
roots and both conventions in the performance/size/RAM report. Source arithmetic
reformulation is not an optimizer gain. The R185 pinned competitor comparison
stays separate until more internal progress.

R189 verifier lessons: retained R188 aliases need their exact read points in
both phases, with actual source snapshot/stability reproof. Normalize incidental
cell IDs by source identity before oracle transfer. A static call from a live
software-stack frame owns a two-byte saved-FP link; bind its real source caller/
callee policies and actual JSR PC, then retain dynamic exact FP/SP/link/bounds
checks. Control.order denotes a target source line, not the origin instruction.
No broad arena/read/HW mask is justified. Original strong comparators remain
unchanged; the test-only XOR variant adds only an independent recurrence oracle.

Main thread only. Preserve dirty migration/refactor, source-owned memory/callconv
artifacts, label namespaces, public/module/DLL/placement contracts and BASIC/
KERNAL/IRQ/restore rules. No worktree/reset/commit/remote actions. Use targeted
Peddle before full host and focused VICE. Keep source/input domains, repeated
hardware replays, sampled measurements and exact-protocol transfers separate.

The spreadsheet's next measured optimization is to compare page-batched reads
of visible cached results against the current per-cell DMA path. Use the
included 1,536-cell chain to separately measure initial evaluation, warmed
scrolling, and editing. Keep the REU sheet authoritative, avoid moving the
engine into the cold window, and report both target RAM and behavior in VICE.
On the language side, a compact constant-length screen-string loop and
function-scoped imported loop labels would simplify this larger app. See
[the implementation notes](SPREADSHEET.md).

The spreadsheet evaluator currently evaluates both sides of `IF`. Lazy
branches need the dependency walk and the evaluator to share branch decisions,
including cycle detection. Measure parser and resident code size before adding
that machinery. The named overlay window starts at $A000.

Extend the machine declaration checks with precise source spans for bad region claims, section names, and DLL row references. Keep the pinned Zig parser and existing runtime records. The next language design question is whether an explicit placement annotation in a local source import should resolve against the root application map. The current application-owned placement rule keeps ownership local.

Connect the record-pointer and footprint checks to table forwarding.
Audit direct and indexed memory operands for aliases of the staged
indices and table bytes. Treat an unknown write or observer as a
reason to keep the staged code. Bound X at the table accesses and
recheck the read footprints after shrinking the image. Then use the
measured table rewrite, which saves 15
bytes and 27,909–29,112 cycles in the three core layouts. The exhaustive
winner replay covers both board locations. See `INDEX_LOAD_FORWARDING.md`.

The Round 122 table prototype selects the managed scalar layout. Its
whole-image write audit still needs to rule out writes to executable
bytes outside the staged slots and parameter pairs. A full-byte write
bound can extend beyond a record into following code. Use source
bounds or a retained-instruction index proof before enabling the pass.
The prototype and diffs are in `build/opt-after/round122/`.

R146 closes the preexisting stack word comparison, declared-return width and
ordered-comparison validation gaps. All six ABI benchmarks and measured cycles
match R145; one of 331 paired PRGs grows two bytes. Complete scratch costs,
public frames and exact-fit/overflow behavior are recorded in
`SOFTWARE_STACK_WORD_TYPES.md`. Verification passes 1,054 Zig tests, full host,
74 sections, 3,001,917 targeted Peddle inputs and three focused VICE plans.

R147 stable word-slot/literal comparisons now omit RHS staging in both fixed
and conflicting FP contexts. The R146 word fixture saves 204 bytes / 4,664
cycles with live stack 8 → 7; the separately paired new mixed-depth fixture
saves 192 bytes / 5,146 cycles with live stack 13 → 11 and hardware peak 5 → 4.
The six ABI benchmarks and public/module controls remain unchanged. Verification
passes 1,056 Zig tests, full host, 74 sections, 3,196,466 targeted Peddle inputs
and three VICE plans. See `SOFTWARE_STACK_DIRECT_WORD_COMPARISONS.md`.

R148 absolute arithmetic operands are verified. Twenty of 335 pairs run
faster and 19 shrink, saving 80 PRG bytes / 2,625 Peddle cycles. Stack branching,
leaf and nested improve 1.6%/4.7%/5.2%; static counterparts and frame/data/ZP /
live/written/hardware footprints match. Verification passes 1,058 Zig tests,
full host, 74 sections, 1,988,056 targeted cases and five VICE plans. See
`SOFTWARE_STACK_ABSOLUTE_ARITHMETIC.md`.

R149 scoped low-word results in Y are verified. Nineteen of 336 pairs shrink
and run faster, saving 262 PRG bytes / 5,938 Peddle cycles. Stack branching,
leaf and nested improve 0.8%/2.2%/4.4%. Written tails fall 4/7/20 → 3/6/19;
live/reserved/hardware/ZP footprints and static benchmarks match. Verification
passes 1,060 Zig tests, full host, 74 sections, 2,335,864 targeted inputs and
three VICE plans. See `SOFTWARE_STACK_WORD_Y_RESULT.md`.

R150 FP-independent literal scratch elision is verified. Branching live
stack falls 4 → 3; word-type main 7 → 6; mixed call/Y-result main 11 → 10.
Of 337 pairs, eight change only frame operands and one saves four bytes / five
cycles. Public/observer layouts and word-slot staging remain unchanged. Tests
pass: 1,062 Zig units, full host, 74 sections, 2,335,872 targeted cases and three
VICE plans. See `SOFTWARE_STACK_LITERAL_SCRATCH.md`.

R151 expands measurement without changing the R150 compiler. The six new
runtime-input calling examples and matched C/Prog8 ports pass 4,242 primary
calls; default-entry controls pass 1,414 more. The repo-owned Peddle harness
reproduces all 2,191 prior control calls exactly, and 18 rebuilt PRGs reproduce.
The new calling workloads remain slower than both pinned competitors, even
under the better default-entry control. See `CALLING_CALIBRATION_R151.md` and
`examples/benchmarks/calls/README.md`. These are new profiles, not compiler gains.

R152 permits single-call private leaf inlining beside explicit static ABI
roots, while retaining each root and its frame. The new static leaf/nested
profiles improve 6.55%/3.33%, save four bytes each and reduce hardware peaks
by two bytes. Stack variants, six default-entry controls and all 338 older
corpus PRGs remain identical. Verification passes 1,064 Zig tests, full host,
74 sections, 1,414 primary cases, 139,264 additional Peddle inputs and one
combined VICE plan. See `PRIVATE_STATIC_LEAVES_R152.md`.

R153 enables fixed RAM accesses beside explicit static roots while retaining
root pointer cells, initializer stores and frame shape. Static branching/leaf/
nested save 12/11/11 bytes and 43/38/38 cycles per runtime call. Stack images,
RAM/ZP/stack footprints, six default-entry controls and all 338 older PRGs
match. Verification passes 1,069 Zig tests, full host, 74 sections, 1,414
primary cases, 524,288 paired native calls and one successful VICE plan.
See `STATIC_ROOT_IO_R153.md`. These are boundary savings; loop bodies remain.

R154 borrows Y across unobserved private returns using bounded caller/effect
summaries, with root/alias/fallthrough/observer checks. Static branching/leaf/
nested improve 2.30%/5.28%/5.18% and lose one hardware-stack byte at peak;
PRG/data/ZP sizes match. Default-entry static controls improve too; all stack
images match. Three legacy fixtures save 6,435 aggregate cycles. Final checks
pass 1,074 Zig tests, full host, 74 sections, 2,828 matrix calls, 811,008 native
pairs, 626 old calibration calls and one VICE plan. Host compile-time overhead
and all scopes are recorded in `PRIVATE_RETURN_Y_R154.md`.

R155 implements byte-bound word induction with exact initialization/latch,
entry/write/call/owned-read proofs and removal-aware X demand. Static leaf/nested
improve 16.21%/7.94% and save 22 bytes each; branching and all stack controls
match. Word allocations, public frames, RAM/ZP/stack footprints and labels stay.
Full units/host/sections, 2,828 matrix calls, 1,351,680 native pairs, 626 older
calibration calls and one VICE plan pass. See `BYTE_BOUND_INDUCTION_R155.md`.

R156 adds available byte values across A/X/Y, constants and canonical RAM
copies. Static leaf/nested improve another 4.53%/6.64%; branching improves
0.13%. All stack images, frame/data/ZP shapes and hardware peaks match. Of 339
images, 72 shrink 657 bytes, net −6,882 cycles; three size/timing tradeoffs are
independently traced page penalties. Full unit/host/section checks, 2,828 matrix
calls, 4,535,104 native pairs, refreshed older calibrations and VICE pass.
See `REGISTER_VALUES_R156.md` for exact scopes and host-cost overhead.

R157 omits binary word low arithmetic for zero-low literals, with cached source
image/ASM guards and the existing private stack proof. Scratch publication,
physical saves, layouts and final flags remain; the high-load pass accepts the
shorter bridge. Static branch/leaf improve 1.17%/1.55% and save 4/2 bytes.
Existing stack profiles match because their direct path was already specialized;
new general/recursive stack probes improve 3–15 cycles per wrapper. Final
1,090 units, full host, 74 sections, 2,828 matrix calls, 2,781,184 native pairs,
626 older calibration calls and two VICE plans pass. See `WORD_LOW_ZERO_R157.md`.

R158 selects immediate arithmetic after general stack expressions, including
byte, widened, nested, recursive and commuted additions. The separate matched
expression-chain stack profile saves 18 bytes / 364,480 cycles (17.6%), drops
hardware peak 8 → 6 and written software high-water 6 → 4. Frame sizes and arena
reservations remain. Original primary/default-entry benchmarks match R157.
See `STACK_LITERAL_EXPRESSIONS_R158.md` for all measurements and proof scopes.

R159 now shares literal selection and the frame/image/physical-stack proof
between planning and emission. General literal math drops unused slots, while
inner word slot arithmetic keeps its byte. A non-storage offset retains relative
Y conventions; actual frame contexts are recomputed. The expression-chain frame
falls 6 → 5 bytes with unchanged code/cycles; depth-three recursion falls 42 → 34
live bytes. All 341 older corpus size/timing measurements match, and the new
fixture saves 29 bytes / 40 cycles. See `STACK_LITERAL_ALLOCATION_R159.md`.

R160 now specializes literal-LHS subtraction using complement/SEC/ADC with
shared selection/planning. Raw callee checks prove C/borrow, high V and low N/Z
before cleanup can hide them. Relative reverse math restores Y/NZ without a
hardware spill. The unchanged mixed-helper source regains shared word FP:
five affected word wrapper paths recover eight cycles and its literal-left
wrapper saves 38. The new reverse fixture saves 131 bytes / 589 cycles;
recursive reverse arithmetic saves 153/102 cycles for odd/even depths in the
known profile and drops hardware peaks 14 → 8 / 10 → 6. Original benchmark
profiles remain unchanged. See `STACK_REVERSE_LITERAL_R160.md`.

Next target the original stack benchmark drivers rather than only new
expression probes. `byte_bound_induction.zig` still rejects every configured
stack reservation and every non-static function policy near its entry gate.
Yet `leaf_stack.zp64` keeps its word induction counter in the static
`workload_run`; the stack callee operates on private copied scalar parameters.
First separate an unused reservation from actual stack calls. For actual calls,
prove the arena, SP/FP ZP writes, callee effects and fixed static induction cells
are disjoint, while retaining closed-call, entry, observer and owned-read proofs.
Do not simply remove the global guards. Recheck high-byte argument reads,
interrupt/source visibility, explicit static roots and both source profiles.
This is a concrete route to bring earlier static-driver speedups to the original
stack rows, which have remained unchanged in R158–160.

R159 source-role native comparisons replace physical equality only for actual
writes in activated, finally popped frames and verified saved-FP links. Typed
parameters at entry, all live source writes, initialized source values at exit,
declared returns, activation order and live caller prefixes must match. Retain
that precision when changing layouts again. CFG-wide values and other private
store removal still need join/observer proofs.

The frozen R155 odd-factor profile has zero timed JSRs; helpers are already
inlined. Its masked expression owns 49,649 of 115,673 cycles, with 24,628
instruction cycles addressing compiler scratch. Those categories overlap and
are not all removable overhead. R156/R157 use 114,101 cycles / 308 bytes on
that unchanged source, so refresh the breakdown before targeting masked staging
or result-store publication. Copy's size gap also remains.

R137–160 totals over the same 321 original programs are 2,903 fewer PRG
bytes and 46,916 fewer cycles. Seventeen later regression fixtures, the
R155/R157 boundary fixtures and this measurement family stay separate.

R145 direct callee-slot loads/stores are verified. Thirty of 331 paired builds
save 687 bytes and 14,195 Peddle cycles, with no measured regression. Stack
branching/leaf/nested now use 192/195/457-byte PRGs and
10,914/12,237/27,725 cycles, improving 4.3%/12.8%/22.3% this round. Static
counterparts, frame/data/ZP storage and live/written/reserved stack footprints
match R144. Contexts distinguish static SP from stack FP, accept static cycles,
and reject ambiguous offsets, recursive growth, effects and public observers.
See `SOFTWARE_STACK_KNOWN_FRAMES.md` and the frozen R145 baseline.

Verification passes: 1,051 Zig tests, full host, 74 sections, 945,780 targeted
Peddle cases and seven VICE plans/14 steps. The mixed-context application
preserves hardware/live/written peaks 18/43/41, saving 1,362 cycles. Host Debug
asm medians add about 1.2–3.4% locally, with raw dispersion recorded. R137–145
save 2,072 bytes and 26,569 cycles over the same 321 original programs,
excluding ten added fixtures. Continue matching both calling conventions in
all measurements, and calibrate against pinned external compilers after the
word-type repairs and remaining material body improvements. Keep algorithms,
inputs, observation boundaries and machine ownership equivalent; keep source/
ABI evolution separate from controlled compiler gains.

The fallback's repeated index publication still needs a source-domain
proof. The rebased prototype saves six bytes and 30 cycles, but raw
source reads can reach device space. Keep the existing fallback until
the source read is proved unable to change the index or scratch.

The direct word-read wrapper prototype saves three bytes and 594 cycles.
It needs literal-binding and image proofs before removing the stack
bridge. The dynamic copy can address resident code, static pointer slots
and inactive stack bytes. See `POST_STORE_LIVENESS.md`.

Keep the short-circuit table prototype under consideration when retained
call-site proof can authorize skipping indirect reads. Exercise mutable
tables, live index captures and MMIO reads in both selection paths.

Together, the repeated wrapper loads and duplicate fallback scratch
writes save ten bytes and 96 cycles in the R105 copy prototype. Check
the image guard's page threshold and pointer aliases before integrating
either. The fallback source read can observe scratch and can alter
an aliased value through I/O effects. See `GUARDED_COPY_COUNT_REUSE.md`.

The five archived assertion-dependent tools passed their strict reruns.
The R63 proof now counts ordinary RTS fetches separately. See
`NATIVE_PROOF_ASSERTION_AUDIT.md`.

Track the preexisting parser error-path double free separately. An
out-of-range literal assigned through a pointer registers two owners
for the target allocation in `parseDerefAssign`. Both the R63 and R64
compiler pins reproduce the allocator report before rejecting the source.
The minimized input and exact traces are in
`build/dead-store-r64-qa-agent/parser-repro/`.

Rebase the cost-selected local allocator onto the current guarded layout
tail. Continue the typed address proof for hot core locals, and measure
target RAM, cycles through normal return, and host compiler overhead. The
rebased page layout candidate has measured R46 gains on scalar and scratch
cores. Continue the code-only address-observer proof before integration.

R45 indexed literal multiplication is accepted. Three programs save 305 bytes
and run faster. The managed multiply-by-four probe releases six zero-page
bytes and its snapshot. The changed array demo passed VICE. See
`INDEXED_LITERAL_MULTIPLY.md` and the exact R46 baseline.

R44 indexed compound updates are accepted. Twelve images save 633 bytes and
all twelve run faster. The 103 saved module and placement controls and all
physical zero-page claims match. Both changed VICE demos pass. See
`INDEXED_COMPOUND_UPDATES.md` and the exact R45 baseline.

R43 unreachable instruction removal is accepted. It saves 743 bytes across
61 of 290 builds and 58 bytes in each core layout. The scalar core saves
1,435 cycles. Default and scratch add 1,111 and 337 cycles from page effects.
798 tests and the full host suite passed. The 97 R42 VICE runs bind to R43 by
identical regenerated plans and input binaries. See
`UNREACHABLE_CODE_STRATEGY.md` and the exact R44 baseline.

R42 index hold refinement is accepted. Both cast fixtures recover 80 PRG bytes
and 176 cycles in total. The other 288 PRGs and measurements match R41. All
103 module and placement controls, 290 label sequences and 290 zero-page
records match. See `INDEX_HOLD_REFINEMENT.md` and the exact R43 baseline.
The R42 VICE batch passed all 97 plans and 512 steps.

R41 pending-index correctness repair accepted at
`a04be736eacb0a8e3b3834455d45e66e4f27501b339cd66396befaac2405b95c`.
760 units, full host, 74 sections, 96 demos and eight report tests pass.
Four numeric store paths and affected many-pointer reads/byte stores now keep
their values/bases across index evaluation. No new resident/ZP word; two to four
temporary hardware-stack bytes. Source freeze has 113 files. Core unchanged;
two prior cast fixtures grow 80 bytes combined and slow 132 / 44 cycles. Next
optimizer step removes unnecessary holds for actual direct fields and transparent
numeric casts, then unreachable code removal. See PENDING_INDEX_VALUE_REPAIR.md.

R40 branch shortening accepted at
`efe4fcad17c309eff3bbbd2731202541fdf9b8ae71ff0219524c57c505a0197b`.
756units/fullhost/74sections/96demos/8reports pass.72of289 shrink1746B;70faster,
twoSoA policy images3Bsmaller/14cyclesslower from39extraindexedpage penalties
versus25structuralcycles saved. Core saves147B/12865–14402cycles across3policies;
all289labels/ZP policies and103module/placementPRGs preserved. See
SHORT_BRANCH_STRATEGY.md and optimization/round40 reports; source100files frozen.
Current parallel work: unreachable machine-code removal, reviewed local placement
and lifecycle profitability selection, and corrected access v2. The R40 producer
checkpoint is frozen; rebase to repaired actual stack/field instructions before
using it in production. It remains provenance, not EA/value/placement authority.

R39 pointer-field representation repair is accepted at
`34b994f92b2be98a0c8b6f5afa37c236666c285f85944782011e5b3d26cc5c61`.
742units/fullhost/74sections/96demos/8reports pass. All288 prior complete
outputs/policies/timings match R38; the new289th regression now passes. No target
optimization gain is claimed. See POINTER_FIELD_WIDTH_REPAIR.md and round39
reports. Final source97files is frozen separately from the failed first candidate.
Next measured pass is final branch/JMP inversion with encoded range proof;
private fullclosure local placement and corrected access v2 remain under review.
When composing local-map replay with post-ZP layout, reconstruct and validate
the same final stage; do not silently omit final-assembly validation.

R38 compact zero-test values are accepted at compiler
`ab822c696bcfa4dac1295d51afca4c92531150a734a4f91087cf8de1ca883932`.
718 units, full host, 74 sections, 96 demos and eight report tests pass. Nine
of 288 programs shrink136B, eight run faster and none grow or slow. Core saves
28B and974–1389 cycles by policy; structural1356 cycles and page effects are
separated. All source labels/parameter policies and103 saved module/placement
control PRGs are preserved. Native graph65536pairs/32768D and actual CLI source
49152pairs/24576D have exactCPU/all64K/no masks. The slower inverse and casefold
counterexample remain excluded history. Exact R39 baseline is frozen.
See optimization/round38-build-verification.json and ZERO_TEST_VALUE_STRATEGY.md.
R30 was the real ROM checkpoint at this stage. The full batch was rerun at R42.

Next implementation work has isolated owners:

- Profile branch and indexed page crossings on the guarded R43 core. Use measured
  sites to test bounded layout changes with independently checked address and
  section constraints. Keep hot improvements and any size costs visible.
- Correct raw access producer structure before integration: copied source For
  context, real/optional evaluation windows, statement/anchor structural replay,
  and truthful separation of index/prelude/counter widths from final 16-bit EA.
  Preserve original retained-inventory API and ordinary null-sink behavior.
- Carry explicit position lineage through actual stride writer edits and runtime
  appends. Bind old/new snapshots, preserve/replace/append events and anchor IDs;
  never rebind repeated instructions by text/owner/ordinal. EA, dependency,
  guard, clobber and final-pipeline proof remain separate and unresolved.
- Implement typed ordinary/capture/counter local placement and the planned
  main-entry tier under existing .scalars. A first gate may authorize only a
  complete simple canonical machine-memory closure; unknown indirect/indexed,
  external/native pointer, DMA, ASM and helper effects pin globally. Independent
  map replay, full widths, policy/ranges/reserves, deterministic ranking, cold
  lifecycle costs and tight-pool evictions are required before new claims. The
  first active prototype and independent QA are green privately, including real
  parameter eviction. Rebase final-map replay to R40 before integration, then add
  measured lifecycle profitability selection so cold functions stay resident.

Keep the full broader allocation goal: a pure/direct first gate is not the end
state. The core's 38 local cells / 53 bytes / 41,427 measured accesses remain a
ceiling, NOT PROVEN. Actual source counters and object bounds are conditional;
overlapping writes KILL field facts. Game is 64B (the old65B note has an erratum).
Do not assume a private numeric frame ABI, native input masks, enum/type bounds,
constructor invariants after clobber, or existing parameter safety as an axiom.

R36 provides independently owned original typed roots/cells from the selected
retained emission; discard dry semantic facts and still reject invalid unused
code. R37 adds bounded rejection-only domain evidence, preserving older reasons
and R33's separate strict local copy proof. Neither is a relocation certificate.
Broader closure joins real origin/index/counter bounds, machine/source spans,
optimizer lineage, mutual-clobber induction and future-pool binding. Private
archives local-alias-prototype and counter-access-prototype remain diagnostic.

Reference-kernel comparison against Oscar64/Prog8 follows more internal
progress; do not replace saved original/prior compiler baselines with competitor
numbers. Preserve public module/DLL roots, ordinals, relocations and placement
paths. Original controlled totals through R40 remain in
optimization/overall-through-round40.md and overall-memory-through-round40.md;
R36/R37 changed no target output. Keep regressions and measurement limits visible.

## Deferred module and comparison backlog

### Recommendation

The dynamic-module roadmap is now through slice 59: multi-window activation, BASIC/KERNAL banked windows, KERNAL export hardening, and console-only KERNAL-bank trampolines are implemented for current-module and dependency exports.

Configurable image origins, shared named C64/REU regions, direct/startup-copy placement, and arena/DLL region consumers have also landed. They are now baseline infrastructure rather than the next feature: preserve their map schema and focused Peddle/VICE proofs while continuing the module roadmap.

When module work resumes after the optimization priority, finish the final pre-UCI/Ultimate stabilization sequence. UCI/Ultimate direct loading remains deferred until that sequence passes.

The ReadyOS proof adds a subsequent hosted-runtime track, documented in `docs/readyos-precog.md`. It should begin only after the current stabilization gate: first a `$1000` lifecycle trampoline, then a shared host-allocation interface used by both Memory Arenas and DLL caches. ReadyOS remains the physical REU allocation authority; named regions remain the common claim vocabulary.

### Immediate Next Slice: 60

Add a focused KERNAL trampoline ABI cleanup and payload-size pass:

- document and enforce the current payload-local console state behavior for KERNAL-bank module trampolines;
- emit only the console helper bodies needed by reachable KERNAL-bank exports so literal console output does not carry unused clear/string/hex helpers;
- keep every payload-local helper operand covered by relocation anchors, including helper data references and internal `JSR`/`JMP` instructions;
- add a small size report for KERNAL-bank console exports so the trampoline cost is measured before adding any broader KERNAL-backed APIs;
- preserve the current compile-time safety split: console literal/string paths are trampoline-safe, while keyboard, raw KERNAL, disk, inline asm, and unsupported helper paths remain rejected until explicitly lowered.

### Follow-Up Slices

- 61: close relocation/imported-stub/selected-payload gaps, including multi-window and KERNAL-trampoline activation edge cases.
- 62: consolidate the banked module safety matrix across visible, BASIC-under-RAM, and KERNAL-under-RAM windows for current, dependency, and graph-node rows.
- 63: reconcile roadmap, overlay, memory-model, language, ABI, testing, and learning docs with the final pre-UCI state.
- 64: run the pre-UCI stabilization gate with full relevant build, host emu, sidecar/section-marker, optional VICE, and size/liveness checks.

### Tests To Preserve

- Current-module `.ram_under_kernal` exports without KERNAL calls still load and dispatch normally.
- Current-module console exports print through the trampoline, restore `$0001`, and return scalar values.
- Dependency console exports assigned to `.ram_under_kernal` load from disk, activate into the assigned window, print through relocated helper code, restore `$0001`, and return scalar values.
- Sidecars continue to record `requires_kernal_rom` and `kernal_trampoline_safe`; older sidecars default the trampoline flag to false.
- Stack-frame code still rejects unsupported runtime helpers except the narrow literal/string console allowance.
- Host emu remains the fast proof for relocated payload bytes; VICE coverage stays optional and environment-gated, but the full VICE small-demo pass should run once after the next runtime/banking change.

### Boundaries

- No UCI/Ultimate direct loading in the final pre-UCI sequence.
- No target-side JSON/binary sidecar parsing.
- No automatic dependency graph resolution or transitive autoload.
- No broad disk, keyboard, raw-KERNAL, or inline-asm trampoline in the same cleanup slice.
- No final status-flag return guarantee beyond preserving processor status across bank wrappers.

### Independent Small Follow-Up From The Greeting Comparison

The compile-only greeting examples do not change the loader roadmap above.
The next small timing-runtime fix should make `sleepFrames` distinguish raster
lines 0 and 256, with dedicated host/VICE timing coverage when execution is
authorized. The new buffered display micromodule remains assembly-assisted;
future ordinary MMIO-loop optimization should be guided by the saved console
and buffered baselines rather than by PRG size alone.

The mostly high-level buffered variant now provides an additional measured
code-size baseline (2,247-byte PRG; 5,275-byte resident RAM; ten handwritten
module asm instructions). When this deferred comparison resumes, the likely
optimizer target is repeated typed-struct pointer materialization and constant
row-stride arithmetic, rather than converting more source back into assembly.

Keep the balanced typed-state/bulk-asm variant as a third baseline as well
(1,836-byte PRG, 4,865-byte resident RAM, 66 handwritten module instructions).
Future optimization should compare all three rather than replacing the
source-readability tradeoff with an assembly-only result.

The buffered C comparisons now include cc65 (1,249/4,297 PRG/resident bytes),
portable Oscar64 (593/3,632), and a separate idiomatic Oscar64 (656/3,702).
Keep both Oscar64 styles: native APIs and two-span `memcpy` are a readability
and implementation choice, not automatically a file-size improvement. These
compile-only additions stay separate from the active same-source ZeroPage
optimization measurements above.

### Spreadsheet sample follow-up

Profile scalar arithmetic code generation with the spreadsheet as a size
and execution baseline. The hosted renderer and evaluator share a tight
resident budget. Compare instruction counts for packed result-cache access,
indexed byte and word arrays, and static argument setup before replacing
additional high-level functions with hand-written assembly.
