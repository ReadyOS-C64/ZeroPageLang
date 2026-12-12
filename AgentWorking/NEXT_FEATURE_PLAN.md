# Next optimizer work on full applications

Use [R325](RECORD_CLEAR_R325.md) as the compiler baseline and
[R319](SHEET_TRIAL_R319.md) as the experimental target. The full
integer display routine takes 54.44% fewer cycles with the trial
division loop in both Spreadsheet images.

1. Prove when a private leaf can preload its sole record pointer.
   The [R325 experiment](RECORD_CLEAR_R325.md#next-target) cuts
   four-column clearing by 5,810 cycles and 30 bytes per game.
   Check the actual argument, writes to the parameter and zero-page
   pair, indirect store range, decimal arithmetic, entry liveness and
   system IRQ contract. Retain the dynamic address and volatile access
   order. Require the second-record driver from the [pointer trial](optimization/round325-pointer-trial.py).
   Its absolute variant passes the normal game suite but fails on a
   second valid record. Recheck six profiles and both plans. The display
   helper runs 457 times during layout and is the next candidate.
2. Prove which accesses may observe an edited code interval or the
   state of the active routine. Model inline assembly, banking,
   interrupts and DMA separately. Do not waive whole-image checks.
3. Once eligibility is established, constrain selection to typed
   private loops. Recheck public interfaces and both parameter
   conventions, Peddle register and RAM equivalence, production
   images and normal IRQ VICE. Measure packed size separately.

## Earlier milestones

[R325](RECORD_CLEAR_R325.md) saves 1,077 and 1,089 bytes in two
Sidetris builds and 232 cycles per record initialization.

[R324](PACKED_DIVISION_R324.md) packs the dividend and quotient and
saves 358 cycles per paired input for 11 additional bytes per build.

[R323](QUOTIENT_CARRY_R323.md) rotates the quotient after the
comparison. Both builds save three bytes and 189,210 cycles.

[R322](REUSE_HIGH_R322.md) removes a high-byte reload in both
expression builds, saving another 12 cycles per iteration.

[R321](ENTRY_ADD_R321.md) saves 24 static or 12 stack cycles per
iteration on word addition and expression workloads.

[R320](INDIRECT_ORIGINS_R320.md) traces 443 conditional pointer
origins across the two builds. Keep unresolved sites explicit.

[R319](SHEET_TRIAL_R319.md) measures both Spreadsheet applications
with a fixed-address trial. The compiler still emits R318 code.

[R318](ARGUMENT_COPY_R318.md) reuses both bytes of an incoming word
inside a private wrapper. Four profiles each save six cycles per
iteration and four to five PRG bytes.

[R317](COUNTDOWN_R317.md) normalizes the countdown once and reuses
X. Both division programs save two bytes and 184 cycles per case.

[R316](REGISTER_REMAINDER_R316.md) carries the high remainder in X.
Both division wrappers use two fewer hardware stack bytes at peak
and save 13 PRG bytes.

[R315](EXIT_STORES_R315.md) publishes four private bytes once at loop
exit and uses Y for the counter. This saves three bytes and 17.89% to
18.50% of division cycles.

[R314](RESTORING_STEP_R314.md) reconstructs the carry chain in the
unsigned division loop, saving 54 bytes and over 31% of benchmark
cycles in each parameter mode.

[R313](PRIVATE_SHIFTS_R313.md) shifts pairs of private words in place,
saving 14 bytes and 576 cycles per division benchmark input for both
parameter conventions.

[R312](FALLTHROUGH_R312.md) removes proven redundant jumps and
padding in static and stack code. Nine host inputs and four benchmark
images improved.

[R311](SHARED_LINKS_R311.md) removes unread links across two helper
contexts, saving 10 bytes and 12 cycles per iteration in each stack
word benchmark.


[R310](RECURRENCE_SEED_R310.md) saves 53 bytes and 459 cycles per
rendered board in each game.


[R309](RECURRENCE_CLONE_R309.md) reclaims 87 bytes in each game.
The relocated selector improves the idiomatic cell and kernel suites.

[R308](PRIVATE_ARGUMENTS_R308.md) trims both game images by 22 bytes
and saves 316 cycles per board with all 26 control profiles unchanged.

[R307](PRIVATE_Y_R307.md) uses interprocedural Y demand for word
returns. Eight of 26 profiles improve with no slower cases. Both
word stack images shrink by six bytes.

[R306](PRIVATE_PLACEMENT_R306.md) removes 201 bytes from each game
with unchanged measured cycles and stack peaks.

[R305](SCREEN_PAGE_R305.md) carries the screen page in X and saves
360 cycles per board in both games at unchanged size.

[R304](PRIVATE_WORD_WRITES_R304.md) removes private word stores across
calls. Four profiles save 48 bytes and 681,984 cycles in total.

[R303](EXPRESSION_STACK_R303.md) removes redundant hardware stack
traffic and writes arithmetic results directly to private scratch.
Expression cycles fell 11.27% static and 10.63% stack.

[R302](WORD_LOOP_LAYOUT_R302.md) keeps the high byte in X and reorders
closed functions, saving 67 PRG bytes and 176,096 cycles across the
four word benchmarks. Static XOR saves seven bytes and 44,994 cycles.

[R301](INDEXED_FRAMES_R301.md) indexes private frames sharing a page,
saving 351,648 and 895,104 cycles in the two stack word workloads.

[R300](WORD_RETURNS_R300.md) forwards A/X to two private stack calls,
saving 149,184 cycles in each word workload and 16 PRG bytes in total.

[R299](LOOP_CARRY_R299.md) carries the counter and high state byte
on loop edges, saving 98,856 static and 97,828 stack cycles across the
original 257 branch cases.

[R298](STACK_ENTRY_R298.md) removes private entry reloads and saves
49,942 cycles across branch and nested stack cases, with 8 fewer bytes
across the two PRGs.

[R297](DISPLAY_SLOTS_R297.md) carries the board index in Y and places
the runtime in existing gaps, saving 50 bytes and 36 cycles per board.

[R296](DISPLAY_CALLS_R296.md) saves 354 cycles per board by reusing
staged values and moving invariant arguments before the loop.
[R295](MASK_SHIFT_R295.md) saves 405 cycles per board by narrowing
the predicate shift after the seed.

[R294](NESTED_FORWARD_R294.md) saves 14 bytes and 2,570 cycles across
225 explicit nested stack inputs. [R293](DISPLAY_LAYOUT_R293.md)
saves 46 and 74 PRG bytes in the games.

[R292](ROTATE_PUBLICATION_R292.md) saves 252 cycles per binary cell
and 2,268 per board. Both complete games use about 10.5% fewer keyboard
cycles at the same size and memory footprint.

[R291](INDIRECT_DISPLAY_R291.md) saves 693 and 659 bytes in the two
games, with 92,531 and 91,481 fewer cycles across 272 keyboard scenarios
each. Both programs keep their record addresses and use one additional
scratch byte in existing padding.

[R290](GAP_CLEAR_R290.md) saves 669 cycles on each complete screen
clear with no size or memory growth. The game state probes provide
a regression oracle for the next occupancy proof.

[R289](DISPLAY_COMPACTION_R289.md) shares display prefixes, recovers
known X values and unrolls the exact screen clear loop. Across seven
demos it saves 156 bytes and 3,054 cycles compared with R288.

[R288](DISPLAY_RUNS_R288.md) saves 332 bytes across seven direct
programs. Each uses one byte of private scratch.

[R287](ROTATED_LOOP_R287.md) moved the binary loop check to the
latch and saved 15.39% and 15.26% of redraw cycles. The repeated
decimal guard and register reuse opportunity is now covered.

[R286](STRIDE_INDEX_R286.md) kept the stride index in Y and saved
324 cycles per redraw. [R285](STARTUP_PLACEMENT_R285.md) recovered
eight bytes and 305 startup cycles in both games.

[R284](SELECTOR_REGISTER_R284.md) kept a word in A/X while copying a
selector in Y and saved 324 cycles per redraw.

[R283](CARRY_GUARD_R283.md) reused carry for 306 cycles per redraw.

[R282](CAPTURE_FORWARDING_R282.md) forwarded a private loop capture and
saved 324 cycles per redraw.

[R281](BINARY_STRIDE_R281.md) kept the low byte in A during the binary
stride and saved 357 cycles per redraw.

[R280](CONSTANT_PLACEMENT_R280.md) recovered 67 bytes in each complete
game by placing private tables into existing gaps.

[R279](LOOP_CALL_SCHEDULING_R279.md) scheduled Y liveness across private calls in
counted loops and saved 333 cycles per board in both complete games.

R278 [reuses private software-stack setup](REPEATED_STACK_SETUP_R278.md).
The two nested word programs save 4.72% and 2.95% in cycles and 32 and 6
PRG bytes. [R277](STATIC_CALL_SCHEDULING_R277.md) improved all eight
explicit static programs.

R276 relative word-result transport is installed and qualified against the
reconciled R275 development compiler. New full-width static/stack pairs show
stack reductions of 3.72%/4.61% and 4B/8B, with one profile's hardware peak
8→9 bytes. Software frames/allocations remain unchanged. Existing additive
fixtures save 30B/2,540 host cycles; all 41 prior profiles and complete apps
remain exact. See [R276 evidence](RELATIVE_WORD_TRANSPORT_R276.md). Next pursue
shared source/native call effects and formal domains that unlock broader loop
and application transformations; do not extend this shipped transport packet
or add a mask pass with negligible measured scope. Original pure-call reports
now distinguish source events from actual retained calls, with strict audit
still the default and mandatory for the new profiles. Goal active, main thread
only; R274 allocation qualification remains separate.

R275 shared native byte-value refactor is qualified, with zero target output/timing/allocation change. See [architecture and next consumers](OSCAR64_OPTIMIZER_ARCHITECTURE_2026-12-11.md) and `optimization/round275-native-byte-values.json`. 1,726 root tests, 207,308,800 Peddle cases, full 361-image/355-timing corpus, 41 original profiles and fresh demo/spreadsheet builds pass; previous VICE qualification transfers by exact program identity. Next build shared source/native call/effect/formal-domain facts and broader loop consumers. Audit public ABI roots separately from private-helper measurement hooks, while retaining all original benchmark domains and genuine source/physical observers. R274 scratch allocation remains provisional.

Development now belongs exclusively in `/Users/karlprosserpp/dev/c64projects/ZeroPageLang`, origin `ReadyOS-C64/ZeroPageLang`. Reconciliation, full canonical verification and push are complete (`c29cd16`); the obsolete checkout is retired and its ignored proof/build material is preserved. The old path is only a compatibility symlink to this repository. Next study the full Oscar64 optimizer architecture and code, alongside Prog8 and LLVM-MOS, and rank larger speed/size transformations by measured benefit per effort. Retain paired static/stack benchmarks and original domains. R273 is accepted; R274 is preserved development work with native/adverse/settled-qualification checks still pending. Do not promote its predicted savings into accepted history. See [the reconciliation record](RECONCILIATION_2026-12-11.md).

R272 completes private call-input liveness after R271’s recurrence inlining. See [R272 evidence](CALL_INPUT_DEAD_VALUES_R272.md) and `optimization/round272-call-input-dead-values.json`; installed and independently audited. R271 completed fixed-extent recurrence-entry inlining after R270’s word-high publication gain. See [R271 implementation and results](RECURRENCE_INLINE_R271.md), `optimization/round271-recurrence-inline.json`, and the fresh current profiles. R267/R268 stack gains remain installed; R265's size prototype remains unaccepted. Goal active, main thread only. Repository reconciliation is recorded in [the December 11 note](RECONCILIATION_2026-12-11.md). Preserve the committed migration/refactors, first-class ABI/arena/ZP artifacts, all original domains/history and public module/DLL interfaces. Git reconciliation and checkpoint/push are now explicitly authorized by the user; keep all development in the canonical GitHub checkout. No new flags, source narrowing or unrelated features.

R273 adds exact edge-aware flag facts and a complete-application consumer: renderer cycles79,419,284/80,041,364, another1.100477/1.092017% reduction; sizes/working RAM/peaks unchanged. All1715root/9Debug/1656358native/fullhost/74sections/46interactiveVICE pass. [R273 evidence](FLAG_FLOW_R273.md), `optimization/round273-exact-flag-flow.json`. Do not plan its two removed CLCs again.

## Historical priority assessment at R273

Continue ranking repeated target benefit and reusable proof against effort, following the user's priorities: broader recurrence/loop transformations, software-stack overhead, and safe coverage in complete applications. Do not plan the shipped link-write, word-return reload, recurrence inline or private call-input removals again.

The user's assessment of major remaining opportunities is the planning premise: prioritize broader recurrence/loop transformations, lower software-stack overhead and safe complete-application applicability. Rank each candidate by repeated dynamic cycles and bytes saved, breadth across both ABI families/applications and reusable proof, against implementation and validation effort. Application gaps remain substantial; recent microbenchmark gains do not establish application competitiveness.

1. **Broader recurrence/loop transformations selected from the current application costs.** R273 renderers79,419,284/80,041,364cycles over4,608cases/application retain all original source/type/decimal/direct-helper/status/SP domains. Reusable flag-flow facts now carry exact flags through branches and joins; no generic observer/control permission changed. R271’s old373,248private-entry calls, R270’s high publication and R273’s two redundant CLCs are captured. Current remaining repeated D-test budget is2,985,984cycles/application-domain, plus1,119,744fast-JMP cycles: gross overlapping opportunities only. Evaluate a reusable decimal-context/loop-entry versioning certificate against its real preheader, cold path, duplicate-code, fixed one-byte free tail capacity and code/return-address observation costs. Mode caching adds setup/traffic and an independently proved storage interval; it is not free. Prefer broader address/induction recurrences or safely expanding existing optimizer families when repeated benefit per proof effort is higher. Keep complete sources, normal/private entries and tables. Spreadsheet requires its actual full typed effects/opaque assembly to be rebound, not simplified for admission.
2. **Further software-stack costs with broad repeated impact.** R268 completes the measured word-return register cleanup while retaining both return-cell writes and all frames/reservations. R272’s private call-input setup removals are captured too. Select the next substantial frame/parameter target from current full-width/static/stack profiles, charging proof and refresh costs against actual dynamic savings. Expand existing proofs when they cover more complete applications; avoid a series of isolated micro-patterns without a meaningful measured budget. Any reservation/layout/overflow or call-contract change needs an independent original ABI proof.
3. **Concrete size opportunities remain proof-driven.** R265 measured201B/application compaction, but encoded operands before the removed span remain observable through unchecked indexes. Samples do not grant universal relocation permission. Prove every source/native/interior/export root, code-byte/address observation, physical object/bus interval and final image bound. Reuse `byte_ranges.zig`; never infer native bounds from array extents. The later generic context also rejects R255's actual cold `jmp pixelOffset`: license only an exactly rebound source projection/native entry/table/caller/index continuation. Pursue that certificate when reusable payoff justifies its effort; do not repeat the byte census or strip source effects.

Use Peddle inside increments and one appropriate settled VICE batch after relevant full checks. Source arithmetic/address ABI remains D clear; supplemental tests do not widen it. Competitor reruns remain deferred.

## Earlier measurements

R267: original225-case XOR2,380,102→2,249,170cycles(5.501109%),370→366B. Original5,879-case stack-parameter division42,783,883→42,642,787cycles(0.329788%),568→564B. Resident working20/23B, arenas256B, allocated high-water9/8B, normal HW10/8B and lifecycle ZP6B each remain. Timed write high-water9→4and8→4is reduced traffic/coverage, not allocation release. Staticdivision remains504B/29workingB/41,808,699cycles. All33other prior profiles and paired ABI controls exact.80,346actual native pairs,6real opcode faults plus separate provenance-metadata fault,1,690root+15runnerunits,7targetedDebugentries(4newtests),4filteredoriginal-backend entries,fullhost241/571/9/109,74sections andfour-image36case/eight-stepVICEpass.41installedCLIemissions exact checkedcandidate. Two host fixtures improve−24B/−72cycles:original321round−20/−60,cumulative−6,682B/−126,442hostcycles;additive35round−4/−12separate.117archives/103modulePRGs/818sidecars exact. All3fullapps exactR266:its5.79–6.13%renderer reduction remains, no new app gain. Prior46interactiveVICEsteps transfer by exact identity. Host compile costs separate/no host speedclaim. Mainthread/noagents/no git mutation; CLTSDK/libc works.


R268 adds original XOR225-case2,249,170→2,161,882cycles(3.880898%),366→360B, and original stack-parameter division5,879-case42,642,787→42,548,723cycles(0.220586%),564→558B. No allocated RAM, resident working, arena, ZP or HW-peak change; both return cells remain. 4,194,304 isolated real-instruction pairs plus80,346 actual full-source native pairs pass, with no native per-case regressions. 1,693root+15runnerunits,13filteredDebugentries(3new substantive tests),fullhost241/571/9/109,74sections,six actual opcode faults/separate provenance-metadata fault and36case/eight-stepVICE pass. All356corpus outputs/350timings and all3fullapps exactR267; prior cumulative history andR266app gains remain. Five alternating host compile medians show no meaningful speed claim. Next selection is broader recurrence and safe application coverage, not the just-shipped packet.

R269 foundation checkpoint: replay-bound word-recurrence JSR/cold-JMP certificate available for a scoped future consumer; no default control/lookup/observer gate changed and no target rewrite uses it yet. Full1,696root tests,6filteredSafe entries,fullhost and all356corpus/350timings/103modulePRGs/818sidecars/117sourcearchives exactR268. Fresh profiles retain original4,608renderer cases/application; high packet budget2,985,984cycles,call/return4,478,976,repeatedDguard3,732,480 are gross overlapping opportunities only. Next integrate the explicit real-edge context/effect proof, then invariant full-word component publication; preserve original decimal/direct-helper/status/SP and ABI domains. New compiler target outputs are unchanged, and all prior gains/resources remain.

R270: actual original-domain1,656,358native pairs, no regressions;1,700root/7filteredDebug/fullhost/74sections pass.39unchanged profile/guard/division/Spreadsheet controls,2changed measured applications; corpus354exact/2changed with unchanged sizes, all350host timings/117archives/103modulePRGs/818sidecars exact. Full source31functions and full86/72parameter bytes rebound from actual emission. No loaded/resident/arena/ZP/HW allocation gain. FinalCLI, settledVICE and installation hashes in round270 manifest. Goalactive/mainthread/noagents/no git mutation; compiler/runtime source domains and unsupported syntax preserved.


R271:1,704root/7Debug/fullhost/74sections/46fresh settled interactiveVICE pass;1,656,358actual original native pairs with real binary old-only JSRRTS and cold new-JSR proof, full source/formals/CPU/MMIO/own-HW journals. PRGs7,518/7,677B, working262/250B and all allocations/peaks unchanged; Spreadsheetexact.39otherCLIcontrols/350host timings/354corpus images/103modules/818sidecars/117archives exact;2changed measured applications retain sizes. Original321cumulative history−6,682B/−126,442hostcycles remains, additive35separate. Five alternating host medians are recorded separately. Next work follows the three impact axes above, not the just-shipped inline packet.


R272: 1,709 root / 8 filtered Debug, 165,147 actual native pairs / 32 domains, full host / 74 sections, six real opcode faults plus equal-value status-observer and independent journal controls; 108 normal-IRQ VICE cases / 24 steps pass. Original static/stack profile domains remain. XOR static/stack 4.604299% / 7.065788% faster, nested-byte stack 4.267306%; corpus 59 changed, −311 loaded bytes / −7,986 host cycles, no measured regressions. Original321 round −251/−4,090, cumulative −6,933/−130,532; additive35 round −60/−3,896 separate. All3fullapps exactR271, no new app gain. No allocated RAM/arena/ZP/peak release. Next choose a broad loop/applicable optimizer family from existing remaining dynamic costs; do not extend this shipped call-input packet. Main thread only, no agents.


R273: exact CPU flag must-facts, all predecessors/conditional edges/backedges and unknown entry/call/status barriers; first consumer removes only exact redundant definitions within a fully replay-certified caller. No CPU-state mask or ABI weakening.1,715root/9Debug/6newtests,1,656,358actual original native pairs/zero regressions; all350host timings/354corpus images/117archives/103modulePRGs/818sidecars exact,2apps changed at unchanged size.46fresh interactiveVICE and41freshinstalledCLI exact. Renderer savings883,716cycles/application-domain, unchanged7518/7677B and262/250workingB. Current baseline321 cumulative−6933B/−130532hostcycles remains; additive35 separate. Next substantial selection remains broader loops, stack costs and complete-application admission; do not chase remaining low-frequency flag clears.
