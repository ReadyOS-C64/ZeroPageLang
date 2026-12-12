# Next optimizer work on application size and loop speed

Use [R290](GAP_CLEAR_R290.md) as the baseline. Work exclusively in the
canonical GitHub checkout on the main thread. Keep all eight static and
stack pairs and the complete application differential.

1. **Extend display placement to indirect programs.** The R288
   planner found all 17 store runs and five shared tails on both games
   without fixed labels. Keep the original 693-byte target and the
   idiomatic 659-byte alignment variant. Prove every changed operand,
   caller pointer, branch page, relocated data range, indexed read and
   return payload. Use the R287 game differential. Retain direct-image
   fallbacks. Also extend matching to repeated STA without a new LDA
   when the reaching accumulator is proved. Reprice from actual loads.
2. **Prove the affected byte ranges for further compaction.** The
   [R283 prototypes](optimization/round283-startup-probes.json) save
   58, 157 or 237 bytes relative to R283. R285 already captures the
   305 startup cycles and eight bytes. R287 uses 100 bytes at $0900.
   R290 uses 107 bytes at $0964, leaving two bytes for scratch.
   Recompute capacity before pursuing a tail move. Seek savings while
   retaining the original game and board addresses. Prefer the largest
   proven layout. The [index scan](optimization/round284-startup-observers.json)
   identifies 16 reachable operand bytes for an unconstrained counter.
   The R290 Peddle checks cover both turns on every ternary board,
   including temporary AI writes. Build a compiler invariant over
   reset, guarded empty-cell insertion, nonempty turn changes and
   temporary mark restoration. Reject unknown writers and escaped
   aliases. Keep the binary bound separate from decimal arithmetic
   which already overwrites the count at seven. An O-history counter of 13 can already
   hit the pointer. Check binary and decimal index arithmetic separately.
   Include changed scratch operands in early code, indexed copy loops, all fixed origins
   and return bytes. If an index can reach a changed byte, require a
   proven bound or retain the existing layout. Keep public roots out.
   Check split section ownership and all branch pages. The earlier
   [256-byte shift](optimization/round282-initialization-probes.json)
   also needs proof for relocated pointer values.
3. **Revisit stack frames and calls.** Profile the paired nested
   applications for repeated stack parameter and frame traffic. Preserve
   real calls and the original ABI, module and DLL roots.

Compare R137 and prior-round results separately. Keep R274 provisional.
Run Peddle before settled VICE.

## Earlier milestones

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

[R279](LOOP_CALL_SCHEDULING_R279.md) scheduled private call arguments in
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
