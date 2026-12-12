# R273: exact CPU flag flow in complete applications

Status: accepted and installed; 41 fresh installed CLI emissions match the checked candidate. See `optimization/round273-exact-flag-flow.json` and the final installed audit. Goal active; main thread only, no git mutation.

## Implementation

`flag_flow.zig` computes forward must-facts at every real CFG instruction. Each code section and every actual internal JSR/cross-section target starts unknown. Both conditional edges refine only the tested flag; joins retain only facts shared by every reachable predecessor, including backedges. Calls, status restores and unknown effects discard knowledge. Exact instruction definitions include literal-load N/Z, CMP/CPX/CPY #0 carry, LSR negative, and constant logical results. There is no assumption that entry D is clear. Only canonical CLC/SEC/CLV definitions with their exact raw result already present may be redundant. No caller-clobber summary, source-consumer exemption or mode-changing instruction removal is introduced.

The first consumer runs inside the existing terminal recurrence-inline producer after its complete original source/native replay and source/native entry, pointer, hardware-stack, physical-code and address observation proofs. It analyzes the actual entire proposed caller and removes exact redundant flag definitions only from the actual inline entry onward. All original source functions, typed parameters, declarations/options, source consumers, memory accesses, calls and normal/private native entries/tables remain. Removed bytes return as unreachable canonical caller-tail fill, preserving the caller reservation and every following code/data object address. All conditional spans and encoded byte totals are rechecked. Generic admission, call/return/observer gates remain unchanged.

Both complete renderer examples remove two CLCs: the inline D test already receives C=0 from the real loop-bound BCC; the blank-store path already receives C=0 from its real predicate BCC. Decimal-path and direct-entry behavior remain exact. No source names, pixel counts or value widths were narrowed. A test-only checkpoint retains the original R271 inline result for composition assertions.

## Measured impact against installed R272

| Original native domain | Cases per application | Original application cycles | Idiomatic application cycles |
|---|---:|---:|---:|
| renderer | 4,608 | 80,303,000 → 79,419,284 | 80,925,080 → 80,041,364 |
| cell | 81,920 | 168,941,256 → 167,244,048 | 169,268,936 → 167,571,728 |
| startup | 32 | 826,464 → 816,672 | 823,424 → 813,632 |
| keys | 272 | 20,360,295 → 20,135,097 | 20,287,090 → 20,061,892 |
| kernels | 741,347 | 56,341,651 → 56,341,651 | 56,435,554 → 56,435,554 |

Renderer reductions: 1.100477% / 1.092017%. Each original 4,608-case domain saves 883,716 cycles. Every domain has zero per-case regressions; each domain’s entire cycle delta equals exactly two cycles per actual removed old flag instruction. No retained branch-layout cost appears in these measured totals.

PRGs remain 7,518 / 7,677 bytes; resident working storage 262 / 250 bytes. No allocated RAM, arena, ZP policy/reservation or hardware-stack peak changes. Function code shrinks by two bytes, returned as two unreachable tail bytes; no loaded-size saving is claimed. Spreadsheet remains exact at 35,058B / 720 working bytes. All other 39 normal CLI controls—including every original static/stack and paired control—are exact in PRG/ASM/labels/full normalized maps, so their original timing/resource histories transfer by exact native identity. No new benchmark protocol or competitor comparison.

Full host: 241 language pass / 571 compile-fail / 9 runtime-fail / 109 smoke. All 350 timings and 354 of 356 corpus images remain exact; only the two complete application images change at unchanged sizes. No new corpus-host cycle or byte delta. Original 321-input cumulative baseline remains −6,933 bytes / −130,532 host cycles; additive 35-input history remains separate. All 117 archived source inputs, 103 module PRGs and 818 sidecars remain exact. These corpus totals are not complete-program percentage claims.

## Behavior proof

All 1,715 root tests, nine filtered Debug entries (six new substantive tests), 74 section checks and all 1,656,358 original full-source native pairs pass. Domains retain every original startup/keyboard/renderer, full-byte cell/selection/status/SP, full-word helper base, out-of-range selector, decimal/direct-helper and board oracle case. Fresh actual production frontend/emitter inventories bind all 31 original functions, full bodies/types/options and all 86 / 72 declared parameter bytes to actual native labels and widths. No guessed ABI plan, truncated source or fake after function.

At every retained instruction, the checker requires exact raw A/X/Y/P/SP and logical instruction identity. It executes each actual old-only CLC/SEC/CLV and independently verifies its opcode, required incoming raw flag, unchanged entire CPU, real one-byte PC advance and no memory/stack/MMIO effect. There are no pending output masks, liveness allowances or CPU/memory repairs. Every retained ordered logical read/write/MMIO, source carrier, full parameter and source-entry/return cut remains exact. Every actual JSR/RTS validates its own physical return payload and SP. All 256 final hardware-stack cells independently match their own actual initial bytes or actual bus-journal last writer, including decimal calls with changed physical PCs.

Six independently assembled real after opcode/operand faults reject. Independently rebinding actual same-extent SEC/NOP prefixes in both images makes a deleted CLC nonidentity while raw CPU is still equal immediately before it: the identity guard rejects. Disabling only that precondition still rejects when actual old execution changes raw CPU. A separate metadata-only last-writer fault preserves raw CPU and raw hardware bytes and fails independent journal derivation. Adverse controls never enter performance totals.

One settled normal-IRQ batch passes 46 original interactive VICE steps on both actual final normal CLI application images: original keyboard/KERNAL scenarios, invalid moves, two-player/AI wins and draws, screen/color/border checks. Prior unchanged static/stack benchmark VICE evidence transfers only by exact native image identity. Host compiler+assembler medians use five alternating samples and remain separate; no host speedup claim.

## Reference lessons and next priority

Pinned Oscar64 native flag use/definition tracking reinforces that carry must be modeled as real data, not treated as a free scratch bit. Pinned Prog8 peephole comments explicitly preserve flag-producing loads before branches; this pass likewise requires exact raw flags across every predecessor. The implementation is independent and uses the local NMOS instruction effects model.

An initial D-check hoisting assessment found that loop unswitching needs duplicated body code; caching mode adds setup/traffic plus an independently proved storage interval. Caller free tail capacity was only one byte, so neither is a free transformation. Forward exact flag reuse captures a measured application gain and creates a reusable fact analysis without those costs. This is not removal of the repeated decimal checks themselves.

Next work remains broad recurrence/loop transformations, substantial software-stack overhead and safe complete-application admission, ranked by repeated target benefit and reusable proof against effort. Do not count the removed two flag definitions again. Remaining gross renderer costs are 2,985,984 D-guard cycles and 1,119,744 fast-JMP cycles/application-domain, overlapping opportunities requiring preheader/cold/duplication/layout/observation accounting. Compare against broader address/induction transformations and remaining frame/parameter traffic; avoid extending isolated tiny patterns. Significant complete-application gaps remain.
