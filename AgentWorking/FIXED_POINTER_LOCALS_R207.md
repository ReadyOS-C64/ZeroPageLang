# R207: reclaim unused const-pointer snapshots

R206 `33e02b3b…` is the baseline. Verified R207 compiler is `f2995958fbea21b777b04a1d037126e5488b747b6024979e522b96625f56c2ce`. The [complete record](optimization/round207-fixed-pointer-locals.json), original/prior snapshots, code/driver/source archives and implementation patch retain 6,740 checked hashes and 98 unchanged source/refactor archives. Main thread only.

Twenty-one of the 24 static/stack profiles improve by 24–32 PRG bytes and 6–8 ordinary working bytes each. Their initialization saves exactly 24 or 32 cycles per benchmark invocation, including count zero. This is a size/RAM improvement with a fixed setup saving; it does not accelerate each loop iteration. Three default-static controls and all 345 corpus programs remain exact. Totals of 560 PRG bytes and 140 working bytes are sums across separate benchmark images, not the memory saving in one application.

| Primary profile | PRG bytes before → after | Protocol cycles before → after | Working RAM before → after |
| --- | ---: | ---: | ---: |
| Static branch | 310 → 278 | 1,338,769 → 1,330,545 | 26 → 18 |
| Stack branch | 342 → 310 | 1,551,624 → 1,543,400 | 24 → 16 |
| Static leaf | 226 → 202 | 952,825 → 947,425 | 19 → 13 |
| Stack leaf | 277 → 253 | 1,465,215 → 1,459,815 | 19 → 13 |
| Static nested | 269 → 245 | 1,566,325 → 1,560,925 | 21 → 15 |
| Stack nested | 389 → 365 | 3,113,551 → 3,108,151 | 19 → 13 |

All 24 profiles remain in the analysis, including expression, XOR, masked and byte-parameter pairs. After measurements execute 4,949 changed calls freshly; three exact images transfer 707 cases. All 5,656 before cases transfer through exact R206 images. Existing timed/lifecycle ZP byte sets, software written/reserved usage and hardware peaks remain equal within each pair. Original 321 identical-input corpus totals since R137 remain −6,125B/−105,112 cycles; this round makes no additional corpus claim.

## Implementation and source contract

A dedicated `fixed_pointer_locals` mode reuses the existing private storage proof. General and real/late parameter eligibility stay unchanged. It admits only a top-level explicitly typed immutable local pointer initialized with a literal `@ptrFromInt`, matching the complete frame-slot child/volatile/many type, with an ordinary private two-byte allocation. Exactly one adjacent STA/STX initialization packet must belong to its logical source owner. Every reference, allocation alias, numerical access, software arena, interface and image/hardware observer guard remains required. Any inline assembly rejects the new mode. Unknown indexed effective addresses and currently unproved custom-pointer field observations remain conservative rejections.

Only the two stores and their complete unused cell disappear. Actual register producers, both complete pointer-byte source publications and every actual pointee instruction remain. The source pointer is never retyped as an integer. `*volatile T` describes volatile pointee access; unused ordinary pointer-value storage does not itself become MMIO. Static locals in mixed stack applications can qualify without changing stack parameters or the application's first-class frame policy.

The ABI documentation now explicitly distinguishes private local storage from callable parameter/interface layout. An explicit static convention pins entry/parameters and calling convention; it does not require every otherwise unobservable local cell to survive optimization. Exported/module/placement/escaping frames remain protected by the existing guards. No language syntax, compiler flag, public ABI or zero-page policy was added.

## Verification and limits

- Independent complete frontend/loader inventories and assembler certificates cover all 21 changed profiles and 70 pointer slots: original raw declarations, complete pointer types/qualifiers, literal producers, logical ownership, exact same-line edits, every symbolic reference, allocations and remaining data spans. Existing production numeric/arena guards remain; the independent certificate is not a general static indirect-pointer range theorem.
- 1,462,272 fresh paired Peddle source cases cover every 16-bit seed (or byte seed/sample pair) at count one plus 16 edges at every byte count for each changed profile. Independent integer outputs, all actual pointer values, every retained instruction's raw A/X/Y/P/SP, ordered source publications/logical boundaries, actual effective data reads and nonpointer writes, raw real calls, hardware events and mapped/external RAM agree. Source domain is D-clear with four rotating SP contexts. The 650,490,112 instruction checks and 1,143,717,632 events are counts, not distinct source input combinations.
- 196,608 fresh backend pairs cover three pointer qualifier/child shapes, all A/status bytes and an invertible X permutation covering every AX payload. These manual backend fragments deliberately supply arbitrary register values; separate whole-source proof establishes literal initialization and actual pointee accesses. This is not an all-register/status/SP Cartesian grid.
- 17 independent static and four runtime adverse cases reject forged types/qualifiers/ownership, partial/escaped/aliased storage, wrong actual publications, equal-valued swapped pointer identities and extra real PHA/PLA despite equal raw CPU. Three backend corrupt-publication controls also reject.
- 224 independent opcode/page traces plus every changed protocol case attribute savings entirely to the removed initialization stores. Each store executes once at four cycles; no branch/indexed page delta or hardware-opcode change occurs.
- 1,415 Zig tests, 14 report tests, four protocol tests, 74 section/assembler fixtures, and the full host suite (230 language pass, 571 compile-fail, nine runtime-fail, 109 smoke) pass. All 103 module/placement PRGs and 818 module/disk sidecars remain exact. There are 369 exact prototype/production PRG/ASM/label/map bindings: all 24 profiles and all 345 corpus images.
- VICE passes 20 independent word cases/eight steps for actual primary leaf/branch static and stack sources with normal interrupts enabled. Mixed-stack generated harness mains have additional pointer cells, so their 56/72B whole-harness savings are explicitly separate from the original benchmark's 24/32B savings.

The pinned Peddle PLA callback limit remains. No general transistor/bus timing equivalence, universal percentage gain or new competitor ranking is inferred. No commit, reset, worktree or remote action occurred.

## Next measured opportunity

The leaf loop still assembles a word argument into A/X immediately before an inline callee transfers its high byte back into A. Prove a bounded register-transfer cancellation with complete actual low/high source publications and exact raw CPU at the end of the group and all physical ABI boundaries. Start with a census and private pure high-byte-first inline bodies; retain every real stack-call ABI. This can reduce cycles per iteration, unlike R207's fixed setup gain. See [the next plan](NEXT_FEATURE_PLAN.md).
