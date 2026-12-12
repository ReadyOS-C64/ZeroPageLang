# R265: measured application compaction, not installed

The two original Tic-Tac-Toe assemblies can each lose the unused normal `glyphFilled` code region (201 bytes, including retired fill). Its full three-byte parameter frame remains live through the actual inline copy. `glyphColor` remains called. These are assembly experiments, **not an admitted compiler optimization**. Installed R264 remains unchanged; all 262 production source hashes match its record.

| Actual image / protocol | Before | Prototype | Regressing cases |
|---|---:|---:|---:|
| Original PRG bytes | 7,518 | 7,317 | — |
| Idiomatic PRG bytes | 7,677 | 7,476 | — |
| Original renderer, 4,608 cases, cycles | 91,624,856 | 91,631,822 | 4,608, worst +2 |
| Idiomatic renderer, 4,608 cases, cycles | 92,620,184 | 92,285,996 | 0 |
| Original startup, 32 cases, cycles | 905,088 | 905,152 | 32, worst +2 |
| Idiomatic startup, 32 cases, cycles | 904,640 | 902,048 | 0 |
| Original keyboard, 272 cases, cycles | 22,225,158 | 22,226,676 | 272, worst +32 |
| Idiomatic keyboard, 272 cases, cycles | 22,213,432 | 22,152,732 | 0 |
| Original retained kernels, 610,275 cases, cycles | 52,153,459 | 52,153,459 | 0 |
| Idiomatic retained kernels, 610,275 cases, cycles | 52,377,906 | 52,377,906 | 0 |

Total 1,230,374 native pairs; one settled 46-step interactive VICE batch passes for the prototypes. Working storage stays 262/250 bytes; no arena, zero-page or hardware-peak saving. Predictions for padding 0–15 are planning evidence only, not actual padded-image measurements. The removed private normal entry's former 131,072 direct-entry cases per application remain historical; no callable substitute is fabricated. Every retained kernel keeps its original domain.

## Independent evidence

`optimization/round265-relocation-size-prototype.json` binds images, original sources, plans, logs, verifier and frozen scripts. The unchanged vendored Peddle executes actual before/after bytes. Every instruction compares complete AXYP/SP, corresponding instruction identity, value-carrying data reads, writes and MMIO events. All 40 owned objects and external RAM compare. Each actual JSR push and RTS return is checked against its own image's real PC; every differing final hardware byte needs matching concrete callsite/serial/byte provenance and its exact raw return payload. The four external caller bytes are separately validated executable test code. No comparison memory feeds execution.

Both actual operand faults (an equal-value wrong read and wrong write) reject despite equal first-cut CPU state. A separate verifier-metadata fault corrupts only after-phase last-producer site identity and rejects at final hardware attribution. This third control is not an opcode fault or timing evidence. Full original typed source/formal observations and independent 162-write board oracles remain. Startup final logs contain 12,576 source cuts and 38,784/37,888 formal bytes per phase; use the final logs, not earlier diagnostics.

## Remaining permission and effort

Runtime indexing is unchecked. A declared extent does not prove a native index bound. Existing main-owned origins can reach encoded instructions before the removed body; relocation changes their operand bytes too. `Game.move_count` also needs an actual data invariant, not a type hint. Good sampled execution cannot replace the universal observer/ownership/root/relocation certificate. No production gate was removed and no source was stripped. Consequently there is **zero new installed size or performance gain** in R265.

The existing `byte_ranges.zig` already supplies native register/cell range analysis. An accidentally started duplicate was removed; its failed diagnostic is retained separately. The actual later-context rejection is lookup isolation: R255's real private recurrence continuation has a cold `jmp pixelOffset`. A future exact continuation certificate must bind its original source projection, generated entry/table, unique caller and native index bound before licensing that edge; generic unknown/interior jumps remain rejected.

Next compare the payoff of symbolic owned-pointer formal propagation in stable code regions against this global relocation proof. Actual later helpers contain 12/30/16 `game` pointer-byte reads in `recordSnapshot`/`applyMove`/`handleKey`. Prove complete callers, original two-byte publications, aliases and lifetime; keep numeric literal consumers separate from symbolic facts. Measure before investing in that proof. Continue prioritizing broader recurrences, software-stack overhead and safe complete-application coverage by dynamic benefit per proof effort. Static/stack division, affine, mixed, original/prior/additive corpus and interface histories remain intact.
