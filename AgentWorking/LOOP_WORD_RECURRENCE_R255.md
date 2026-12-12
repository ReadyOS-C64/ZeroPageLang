# R255: finite word/address recurrences across real calls

Checked ReleaseSafe candidate `049c290fcec67fe7772e24bf7a78424719d9919e4ac6e89b057f2f20b106cdf3`, versus accepted R254 `a2f65d5f…`. A private helper that recomputes a base plus a finite selector-dependent offset can use its existing word local as a recurrence across a proved sequential loop. Real calls, full original parameter types/slots, source-owned addresses and the normal helper entry/body remain. This is compiler optimization, with no language feature, flag, arena or zero-page policy change.

## Measured impact

Fresh Peddle runs of the normal compiler outputs, on the same original source and inputs as R254:

| Application / scope | Cases | R254 cycles | R255 cycles | Fewer cycles |
| --- | ---: | ---: | ---: | ---: |
| Original renderer | 4,608 | 124,553,624 | 108,338,072 | 13.0189% |
| Idiomatic renderer | 4,608 | 125,880,728 | 109,333,400 | 13.1452% |
| Original startup | 32 | 1,133,760 | 1,021,152 | 9.9323% |
| Idiomatic startup | 32 | 1,135,616 | 1,020,704 | 10.1189% |
| Original key/release replays | 272 | 27,648,972 | 24,978,051 | 9.6601% |
| Idiomatic key/release replays | 272 | 27,691,894 | 24,966,325 | 9.8425% |
| Original normal helper kernels | 741,347 | 56,341,651 | 56,341,651 | unchanged |
| Idiomatic normal helper kernels | 741,347 | 56,435,554 | 56,435,554 | unchanged |

No sampled normal-application case regresses. Renderer savings are 3,519 /3,591 cycles per board, or 391 /399 cycles per nine-call cell loop in these images. Different old lookup page placements account for the difference; these are not universal per-call constants. The existing 54-case legal-game subset improves 13.0781% /13.2043%, within the 4,608 cases rather than additional measurements or exhaustive game-state coverage. Cumulative renderer reduction since R251 is 18.7921% /18.8402%. Keep denominators separate; no elapsed-gameplay or competitor-parity claim follows.

| Resource | Original before → after | Idiomatic before → after |
| --- | ---: | ---: |
| PRG bytes | 7,518 → 7,518 | 7,677 → 7,677 |
| Loaded bytes excluding header | 7,516 → 7,516 | 7,675 → 7,675 |
| Mutable working bytes | 262 → 262 | 250 → 250 |
| Total constant zero-fill | 381 → 319 | 430 → 368 |
| Added executable /readonly stride bytes | 53 /9 | 53 /9 |
| Renderer /startup /key /normal-kernel HW peak | 6 /10 /16 /2, unchanged | 6 /10 /16 /2, unchanged |
| Software arena /new zero-page bytes | 0 /0 | 0 /0 |

There is no loaded-size or RAM saving this round. The new callable packet and nine-byte table replace 62 already-loaded zero bytes; ten of the original 72 gap bytes remain. All original function/source-data labels and addresses stay fixed. The existing two-byte word local gains a lifetime across the loop; it does not gain an allocation. Selected private-word writes fall from 3,790,098 to 1,749,276 over the full application matrix, with all other ordered writes retained. These are cache-cell writes, not the entire application's memory traffic.

## Decimal fallback and focused full-width proof

The new actual callable entry detects D without using the hardware stack: fixed `LDA #9; CLC; ADC #1; CMP #10` distinguishes binary from decimal. Decimal execution branches to the untouched original helper body. Binary index zero seeds the existing word from the complete base; later calls add a proved byte stride, using full carry into the high byte. The source helper's ordinary entry retains its entire original 16-bit base /8-bit index domain and raw behavior, including decimal mode.

A separate real-6502 loop harness runs both CURRENT compiler images across every one of 65,536 bases in both modes, plus a full status/SP edge grid. Actual harness instructions publish arguments before each real call; there is no mid-execution source/CPU substitution. There are 133,888 pairs/app, 267,776 combined, with 2,409,984 real calls and 4,819,968 own return bytes per phase across both apps. Every actual entry compares full CPU/SP/three formal bytes/cache prestate; each return checks actual A/X/Y/NZ/SP/DI and the actual word, with C/V caller-dead in this explicit harness. All other ordered writes, actual final RAM/HW/outer CPU match.

| Focused nine-call harness | Before cycles | After cycles | Cases |
| --- | ---: | ---: | ---: |
| Original binary | 80,466,688 | 54,291,584 | 66,944 |
| Idiomatic binary | 81,002,240 | 54,291,584 | 66,944 |
| Original decimal | 80,466,688 | 88,901,632 | 66,944 |
| Idiomatic decimal | 81,002,240 | 89,437,184 | 66,944 |

The decimal fallback has a real 126-cycle regression per nine-call loop, 14 cycles per selected call in these layouts. A page-crossing taken mode branch can cost one further cycle in other layouts. All 133,888 combined decimal regressions remain recorded. The binary focused harness improves approximately 32.5% /33.0%; that is not a whole-application percentage. All standalone normal helper kernels remain exact because their original callable entry/body is unchanged.

## Shared implementation and proof

`selector_word_add.zig` now shares its original typed source-family projection with the recurrence consumer. It derives `base + offset(index)` and first differences for a literal 2–32-trip range. Initial offset must be zero; decreasing or greater-than-byte strides decline. Full source base and index types remain u16/u8, not narrowed signatures or enum-member assumptions. Eight-trip renamed sources and a twelve-trip four-column family are admitted. A leading-zero/cheap 32-trip family is rejected by the whole-loop profitability model.

`recurrenceNative` validates every actual instruction in the current helper: complete initial copy, each conditional full-word prefix add and carry through X, coalesced high publication, the independently source/payload-certified immutable selector guard, tail ADC and return. No incoming A/X/NZ/C dependency, Y/SP/D/I operation or V observation is hidden. This is a symbolic binary word-add proof over the full base width; compilation does not enumerate 65,536 bases. Decimal reassociation is explicitly excluded.

The cost model uses the old paths' minimum cycles, new indexed-read page-crossing maximum and the seed branch's page-crossing maximum. The bound is 40 cycles for the first call plus 53 for each following call, compared with the exact recognized old family. One initial draft omitted the seed's possible extra page cycle; it was corrected before promotion. The flat two-trip native fixture admits at 94 old minimum versus 93 new maximum; the same fully recognized 32-trip body declines at an aggregate loss.

`loop_word_recurrence.zig` reuses complete source/native/IRQ/banking/code-origin and guarded-table admission. It proves the actual zero-counter packet dominates every loop entry, forward preheader control, full capture/counter ownership, literal trip guard and single latch. The selected real call must be mandatory once per iteration with its actual byte-formal publication from the captured counter. The full base, cached word, counter/capture words and source pointer words must survive every other actual/transitive effect. Source-derived indirect stores retain their exact address packets; all calls must preserve D through the loop. Public/module/configured ABI/stack/ZP/placement/opaque/observer cases keep the original path. Forced-byte native operands decline globally in this consumer: effect normalization cannot license a truncated pointer-base read as the ordinary owned field.

A source-aware query proves both actual caller C and V dead after the original call. The private entry retains real JSR/RTS and the full original formals; its A/X/Y/NZ/SP/DI results agree with the original call. C/V may differ only through this certified interval, until actual definitions kill them before any observation. The normal helper body stays byte-exact. The output changes one three-byte JSR target and an exactly sized literal zero-fill extent. All following source storage/entries remain fixed. Prefix labels use an independent compiler namespace; structural statement labels do not move or renumber.

The generated slow JMP is a compiler-owned internal continuation into the original helper, not an additional source call. Generic source-call-topology admission remains conservative about it. The new pass therefore runs last; a later regional optimizer will need validated private-entry/continuation facts rather than treating a marker or alias name as a source function. No production admission was relaxed to get this result. Native byte-range tests still analyze the actual complete FINAL images directly through their storage/layout models, preserving all eleven original lookup-domain assertions; that analysis does not require code-rewrite/source-observer admission. The previous incidental topology-gate dependency was removed from the test, not from production guards.

Reference: Oscar64's pinned `443e3232275d43e02928c5f39681ccf4186afeb8` [InterCode.cpp](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/InterCode.cpp), inspected locally at `UpdateLinearCombinations` and `ConstSingleLoopOptimization`, tracks bounded base/step/count information and evaluates constant loop work. This extends the loop/range/constant-data lessons already recorded from Oscar64 and Prog8; it does not port C promotion rules or assert that either uses this exact cached-word lowering.

## Verification and durable evidence

- 1,645 root Zig units plus 15 emulator-runner units; 15 targeted Debug tests include the seven new recurrence tests, five native-range tests and three discovery wrappers. Three reporting/protocol modules also pass.
- Full host 241 language-pass /571 compile-fail /9 runtime-fail /109 smoke cases; all 350 target metric lines identical to R254. All 74 assembler section checks pass.
- 1,492,518 full current-source native pairs, with 7,104,448 actual source/call/inline cuts and 21,219,456 full formal bytes per phase. 2,683,620 real JSRs and 5,367,240 own return payload bytes per phase stay equal. All original source functions are exercised; original actual call PCs remain fixed and raw final HW differences are zero.
- 97,182 recurrence groups /874,638 selected calls per phase. Actual base/D invariance, sequential index, compared cache entry bytes, previous actual return and current word are checked. Only the two existing private cache cells during selected invocations legitimately have different intermediate write sequences. Their no-observer/alias proof, complete value checks and unchanged final RAM are explicit.
- Actual C/V provenance starts only at selected returns. It is propagated only through retained instructions that cannot consume/observe it and discharged at each actual flag definition; unknown opcodes, live flag reads, calls and returns reject an outstanding license. Other CPU state remains raw. Both phases already use R254 masks: do not reuse the earlier old-bool-A/new-carry relation or insist on raw private inline C/V before their actual kills. No comparison shadow drives CPU reads.
- The 267,776 focused binary/decimal pairs above preserve all width/mode/SP domains and every regression. This is separate from the normal application's no-regression result.
- Actual CLI loader snapshots the entire original functions/types/arrays/options/module BEFORE any emission, binds the shared pre-recurrence checkpoint to R254 normal output and the shared rewrite/final pipeline to current CLI output, and verifies no source mutation against the earlier complete inventories.
- An independent hand-derived recurrence/mode-detector assembly, original-image patch and exact byte-width accounting reconstruct both entire PRGs. Every old label/address and source-owned section descriptor is exact. Original helper body/table retained; 53 code +9 readonly bytes consume 62 zero-fill bytes, not source objects.
- Real target faults in retained-helper carry (same bool A), a stride byte and an added hardware store fail. The hardware fault can leave a low-base cache high byte equal; actual opcode/SP/write provenance still rejects it. Faults use separate artifacts/journals.
- One final two-app normal-IRQ/KERNAL/keyboard VICE batch passes all 46 interactive steps, with no degraded steps. Later cost/hint admission tightening leaves both exact tested target images unchanged, confirmed by complete-image binding.

All 356 fixed sources remain, with two complete-app images changed at equal size; 354 images and all 350 host metrics are exact. Original 321-source history stays −6,662B /−124,590 host cycles; additive 35-source history stays separate. All 117 archived sources, 103 module PRGs and 818 sidecars are exact. All 30 original profiles plus four first-class static/stack paired examples are freshly emitted and PRG/ASM/label/full-map exact R254; their accepted earlier timing/RAM/stack/ZP results transfer by image identity. No fresh unchanged timing claim or discarded earlier regression.

Normal compile/assembler host wall samples are recorded separately in `compile-time.json`; compare only its bound before/after binaries and raw alternating samples. Five alternating before/after medians are 1.0213→1.0865s and 1.2531→1.3320s, approximately 6.38% /6.30% more host time. These are noisy local compiler costs, not target-cycle measurements.

Next select a substantial residual software-stack staging/addressing cost or broader paired-pointer/address-loop work from current output. The actual offset helper still makes real calls; its old recomputation is already removed. Source/public-interface-aware loaded-size work remains important, but do not spend successive turns on tiny padding/tail campaigns. A future post-recurrence regional consumer must carry validated compiler-owned call/continuation facts. Goal remains active, main thread only; no git mutation or source/ABI narrowing.
