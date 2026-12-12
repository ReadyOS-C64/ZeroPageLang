# R266: invariant compiler argument staging outside application loops

R266 implements loop argument hoisting in normal `zp64c` output. Two ordinary invariant byte arguments are staged once before a proved positive loop instead of on each iteration. Full source declarations, parameter widths, formal publications, actual calls, code extents and final mutable storage remain. There are no new flags or language/ABI exceptions. Public/module/configured/unknown cases retain their original paths.

Selection followed actual dynamic profiles. Hypothetical game-pointer immediate reads saved only 11,728 cycles over 272 keyboard cases (about 0.053%) and no renderer cycles. In contrast, `drawCell` plus its pixel recurrence accounted for roughly 90% of renderer execution. The new transform reuses existing early-publication, loop, alias, indirect-store and liveness infrastructure before the later private recurrence entry is introduced; it does not bypass that entry's unresolved generic context restriction.

## Actual results against installed R264

| Application / original protocol | Cases | Before cycles | R266 cycles | Reduction |
|---|---:|---:|---:|---:|
| Original renderer | 4,608 | 91,624,856 | 86,316,440 | 5.793642% |
| Idiomatic renderer | 4,608 | 92,620,184 | 86,938,520 | 6.134369% |
| Original startup | 32 | 905,088 | 868,224 | 4.072974% |
| Idiomatic startup | 32 | 904,640 | 865,184 | 4.361514% |
| Original keyboard | 272 | 22,225,158 | 21,350,790 | 3.934136% |
| Idiomatic keyboard | 272 | 22,213,432 | 21,277,585 | 4.212978% |
| Original direct drawCell | 81,920 | 189,093,576 | 178,607,816 | 5.545276% |
| Idiomatic direct drawCell | 81,920 | 190,158,536 | 178,935,496 | 5.901939% |
| Original full retained kernels | 741,347 | 56,341,651 | 56,341,651 | 0% |
| Idiomatic full retained kernels | 741,347 | 56,435,554 | 56,435,554 | 0% |

No sampled regressions. These are the original complete protocols, including the full normal glyph-entry domain and direct drawCell decimal/status/SP supplements. D-clear source arithmetic/address ABI remains unchanged. The idiomatic gain includes a favorable branch alignment change; do not attribute its entire delta to removed staging instructions alone.

Loaded PRGs remain 7,518/7,677 bytes; working storage remains 262/250 bytes, with no software arena or zero-page saving. Renderer/startup/keyboard hardware peaks stay 6/10/16 bytes. All data/parameter frames and their labels retain actual addresses and sizes. The separate R265 201-byte relocation prototype remains unaccepted and contributes zero installed savings.

## Permission and verification

`loop_argument_hoisting.zig` binds actual ordinary identifier arguments to original private byte/bool/enum parameters. Complete source/native region admission and original pointer-origin separation remain mandatory. The shared `finite_loop_control` proves positive counted execution and entry/latch topology. A predecessor meet requires the actual packet on every body-to-latch path. `writesSafe` checks the source, target, counter, capture and pointer words across the interval and closed transitive calls; each projected indirect write remains coupled to its real source/address packet.

Shared `loop_formal_bytes.Prefix` excludes earlier observations of the new scratch value, including guarded-table/wrong-page rules and transitive calls. R257's existing interval-only scratch origin proof permits indexed effects outside the changed interval; every actual interval write and early read is still checked. It supplies no global immutable-scratch fact. Equates and readonly formal aliases block the target. Source-aware liveness proves the removed LDA outputs dead, and the dominating zero initializer kills the hoisted A/NZ outputs. Equal six-byte packets move without changing the enclosing code size; original and proposed branches must fit. A conservative branch-page cost bound must leave positive benefit. No array extent is used as an index bound.

Targeted Debug tests cover both full applications, renamed eight-trip sources, immutable original ASTs, public/configured/code observers, early direct and transitive reads, source mutations, aliases, missing initializers/latches and bypass paths. All 1,686 root tests, 15 runner tests, four substantive new targeted tests (seven filtered runner entries), the complete 241-pass/571-compile-fail/9-runtime-fail/109-smoke host suite, reporting/protocol tests and 74 section/assembler checks pass.

The independent unchanged-Peddle harness executes 1,656,358 actual normal CLI image pairs. It independently reconstructs the exact moved packets and validates both annotated images against the unannotated normal CLI outputs. All remaining native source lines stay identical. Every ordinary read/write, full source/formal cut, MMIO event, own JSR/RTS, final mutable object and external RAM is checked. Each moved LDA/STA executes on its actual CPU with exact source/target/value checks. Only A/NZ may temporarily differ, until both CPUs execute the same actual pure LDA kill; no CPU or memory is repaired. Changed surviving raw hardware return bytes require exact callsite/serial/byte provenance and each real image's return address.

Three actual native source/target/accumulator-kill faults reject. A separate last-producer metadata fault rejects final hardware attribution without changing actual CPU/image execution. These controls are not timing evidence. An initial checker diagnostic incorrectly required equal next instruction identity before processing a scheduled moved packet; the retained diagnostic and corrected exact-boundary handling are separate from successful measurements.

One settled 46-step normal-IRQ/KERNAL interactive VICE batch passes on the actual candidate applications. All 34 original static/stack profile/pair outputs and four additional guard/division controls freshly match prior PRG/ASM/labels/full normalized resource maps; their complete timings/resources/regressions transfer by identity. No competitor rerun. The original 356-input corpus has exactly two changed application images and zero byte/host-cycle delta; all 350 host timings remain exact. Original 321 history remains −6,662 bytes/−126,382 host cycles; additive 35 stays separate. All 117 source archives, 103 module PRGs and 818 sidecars remain exact.

Five alternating normal CLI compile+assembler calls per phase measured host medians 1.3921→1.4254 seconds (original), 1.6961→1.7629 (idiomatic), 0.1931→0.1927 (pure switch). Keep these local host costs separate from target gains; no host speed improvement is claimed.

Sources, immutable baseline references, exact per-protocol rows and all evidence hashes are frozen in `optimization/round266-loop-argument-hoisting.json`. Goal remains active, main thread only, with no git mutation. Next prioritize measured software-stack staging/FP/SP overhead and broader address/word recurrences; retain the size prototype's unresolved observer obligation explicitly.
