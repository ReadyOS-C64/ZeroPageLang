# R256: schedule store values after address calculations

Checked ReleaseSafe candidate `6c64c7b4b64d04da7ded2c5cbd2b2bbfb923d9bbef821d25522cb45772f8c820` versus accepted R255 `049c290f…`. A shared native scheduler delays an immediately saved literal or private ordinary-memory byte load until its matching PLA, after address calculation. This removes genuine hardware push/pop work without reassociating decimal arithmetic, changing source parameters or adding a language feature. R255's larger word recurrence remains active.

## Measured results

Fresh normal-CLI target images and actual Peddle execution, same original sources and inputs as R255:

| Application /scope | Cases | R255 cycles | R256 cycles | Fewer cycles |
| --- | ---: | ---: | ---: | ---: |
| Original renderer | 4,608 | 108,338,072 | 103,112,600 | 4.8233% |
| Idiomatic renderer | 4,608 | 109,333,400 | 104,107,928 | 4.7794% |
| Original startup | 32 | 1,021,152 | 984,864 | 3.5536% |
| Idiomatic startup | 32 | 1,020,704 | 984,416 | 3.5552% |
| Original key/release replays | 272 | 24,978,051 | 24,117,345 | 3.4458% |
| Idiomatic key/release replays | 272 | 24,966,325 | 24,105,619 | 3.4475% |
| Original normal helper kernels | 741,347 | 56,341,651 | 56,341,651 | unchanged |
| Idiomatic normal helper kernels | 741,347 | 56,435,554 | 56,435,554 | unchanged |

Every renderer board saves 1,134 cycles: 162 actual store packets ×7 cycles. All sampled normal cases improve or remain equal. The existing 54-case legal-game subset is included within the 4,608; it is not an additional benchmark or exhaustive game-state proof. Cumulative renderer reduction since R251 is 22.7090% /22.7191%, not a sum of round percentages, elapsed gameplay measurement or competitor-parity claim.

| Resource | Original before →after | Idiomatic before →after |
| --- | ---: | ---: |
| PRG bytes | 7,518 →7,518 | 7,677 →7,677 |
| Loaded bytes excluding header | 7,516 →7,516 | 7,675 →7,675 |
| Mutable working bytes | 262 →262 | 250 →250 |
| Executable caller bytes removed | 8 | 8 |
| Total constant tail fill | 319 →327 | 368 →376 |
| Renderer/startup/key/kernel HW peak | 6/10/16/2, unchanged | 6/10/16/2, unchanged |
| Software arena /new ZP bytes | 0 /0 | 0 /0 |

This saves execution and hardware-stack traffic, not PRG bytes or allocated RAM. Four static packets shrink by two bytes each, with exact eight-byte tail fill preserving subsequent source frames/functions/data. Across the full application matrix, 1,749,276 actual PHA writes and matching PLA operations disappear per phase comparison. Whole-application HW high-water does not decrease: retained real calls still set the peak. One final raw HW byte differs in each renderer case, for precisely the last omitted push; its last-writer provenance is checked. Startup/key/kernel raw HW bytes finish equal. Ordinary final RAM and all retained ordered writes agree.

## Source/native proof and implementation

`store_value_scheduling.zig` shares complete original source/native/IRQ/banking/physical-origin admission and canonical pointer-scratch policy/ownership with the existing regional pointer optimizer. No global gate is weakened. Public/module/DLL/configured ABI/stack/ZP/placement/opaque/observer paths keep existing behavior. The full original source, declared formal widths and function/frame entries remain; every retained real JSR PC and target remains fixed. Only internal closed-region branch labels move.

The local proof matches a canonical `LDA value; PHA; ...; PLA`, crossing at most 30 native instructions. The value is a byte literal or an ordinary owned byte. Every crossed actual instruction must be contiguous with no comment/source publication/label/alternate entry, and must kill incoming A/NZ before reading them. It cannot branch/call/return, access SP, change D/I, read volatile/unknown/indexed memory, write ordinary data, or touch scratch outside the canonical pointer/value words. Ordinary reads and exact scratch writes stay in original order; the delayed ordinary source cannot alias those scratch cells. The replacement LDA has exactly the restored PLA's A/NZ effect. All other registers, C/V/D/I and final SP agree, including decimal ADC and invalid BCD nibbles. A source/hardware-stack observer rejects the complete-region certificate.

Edits must textually follow every real JSR in the selected region, preserving own return-address bytes; exact tail fill preserves later code and storage. This is not a claim that arbitrary PHA/PLA pairs can vanish, or that private ABI permits arbitrary flag masks. Three substantive tests cover literal/private values, malformed/live/volatile/mode/SP/entry/source-publication/address-width failures, shared complete application/pipeline/source immutability and public/scratch/control fallbacks.

Scheduling initially runs before R255's final recurrence. The shared source-derived indirect-write proof now validates either an actual PLA or a canonical literal/ordinary owned LDA at the value-restoration point. Every original pointer/index address instruction remains required and unchanged. The LDA cannot change P/Y or its target address; an annotation alone never licenses an indirect store. This specific actual-opcode extension preserves R255 without fake source calls, AST changes, broad topology relaxations or trusting a scheduling marker.

## Verification evidence

- Targeted Debug: six discovered tests, including all three new substantive tests and three wrappers. Root run: 1,648 checked ReleaseSafe units; isolated emulator runner: 15 units. Three reporting/protocol modules also pass. Acceptance requires the terminal root result, not an intermediate count.
- Full checked host: 241 language pass /571 compile-fail /9 runtime-fail /109 smoke; all 350 target metric rows exact R255. All 74 assembler section checks pass.
- 1,492,518 actual complete-source native pairs retain 7,104,448 actual source/call/inline cuts, 21,219,456 full formal bytes, 2,683,620 real JSRs and 5,367,240 own return payload bytes per phase. All 31 original functions are exercised. Every physical/private cut compares full RAW flags now that both phases already have R255's recurrence; do not inherit the previous changed C/V relation. All ordinary/cache writes are compared in order now that both algorithms are equal. Both phases' R254 mask dummy writes/evolution are independently checked.
- Four independently byte-bound old/current packets compare full raw pre/post CPU/SP and source value; actual old PHA/PLA/SP/read and actual new delayed load are validated. Only selected old push writes are omitted from a comparison-only HW journal/shadow. CPU reads always use actual memory; final HW differences require exact omitted-write last-producer provenance. All retained ordinary/HW writes, formal/scratch/IO reads, actual final ordinary RAM/outer CPU agree.
- 786,432 focused pairs: each app has the full 256 value ×64 status ×4 SP product over all four actual packets, plus every 16-bit base in both D modes with a full-width odd-permutation offset for the ordinary-value packet. Execute actual current normal-CLI bytes, compare raw CPU/SP/address words/all ordered scratch writes/final RAM immediately before the identical byte-bound indirect STA. Old actual PHA/PLA reads and raw last-write effects are validated. Exactly seven cycles saved in every pair, no decimal or other regression. Whole-application checks separately execute the actual volatile stores.
- Actual retained-helper SEC→CLC (same bool A), delayed-literal byte and rogue hardware-store faults all reject, using separate files/journals and a healthy two-case control. The HW fault can leave numerical results equal; raw opcode/SP/provenance checks still fail.
- Actual CLI original functions/types/arrays/options/module are snapshotted BEFORE emission. The shared pre-scheduling stage plus unchanged R255 recurrence reconstructs the saved accepted output; shared scheduling plus recurrence equals the final current normal CLI output; original source state stays exact against earlier inventories.
- Independent handwritten scheduling of the four old packets plus eight fill bytes reconstructs both entire current PRGs. Actual old/new instruction PCs are bound by non-emitting labels; original source frames/formals/helper entries and retained real call PCs/targets remain fixed. Private internal labels relocate within the closed caller only.
- One settled two-app normal-IRQ/KERNAL interactive VICE batch passes all 46 steps without degraded steps. Peddle supplies target cycle measurements.

A final admission-only tightening rejects forced-byte operands globally, including case/whitespace variants, because effect/origin parsing normalizes hints and could otherwise conceal different physical pages. The additional negative passes in Debug. Current normal CLI/source-bound host/corpus/34control emissions and independent image binding are refreshed; target images remain exactly those used by the native/focused/VICE executions, so those results transfer by image identity without duplicated measurements. The earlier Debug root run was explicitly stopped after source hardening and replaced by the complete current checked ReleaseSafe run; its partial diagnostic log is retained and is not counted as passing. Both modes retain runtime safety checks.

The first native diagnostic rejected both healthy phases at a shared branch join because an unexecuted packet's end PC was also a join target. The checker now records that end only for the actual active invocation, keeping actual starts/finishes and all write/CPU checks. No production admission changed. Initial independent binder diagnostics (default labels format and differing source statement IDs) remain separate; binding now uses VICE labels and checks actual closed-region label displacement rather than hardcoded branch IDs.

All 356 fixed sources remain: two full-app images change at equal size, 354 PRGs/350 host metrics exact. Original 321-input history stays −6,662 bytes /−124,590 host cycles; additive 35 remains separate. All 117 source archives, 103 module PRGs and 818 sidecars stay exact. All 34 original static/stack profile/pair outputs are freshly emitted and PRG/ASM/labels/full normalized maps exact R255; accepted 7,070 profile and 2,048 paired timings/resources transfer by identity, with no fresh unchanged timing claim or discarded regression. R255's decimal fallback cost remains historical; this scheduler adds no decimal regression.

Five alternating normal compile+assembler samples/app in `compile-time.json` separately record local host costs. Medians are 1.2147→1.3159s /1.4842→1.6034s, about 0.10/0.12s extra. Other checks ran concurrently; these are noisy local compiler costs, not target timings.

Next prefer substantial residual software-stack staging/frame addressing or broader paired-pointer/address-loop work based on the actual remaining code. The old PHA/PLA store traffic and R255 offset recomputation are already captured. Avoid more tiny spill/tail campaigns; retain full-width source/public interfaces and compare total benefit to proof/maintenance effort. Goal active, main thread only; no git mutation.
