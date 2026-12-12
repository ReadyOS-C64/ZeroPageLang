# Optimization phase

Started 2026-11-09 at the user's request. Competitor compilers are technique
references; direct like-for-like benchmarking is deferred until substantial
progress. Each increment is measured against ZeroPage's own fixed corpus. Optimization now takes priority over
new module/loader features. Keep the pre-UCI stabilization backlog; resume it
when an optimization touches those boundaries or the user changes priorities.

R259 captures closed immutable pointer-formal read propagation: another3.047853/3.017200% renderer reduction, no loaded/RAM/HWpeak saving. Complete pointer publications/calls/arithmetic stay; native indexed alias facts broaden safe proof. Next prioritize a cohesive loop-payload/cache/address and call-overhead family against remaining software-stack costs, rather than another census or small spill pass. Loaded-size work remains outstanding. [R259 results](LITERAL_FORMAL_VALUES_R259.md) and [next plan](NEXT_FEATURE_PLAN.md) carry evidence and tradeoffs.

R260 removes repeated pointer-address components without changing ALU operations or real calls: another3.536626/3.499950% renderer reduction, no loaded/RAM/HWpeak saving. This work strengthens reusable native facts, but larger application gaps remain. Next compare a substantive spreadsheet/private-region or software-stack consumer with a cohesive loop payload/continuation family; loaded-size removal remains necessary. Avoid another census or small spill round. [R260 results](POINTER_STORE_REUSE_R260.md) and [next plan](NEXT_FEATURE_PLAN.md).

R261measured an unaccepted real spreadsheet word-funnel prototype (11.93%divide/11.08%mean kernel reductions, no overall-app claim). R262implements native width/table and conditional owned-view facts, enclosing495actual objects and128code spans; all target outputs remain exactR260, zero new target gain. Source/native admission remains required. Next integrate the reusable measured recipe and precise fixed-code safety while preserving static/stack and original/prior/additive controls. [R262 facts](NATIVE_LAYOUT_PROOFS_R262.md), [R261 prototype](FUNNEL_SHIFT_R261.md), [next plan](NEXT_FEATURE_PLAN.md).

R263 now implements the reusable normal source/native funnel selector and adds matched static/stack-parameter division controls with one common static engine. Measured cycle reductions6.322834/6.165380%, zero loaded/working size change; original corpus saves1441hostcycles with all prior ABI/module/fullapp controls retained. Next prioritize measured software-stack bridge costs, broader loop/recurrence transforms and precise complete-application admission. [R263 facts](WORD_FUNNEL_R263.md), [next plan](NEXT_FEATURE_PLAN.md).

R264 now selects exact known-safe literal stack checks while preserving live CPU results:2.676924%XOR-stack/3.085575%byte-nested/0.383278%paired-stackdivision cycle reductions, no loaded/RAM gain. Original356round−8170hostcycles with original/additive tiers separate. Next concrete loaded-size application work201Bnormalglyphbody/357or406Bfill requires complete roots/observer/relocation and actual hardware-return attribution, alongside broader stack/loop/application proofs. [R264 facts](LITERAL_STACK_GUARDS_R264.md), [next plan](NEXT_FEATURE_PLAN.md).

## Current priority policy (renewed 2026-12-11, after R264)

This policy supersedes the historical sequencing and delegation notes below. Work remains in the main thread only. Preserve the first-class source memory/callconv/ZP refactor and existing application sources. The optimization goal remains active; successful recent passes demonstrate opportunities captured, not that the large application gaps are closed.

The user directs the next substantial effort toward broader recurrence/loop transformations, lower software-stack overhead, and safe use of existing passes in complete applications. R252 parked the16B range/size placement probe and instead removed three actual hardware spills in each complete renderer helper, improving renderer cycles3.26/3.23% and hardware peak7→6. R253 subsequently forwards full private software-stack word handoffs,5B/6cycles per nested call at unchanged memory policy. R254 now captures the finite-predicate mask family: another3.4870/3.4355%fewer renderer cycles at unchanged loaded size and+2working bytes/app, with no sampled regressions. Next compare remaining address/row/column induction and broader reduction work with actual residual software-stack traffic, then implement the highest-value reusable family rather than extending small frame cleanups. Avoid repeated censuses and small padding cleanups that displace loop and stack work. [NEXT_FEATURE_PLAN.md](NEXT_FEATURE_PLAN.md) carries the immediate sequence, candidate matrix and proof requirements.

R255 has now removed the repeated finite word-offset calculation across retained real calls, capturing13.0189/13.1452% more renderer cycle reduction with unchanged PRG/RAM. Its decimal fallback costs14cycles/call in focused stress layouts and remains recorded. Choose next between residual software-stack staging/frame addressing and broader paired-pointer/address-loop work using actual remaining instructions; prior offset recomputation is already captured. Generic application gates must gain explicit validated private-entry/continuation facts before optimizing past this new final consumer. See [R255 results](LOOP_WORD_RECURRENCE_R255.md).

R256 captures safe delayed store-value loads across retained pointer arithmetic, another4.8233/4.7794% renderer cycle reduction with unchanged PRG/RAM/HWpeak and no decimal regression. Both original compiler algorithms already use R255; verification restores full raw flags and ordered cache writes. The old store PHA/PLA traffic is no longer an opportunity. Prioritize broader address/paired-pointer loops or substantial residual stack parameter/frame costs over another small spill campaign. [R256 results](STORE_VALUE_SCHEDULING_R256.md) record scope and cost.

R257 captures unread value-word publication in positive loops with shared control and scoped actual-effect proofs, another4.9873/4.9396% renderer gain, no size/RAM/HWpeak saving or decimal regression. Out-of-interval accesses no longer prevent this specific private transform; global pointer origins and all active readers/callees remain proved. Next broaden word/pointer call-argument invariance or a substantial spreadsheet/private-region proof consumer, with stack costs compared explicitly. Current V staging is already removed. [R257 results](LOOP_SCRATCH_SINKING_R257.md) retain all counts, costs and diagnostics.

R258 safely extends three existing consumers to pure source applications, producing10smaller target-cycle counts across12changed fixed-size images. All full applications and34ABIcontrols remain exact R257. A broad all-consumer scope prototype had no additional target benefit and material pure-source compile overhead, so the final rollout is limited to control flow, return tails and store scheduling while keeping one complete certificate. This is modest coverage progress; do not follow it with another census or tiny spill pass. Next inspect actual residual pointer-store address induction versus broader word/pointer formal invariance and substantial software-stack costs. [R258 results](PURE_APPLICATION_REGIONS_R258.md) retain the host-cost tradeoff and explicit identity transfers.

- Extend source-proved recurrences, reductions, induction/address strength reduction and loop invariants to more real array/struct/pointer loops. R212 demonstrates a large gain for an admitted recurrence family; broaden the family using typed range/trip-count/alias/effect facts rather than accumulating isolated instruction templates.
- Measure and reduce actual software-stack entry/exit, parameter staging, frame-addressing and repeated checks/traffic. Preserve source-declared stack calls and full parameter widths, actual physical calls/returns, mixed/nested/recursive behavior and overflow/capacity contracts. Keep matching static examples in size, cycle and memory analysis.
- Make proven transformations usable within complete applications by replacing coarse exclusions with specific regional/function proofs where justified. Profile hot code and guard declines in tic-tac-toe and spreadsheet paths. Preserve volatile IO, banking/interrupt behavior, actual source values and raw ABI. Public/exported/DLL interface roots, ordinals, relocations and layouts remain protected; lower admission thresholds without replacement evidence are not an optimization.

Order implementation by measured dynamic cost and application coverage relative to implementation, verification and maintenance effort. A small proof/generalization that unlocks several hot application regions can outrank a new specialized pass. Record the affected workloads, real execution counts, estimated removable costs and proof blockers before selecting the next investment. Estimates are hypotheses until ordinary before/after compiler images execute correctly and are measured. Kernel wins and isolated benchmark percentages do not substitute for whole-application evidence.

Keep application and focused-kernel results distinct, including source policies, startup/verification overhead and static/stack conventions. Continue Peddle as the fast inner loop, reusable targeted tests and meaningful host/VICE batches. Preserve original/prior baselines and detailed per-case size/cycle/RAM/ZP/stack tradeoffs. Direct competitor refreshes remain deferred until a substantial bundle warrants like-for-like comparison; no parity claim follows from the current improvements. Do not let prolonged micro-peephole, placement or test-harness work crowd out higher-value application improvements.

## Research and applicable lessons

These are primary-source observations, followed by proposed ZeroPage choices.
They are not comparative benchmark claims. Sources were inspected at the
revisions below; moving documentation links are supporting background.

### Oscar64

Inspected revision `443e3232275d43e02928c5f39681ccf4186afeb8`.

- Its [implementation and optimization guide](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64.md#optimizations-performed)
  describes value forwarding, strength reduction, loop invariants, integer
  ranges, and native address-mode/register transformations. The compiler uses
  multiple representations rather than relying solely on assembly peepholes.
- [InterCodeGenerator.cpp](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/InterCodeGenerator.cpp)
  normalizes switch intervals, merges adjacent same-target ranges, uses short
  chains for small switches and balanced comparisons for larger ones
  (`BuildSwitchTree`). Round 16 applies interval simplification, then separately
  exploits constant outputs through fully costed result tables.
- [GlobalAnalyzer.cpp](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/GlobalAnalyzer.cpp)
  contains auto-inlining, recursion analysis, and automatic zero-page placement.
- [Linker.cpp](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/Linker.cpp)
  marks object relevance through references (`LinkerObject::MarkRelevant`).
  Symbol/reference ownership is a useful model for later helper/data pruning.

ZeroPage application: preserve typed expressions until addressing decisions,
then use a small explicit 6502 instruction representation for register/flag
liveness. Constant row strides and repeated base+offset calculation are good
targets. Range proofs should eventually eliminate unnecessary high-byte work.
Use a size/cycle cost model before inlining or unrolling; outlining can trade
call overhead for size. Do not copy Oscar64's C promotion rules, zero-page
layout, or calling convention into ZeroPage.

### Prog8

Inspected revision `f5981a9817b8c855ebb82478cee968001b3aa4cd`.

- [UnusedCodeRemover.kt](https://github.com/irmen/prog8/blob/f5981a9817b8c855ebb82478cee968001b3aa4cd/codeOptimizers/src/prog8/optimizer/UnusedCodeRemover.kt)
  consults a call graph and protects forced output, assembly routines, and
  explicit never-remove routines. Unused values can still require initializer
  effects to execute.
- [AsmOptimizer.kt](https://github.com/irmen/prog8/blob/f5981a9817b8c855ebb82478cee968001b3aa4cd/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt)
  iterates local transformations to a fixed point. Passes include scratch-free
  addition, index-offset folding, store/load simplification, and stack cleanup.
  Some transformations explicitly consult target IO ranges and symbol data.
- [ExpressionSimplifier.kt](https://github.com/irmen/prog8/blob/f5981a9817b8c855ebb82478cee968001b3aa4cd/codeOptimizers/src/prog8/optimizer/ExpressionSimplifier.kt)
  removes redundant casts, simplifies conditions, converts constant power-of-two
  multiplication into shifts, and reduces large word shifts to byte operations.
  Width and signedness checks matter: unsigned power-of-two division can use a
  logical right shift, whereas signed rounding semantics differ.
- The [compiler overview](https://prog8.readthedocs.io/en/stable/technical.html#compiler-internals)
  distinguishes the richer AST, simplified typed AST, and intermediate code.

ZeroPage application: the first pass selects immediate arithmetic while operand
identity is known, avoiding fragile matching of arbitrary assembly text. Later
load/store or address reuse must invalidate on aliasing writes, calls, opaque
assembly, MMIO, and control-flow joins. Protect assembly-visible symbols through
explicit roots or conservative retention.

Concrete connections to completed ZeroPage passes: round 3's immediate arithmetic
and round 8's direct comparison operands eliminate staging while typed operand
identity is available; round 4 uses an exhaustive root/call graph for function
pruning; round 5 uses width-aware constant multiplication and byte-level word
shifts. These apply the same families of techniques, without importing Prog8's
language rules, scratch ABI, or assembly-text matcher. Next address-reuse and
load/store work should study its IO guards as closely as its shorter sequences.

### LLVM-MOS

Inspected revision `a5c31b24a97cc16c582d124167e29e3da8946581`.

- The [optimization guide](https://llvm-mos.org/wiki/Optimization_guide)
  recommends size optimization plus LTO, and explains why expression/value
  analysis can outperform a chain of local peepholes.
- [MOSStaticStackAlloc.cpp](https://github.com/llvm-mos/llvm-mos/blob/a5c31b24a97cc16c582d124167e29e3da8946581/llvm/lib/Target/MOS/MOSStaticStackAlloc.cpp)
  uses call-graph strongly connected components and adds external/libcall edges
  before arranging static stack storage. This shows why incomplete call graphs
  are dangerous even outside dead-code removal.
- [Zero-page documentation](https://llvm-mos.org/wiki/Zero_page) distinguishes
  imaginary registers from ordinary zero-page allocations. Zero page is a
  finite target resource, not free register storage.

ZeroPage application: borrow whole-program visibility, explicit byte widths,
call-graph analysis, and target-aware costs. An LLVM migration is not required.
Keep the 16-bit address space, NMOS instructions, page-cross penalties, banking,
software/hardware stacks, ABI scratch, and C64 reservations explicit. Do not
adopt a generic 32/64-bit machine's register or memory-cost assumptions. Do not
extend ZeroPage's current zero-page reservations without a separate ABI/memory
decision and compatibility tests.

## Public interfaces and tree-shaking roots

Tree shaking must answer **who may call this image**, not just who calls it in
the compiling application's source. Proposed root policy, before pruning:

| Output / boundary | Roots to preserve |
| --- | --- |
| Executable | `main`, explicit source `export` functions, startup/preload and compiler entry/exit routines |
| Source imports linked into executable | Functions/data reached from executable roots; importing a module alone is not proof every private function is live |
| `.zpmod` DLL image | Every entry in `zeropage_module.exports`, independently of calls in its resident test driver |
| DLL dependencies | Sidecar's public ordinals/signatures remain intact even when a given client uses only a subset |
| Resident fixed placement | Explicitly placed/address-visible symbols plus their dependencies |
| Opaque assembly or external callback edges | Explicitly identified references, or conservative retention until the boundary is modeled |

Follow edges through function arguments, return values, initializers, aggregate
fields, array indexes and assignment targets, built-in/test argument expressions,
helper calls, data/address relocations, and exported wrappers. Data ownership,
mutable state, and relocation targets are part of the graph. Dead results do not
justify deleting volatile accesses, calls, stores, or loader/banking effects.
Preserve export names, ordinal ordering, signatures, state layout, relocation
coverage, bank/trampoline metadata, and externally observable addresses. Never
renumber exports as a side effect of pruning. A separately requested closed-world
DLL specialization would need a distinct output contract.

Pre-round-4 implementation audit (resolved by the shared walker): `map.zig` and `emitter.zig` have separate module
reachability walkers. The emitter walk ignores several statement families and
does not traverse call arguments in `collectReachableCall`; the map walk covers
more forms. Neither is yet an adequate shared executable-wide DCE authority.
Unify and test these first. Do not enable broad pruning using the emitter walk
as it stands. Current helper-use flags and existing module selection remain
the baseline behavior; this round does not claim new whole-program DCE.

## Sequence and acceptance criteria

1. **Round 3, completed:** immediate byte/word addition and subtraction; immutable per-case
   size, hash, instruction, and stepped-cycle snapshots. Record all regressions.
2. **Round 4, completed:** central exhaustive symbol/reference analysis with root-reason
   reporting; prove export-only DLLs, transitive/nested calls, initializer and
   index calls, dependency sidecars, recursion, and opaque asm retention before
   enabling private-function/static-frame pruning. Start with one output mode.
3. **Round 5, completed:** width-aware, cost-bounded constant multiplication
   and byte-level word shifts, preserving effects and volatile access widths.
4. **Rounds 6–9:** direct condition branches, page-contained tight helper loops,
   immediate/static comparison operands, and carry-based general multiplication.
   The detailed ledger records each round's gates and layout tradeoffs.
5. **Round 10:** pointer-struct base reuse with explicit register/flag/memory
   effects, compiler-owned frame identities, RAM bounds, and alias/call/asm
   invalidation. Keep idiomatic high-level examples unchanged
   so measured compiler improvements remain distinguishable from source rewrites.
6. **Round 11:** flag-aware push/pop and reload cleanup for proven frame and
   compiler-scratch RAM. Broaden value forwarding to A/X/Y constants and memory
   value identities, retaining exact register/flag and alias proofs.
   Width/range analysis and live A/X/Y reuse in explicit basic blocks; flag
   liveness includes carry, zero, negative, and overflow. Then dead stores and
   scratch-slot lifetime reuse with escape proofs.
7. Measured cost-based inlining/outlining, loop induction/invariant work, and
   branch layout. Avoid unrolling defaults based on modern CPU assumptions.

Following the user's updated direction, use targeted Peddle correctness/cycle
tests and focused unit/assembler checks as the inner loop. Run broader host and
configured VICE gates after substantial optimization batches, preserving the
last green checkpoint and recording deferred gates honestly. Reuse verified
baselines when exact compiler/input hashes match. Save per-pass reports against
the preceding round and original history where comparable. Separate PRG bytes, payload/static storage,
zero-page/software-stack budgets, stepped CPU cycles, and actual C64 timing.

Track the three matched static and software-stack parameter workloads in every
new optimization baseline. Keep cycles and PRG size for both conventions,
along with resident static frames, measured stack use, and reserved stack RAM.
The benchmark definitions and first results are in `ABI_CALL_BENCHMARKS.md`.
For cross-compiler comparisons, use the same inputs and checksum and record the
calling convention each compiler actually generated. Compare each convention
where the compiler can produce an equivalent one.
Smaller PRGs are not a performance proof. Unexpected growth or slower paths
must be investigated and retained in the ledger, never filtered out.

Round results live in [OPTIMIZATION_FINDINGS.md](OPTIMIZATION_FINDINGS.md) and
immutable data under [optimization/](optimization/). Generated binaries,
assembly, raw logs, and research downloads remain under ignored `build/`.


## November 9 batch after round 11

Round 12 implements loop-invariant pointer-base setup with recursive scalar
callee effects and storage-domain/alias proofs, applying Oscar64 InterCode loop
prefix/dependency lessons. Round 13 selects direct ALU operands and commutative
compound assignments, removing scratch/stack traffic, and repairs byte-call
widening. Peddle matrices and full host tests establish behavior; VICE is
intentionally deferred under the user's faster optimization cadence. Details
and immutable comparisons are in `OPTIMIZATION_FINDINGS.md` and `optimization/`.

Next, apply reusable typed range facts to induction variables and plan costed
constant-result switch tables/constant shifts. Use the hot `winner`,
`findWinningMove`, `hasPotentialWin`, and `maskFor` profiles to guide selection.
Do not resume unrelated loader features ahead of the optimization goal.


Rounds 14–18 add bounded-capture range/alias proofs, immediate high-byte
operands, target-aware constant shifts, shared literal-count entries, X/DEX
dynamic kernels, guarded constant-result switch tables/intervals, shared fast
left-14/15 outlines, and Y-held canonical RAM index values. Full host, assembler,
96 end-to-end demos and native checkpoints pass; VICE stays deferred. Accepted
`optimization/round18-after.jsonl` records core 621,545 cycles / 5,623 bytes.
Next: scalar call-argument copy elimination with explicit alias/effect proofs,
broader CFG/range/register analysis and costed sparse switch trees.
See `NEXT_FEATURE_PLAN.md` for sequencing.


## Source-owned zero page and Oscar64 workload track (2026-11-10)

The user explicitly authorizes parallel overnight implementation, up to ten
workers subject to runtime capacity. Follow `ZERO_PAGE_OPTIMIZATION_REQUIREMENTS.md`
and `NEXT_FEATURE_PLAN.md`: translate the referenced Oscar64 test techniques into
fresh supported ZeroPage examples; measure our current baseline first. Implement
main-app source policy/presets/range sets, then deterministic scratch allocation
with BASIC normal-return restoration and explicit KERNAL/IRQ/NMI ownership. No
new allocation flags. Preserve compatibility defaults and public module ABI.
Research is in the two `OSCAR64_*_STRATEGY.md` reports. Actual concurrency here is
main plus three isolated workers; queue later tasks and integrate sequentially.

## Typed local scalar allocation after R31

Use ZERO_PAGE_LOCALS_IMPLEMENTATION_PLAN.md as the next allocation design:
existing source `.scalars`, actual emitter provenance, whole-image ownership and
alias proof, local claim/map replay, exact lifecycle and source-object execution
checks. Private static locals/counters precede a documented main-entry tier; no
new flags, overlays or public ABI changes. The core ceiling projects ~39k net
cycles after measured lifecycle cost, but no enabled compiler result exists.
Preserve default/off/scratch behavior and publish eviction/cold/layout regressions.


## R265: real compaction experiment, no installed optimization

Two original Tic assemblies each remove201B of unused normal glyphFilled code while retaining the live3Bframe.1,230,374actual Peddlepairs and46prototype VICEsteps pass; originalrenderer+6966cycles/4608cases andkeyboard+1518/272 regress fromalignment, idiomaticrenderer−334188 andkeyboard−60700 improve; allrows retained. Working262/250B unchanged. Every altered raw HWbyte attributed to own actual JSRpayload; equal-value wrongread/write opcode faults and separate last-producer metadata fault reject. General encoded-code observers/unchecked indices still lack a universal relocation certificate, so R264 stays installed and new installed gains arezero. Existing byte_ranges is reused; removed duplicate/lookup-isolation diagnostics are separate failed history. Next measure stable-layout symbolic pointer facts and actual loop hot paths by benefit/proofeffort. [Evidence](RELOCATION_SIZE_PROTOTYPE_R265.md), optimization/round265-relocation-size-prototype.json. Goalactive/mainthreadonly/no git mutation.


## R266: measured invariant argument staging in complete applications

Installed normal CLI loop argument hoisting reduces original/idiomatic renderer cycles5.793642/6.134369%,startup4.072974/4.361514%,keyboard3.934136/4.212978%; no sampled regressions. Same6Bbyte packets move before a proved positive loop; full source/formals/publications/calls/finalRAM/layout retained. Shared Prefix/finite/writesSafe/liveness proofs run on original native code before private recurrence entries.1,656,358actual pairs preserve all original helper/direct-cell domains;3actual faults and separate HWprovenance metadata fault reject.1,686root+15runner/7targetedDebug/fullhost/74sections/46interactiveVICEgreen.41installedCLIemissions exactverifiedcandidate. No new loaded/working/arena/ZP/HWpeak savings:7518/7677B,working262/250B. Prior356has2changedapps,0byte/hostcyclegain; original321cumulative−6662B/−126382hostcycles unchanged.34oldABIcontrols+4guard/divisioncontrols/117archives/103modulePRGs/818sidecars exact. Previouscasehistories/regressions retained. Game-pointer idea deferred after actualprofiles showedonly0.053%keyboard/zero renderer potential. R265201Bsizeprototype remainsunaccepted. Hostcompile medians recordedseparately, no hostspeedclaim. Nextprofile substantial softwarestack FP/SP/staging work and broader word/address recurrences by actualtotal/proofeffort. [Measurements](LOOP_ARGUMENT_HOISTING_R266.md), optimization/round266-loop-argument-hoisting.json. Goalactive/mainthread/noagents/no git mutation.


## R267: unread link writes in stack-to-static bridges

Installed source/native-bound removal of two globally unread saved-FP writes while retaining full original frames, anonymous2Breservation, parameters, FP/SP, capacity checks, actual calls and full raw return state. XOR original225cases2,380,102→2,249,170cycles(5.501109%),370→366B;stack-parameterdivision original5,879cases42,783,883→42,642,787(0.329788%),568→564B. Both save4B; a transient six-byte division statement was corrected against actual images. Working20/23B,arena256,allocatedhigh9/8,HW10/8,ZP6each unchanged; timedwritehigh9→4and8→4doesnotfreeallocation.80,346actual source/nativepairs,6real opcodefaults plus independent metadatafault reject;1,690root+15runner/7Debug/fullhost/74sections/four-image36case8stepVICEgreen.41installedCLIoutputs exact. Original356round−24B/−72hostcycles over2privatefixtures; original321round−20/−60,cumulative−6682B/−126442hostcycles; additive35round−4/−12separate.33oldprofiles/pairs+staticdivision/117archives/103modulePRGs/818sidecars exact. Fullapps exactR266; no new appgain, prior46VICEsteps transfer by identity. Test-only backend expectation update retained original pre-optimization bridge coverage; finalCLI rebuilt, all38benchmark/control outputs freshly reproduced and fullhost rerun. Next measured word-return reload budget87,288cycles before proof/refresh costs; broader recurrences/application coverage remain priorities. R265compaction staysunaccepted. [Results](STATIC_BRIDGE_LINKS_R267.md), optimization/round267-static-bridge-links.json. Goalactive/mainthread/noagents/no git mutation.


R268 priority update: measured word-return reload budget captured, preserving allocations/publications/fullwidth ABI. Next rank broader recurrence/loop transformations and safe complete-application coverage by repeated dynamic payoff, breadth and proof reuse against effort. Software-stack costs remain a major axis, but application gaps remain substantial; do not equate isolated packet gains with competitiveness. R265 compaction still lacks original address-observation permission. See NEXT_FEATURE_PLAN.md and WORD_RETURN_REGISTERS_R268.md.


R270 captures invariant word-high publication in the existing original recurrence proof, before private control generation. Two complete renderers gain3.05–3.07% with unchanged sizes/allocation and full original domains. Next inspect current native profiles and actual caller padding, then evaluate private recurrence-entry inlining/loop unswitching while retaining allD/status/SP/direct-entry and actual HW/physical-observer obligations. Reuse available proof rather than general gate relaxation or source trimming. Software-stack and broader address recurrences remain strategic; R265compaction stays unaccepted.


R271 captures the private-entry call overhead in both full applications:4.0%renderer improvement with fixed image/data extent and original full domains. Next use the refreshed actual profile, not the retired JSRRTS budget. D-mode loop versioning retains3,732,480gross guard cycles/application but only1Bcaller slack, so compare duplication/layout/observer proof costs with broader address-loop recurrence or software-stack opportunities. Favor reused proofs and broad repeated gains; large application gaps still justify work. Preserve all static/stack size/perf/resource histories, interfaces and source domains. RECURRENCE_INLINE_R271.md; NEXT_FEATURE_PLAN.md.


R272 private call-input liveness: actual callee-prefix/source-consumer kills remove pure setup across one proved real private call; default CFG/return/public ABI barriers stay. Revalidate all deletions against final retained effects to prevent obsolete or recursive entry-kill summaries. Whole-source/width/FP-SP/memory/call contracts remain. Layout matters: unpadded −7B scalar core regressed +128cycles, so retain necessary unreachable tail padding to anchor later source/runtime loops; final scalar core −880cycles at unchanged size. All1709root/8Debug/165147native/fullhost/74sections/108VICEcases pass; original321 cumulative −6933B/−130532hostcycles, additive35 separate. Loaded-code savings do not release allocated RAM. All3fullapps exactR271, so next effort must target broader loop/recurrence transforms, substantial software-stack costs and safe whole-application admission. [R272 details](CALL_INPUT_DEAD_VALUES_R272.md).


R273 exact flag flow: forward must-facts refine both conditional edges and meet all predecessors/backedges; code entries and actual alternate targets start unknown, calls/status/unknown effects kill knowledge. Redundant CLC/SEC/CLV removal requires its exact raw flag value already present, never liveness or a mode/ABI assumption. Consumer reuses complete original source/native recurrence and physical observer proof, keeps source events/calls/entries/tables, returns2Bto unreachable caller tail. Both complete renderer domains save883716cycles(about1.10%), no size/RAM/peak gain.1715root/9Debug/1656358native/fullhost/74sections/46VICE pass, no sampled regressions; all39otherCLIcontrols and350timings exact. Independently execute each removed old instruction with full CPU equality/no effects; false-identity SEC/NOP prefix rejects even with equal pre-stepCPU, including when its precondition-only guard is disabled. Own256cell HWjournals remain mandatory. Next opportunity budget Dguards2985984+fastJMP1119744/application-domain is gross, not captured. Prioritize broader loops/stack/application coverage by benefit per effort. [R273 results](FLAG_FLOW_R273.md).
