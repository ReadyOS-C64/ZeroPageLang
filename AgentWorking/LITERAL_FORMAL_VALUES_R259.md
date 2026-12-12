# R259: closed literal pointer-formal reads

The new interprocedural value certificate replaces direct reads of private pointer-formal bytes with equal immediate operands. It preserves the original full pointer types, declarations, source-to-scratch staging, formal publications, real calls/returns, pointer arithmetic and writes. The first complete-application consumer removes four ordinary pointer-byte reads per renderer pixel, saving648cycles/board. No source, ABI, memory-policy or language changes.

## Measured complete applications

| Workload | Original before → after cycles | Idiomatic before → after cycles | Pairs per application |
| --- | ---: | ---: | ---: |
| Renderer | 97,970,072 → 94,984,088 | 98,965,400 → 95,979,416 | 4,608 |
| Startup | 949,152 → 928,416 | 948,704 → 927,968 | 32 |
| Keyboard scenarios | 23,270,301 → 22,778,469 | 23,258,575 → 22,766,743 | 272 |
| Helper kernels | 56,341,651 → 56,341,651 | 56,435,554 → 56,435,554 | 741,347 |

Renderer reductions are3.047853%/3.017200%; startup2.184687%/2.185719%; keyboard2.113561%/2.114627%. No sampled regression. Eight static ADC operands change per application; four execute per pixel. Each board removes324ordinary data reads and324instruction operand-byte fetches. Other memory traffic remains.

PRGs stay7518/7677B, working storage262/250B, software arena0B and all zero-page claims unchanged. Eight instruction bytes become eight extra loaded fill bytes: fill335→343/384→392. This is **zero loaded-size or RAM saving**. All mapped spans, noncode storage, source parameter words, call PCs/targets and memory policies match. Private branch/RTS labels move within the edited region. HWpeaks renderer/startup/keys/kernels remain6/10/16/2.

## Proof and implementation

`literal_formal_values.zig` binds the actual immutable typed pointer declaration, canonical full-word initializer dominating the source loop, unique real native private call, complete source→scratch producer and full formal publication. Every actual source/formal word write is audited; unknown aliases, native entries, public/configured/physical observers and partial publications decline. Calls need not have a finite trip count: equal complete argument publication is required on every actual call, including a potentially zero-trip loop. Shared context ownership/control/IRQ/origin checks remain.

Global indexed aliases initially declined the board-copy frame correctly. Actual CPX9/INX register ranges now prove copy writes at offsets0..8 disjoint from pointers at10/12; CPX19 declines. Same-frame correlated offsets and following-frame monotonic ordinary layout are proved explicitly, not guessed from independently uncertain absolute placements. Runtime keyboard labels gain physical placement bounds only; they are not ordinary constant-value cells. Native INX/INY/DEX/DEY interval transfer handles modulo256 and kills stale memory origins.

`literal_formal_reads.zig` substitutes only equivalent direct read operands, revalidates the output and keeps size by filling. R255 independently rebuilds the literal certificate before accepting immediate pointer-base operands; a note merely triggers analysis, never grants permission. No fallback JMP is treated as a source call. Existing arithmetic/address ABI requires D clear; extra D1 native controls do not establish general source BCD semantics.

The necessary-source-shape prefilter avoids graph construction for irrelevant functions, without replacing any proof for qualifying calls. The first broad collector added about0.25s to local full-app compile medians; the next probe reduced that to about0.10s. Final normal CLI+64tass medians were1.268813→1.356546s (original,+87.7ms/+6.9%),1.559862→1.651565s (idiomatic,+91.7ms/+5.9%) and0.187941→0.197489s (pure switch,+9.5ms/+5.1%, a noisy control without a qualifying call). Final compiler costs and raw alternating samples are in `compile-time.json`; host timings are noisy and separate from emulated target cycles. All earlier samples and binaries remain available.

## Verification and history

1663checked ReleaseSafe root tests plus15runner tests pass. Ten targeted Debug tests include7substantive new cases: full source/native binding, initializer/carrier/publication/later-write failures, output/call/type preservation, second-call/public/configured/mutable-source fallbacks,1024byte/index-op cases, guarded register loops/stale origins and runtime physical-vs-ordinary bounds. A mutable screen pointer does not block an independently proved immutable colour pointer. Three reporting/protocol Python modules14/4/4tests pass, as do fullhost241/571/9/109 outcomes,350exactmetrics and74section/assemblerchecks.

1,492,518whole-source native pairs compare full rawAXYP/SP, typed formal bytes, actual source/call/inline cuts, realJSR/RTS own payloads, ordered ordinary/compiler/mask writes, actual memory/IO/finalRAM and HWpeak. Perphase7,104,448cuts/21,219,456formalbytes/2,683,620realJSRs/5,367,240ownreturnbytes. A further163,840full actual drawCell pairs cover256cell values,64status states,4SPs plus full index/selection/D controls; every pair saves72cycles, HWpeak4 stays. Focused perphase6,881,280cuts/20,971,520formalbytes/1,966,080JSRs/3,932,160ownreturnbytes. Only an unrelated Board-argument oracle is absent for this function; all real4000page writes/finalbytes remain compared. Raw flags and actual HW bytes match; inherited deadness bookkeeping does not mask comparisons or feed CPU reads.

Independent assembly reconstruction binds every byte of normal CLI images. Actual retained-ADC operand corruption rejects; actual final-CMP corruption that changes only returnZ also rejects while writes/finalRAM/outerCPU/calls/HW remain equal. One settled normalIRQ/KERNAL interactive VICE batch passes46steps across both full applications. Native and VICE images were measured before a host-only prefilter and a test-only addition; final fresh whole-image equality explicitly transfers this evidence. No unchanged target rerun is claimed.

The focused producer completed both target runs, then failed only in its metadata writer (`NameError: files`). Original controller/log retained; a separate reporter independently audits all163,840case rows, deltas and input/binary/source hashes. A binder prototype-path diagnostic also occurred after image assertions, then was corrected. Neither is accepted as a successful report or counted as an extra target run.

356fixed inputs have2changed fixed-size applications and354exactPRGs; all350hostmetriclines exact. Original321history stays−6662B/−124761hostcycles; additive35 have zero round delta. All117sourcearchives/103modulePRGs/818sidecars remain exact.34static/stack/paired controls are freshly emitted and exactR258; accepted7070profilecases/2048pairedexecutions and resources transfer by exact image identity, with zero fresh unchanged timing claim. Earlier regressions remain history, not erased by this pass. Direct competitor runs stay deferred.

The frozen record, source patch, before/after corpus and installed audit live under `AgentWorking/optimization/round259-*` and `build/opt-after/round259/`. The compiler optimization goal remains active in the main thread. Next work targets a cohesive loop-payload/address or meaningful software-stack cost, with loaded-size work still outstanding; see `NEXT_FEATURE_PLAN.md`.
