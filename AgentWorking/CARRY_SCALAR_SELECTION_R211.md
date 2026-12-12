# R211 — high-byte operand selection, late scalar storage and carry fusion

Status: verified R211 compiler `45a186ea…`, against R210 `8c5819fb…`. [Frozen record](optimization/round211-carry-scalar-selection.json) retains 7,243 checked hashes, 98 unchanged source archives and 369 exact fresh prototype/production emission bindings. The active optimization goal continues in the main thread.

This bundle follows Oscar64's target-register/liveness lessons and Prog8's operand-shuffle approach. It extends the existing independently guarded passes rather than introducing a source feature or compiler flag. Source memory regions, calling conventions, pointer types and zero-page policy remain first-class artifacts. Public/configured/module/placed interfaces keep their roots and storage.

## Measured original-profile results

Each row uses the same original input source as R210 and its complete runtime-input protocol. Cycles are the sum of 225 benchmark calls; zero-trip cases are included. Working RAM is the linker-owned resident working subset of the loaded image, not additional RAM to add to PRG size.

| Profile | PRG bytes before → after | Protocol cycles before → after | Speed improvement | Working RAM before → after |
|---|---:|---:|---:|---:|
| Primary static leaf | 193 → 189 | 797,345 → 733,025 | 8.07% | 13 → 13 |
| Default-entry static leaf | 194 → 181 | 965,265 → 815,185 | 15.55% | 15 → 13 |
| Default-entry static nested | 287 → 255 | 2,306,605 → 1,921,261 | 16.71% | 23 → 19 |
| Static addition | 218 → 206 | 889,405 → 739,325 | 16.87% | 16 → 14 |
| Static masked expression | 235 → 227 | 1,103,805 → 1,018,045 | 7.77% | 18 → 16 |

All 24 profiles remain in the analysis, including every original static/stack pair, default-entry control, expression/masked/XOR pair and byte-call pair. The other 19 images, assembly, labels and normalized maps are exact controls, so their previous timings transfer by image identity. The record retains all working/loaded RAM, timed/lifecycle ZP, software-stack written/reserved and hardware-stack measurements. No ZP or stack reservation changes are claimed. Profiles have differing ABI contracts; default-entry rows do not replace the explicitly protected entries.

The five profile reductions total 69 bytes across five distinct images, not a 69-byte saving in one application. The independent host corpus has one additional changed program: odd constant multiplication saves two bytes and 16 cycles (14 instruction cycles plus two indexed-page cycles from relocation). Original/pre-optimization and prior-round baselines are retained.

## Rules and component measurements

A selects an operand already held in X: `LDA left+1; ADC/AND/ORA/EOR right+1` becomes `TXA; op left+1`. Both operands must resolve to complete ordinary owned words and the available-byte analysis must prove X still holds the exact RHS high byte. It preserves full source widths, X, Y, flags and carry behavior; unknown writes, modes, source consumers and control boundaries stop the fact. A alone saves two bytes in the default leaf and four bytes in default nested.

B removes complete unread scalar-local assignments after operand selection. Original explicit scalar type, local identity and mutability remain authoritative. Every word assignment must be an adjacent actual STA/STX pair; every byte and every reference is audited. Mutable locals can have multiple complete assignments. Canonical allocation, logical owner, source purity, whole-image/numeric alias bounds and metadata dependencies must all close. RAM-backed source carriers and readonly alias roots retain storage. A retained real body additionally needs a unique private call/entry, terminal body/predecessor and no external use of an interior label. Every actual assignment remains a complete A/X value publication; producers stay intact. Existing parameter/public ABI allocations are unaffected.

The initial immutable-only B measured eight-byte/two-working-byte savings in default leaf, default nested, addition and masked expression. Extending it to the retained mutable nested helper removes three more store pairs and its two-byte cell: another 20 PRG bytes, two working bytes and 256,896 protocol cycles versus the immutable-only bundle. All three changing values are observed from actual registers and checked against the old actual stores.

C fuses zero-high widening with a private high-constant add. Low ADC still executes and retains its ordinary RAM reads. Its actual carry is the original argument's full high byte, 0 or 1. `LDA #K; ADC #0` computes the final high byte while the low byte remains in Y. An internal parameter publication uses `register=c`, meaning the actual carry bit as one complete high byte of the original u16; this does not narrow the source parameter. Only the exact zero-high producer and closed pure inline packet qualify. The source-consumer analysis recognizes carry as a dependency in this restricted position and fails closed elsewhere. C runs after readonly-argument producer cleanup so it cannot destroy that pass's killing-load proof. It saves four bytes/six cycles per iteration in primary leaf/addition and three bytes/four cycles in default leaf.

Staged A, A+B, A+B+C and the final mutable extension were separately compiled/timed against frozen R210. Their artifacts and logs remain under `build/opt-after/round211/`; the initial B implementation is separately archived in `b0/`.

## Verification and limits

- 32,309,248 fresh paired Peddle backend executions over 29 separately emitted/assembled kernels. Four commutative operations and three carry policies, multiple mutable assignments, both zero-high recipes and eight high constants are covered. Every input-byte pair is crossed with 16 C/D/I/V combinations, including invalid BCD; an additional full-status permutation supplements this. Remaining registers are derived and four SP contexts rotate. This is not an all-register/status/SP Cartesian theorem.
- 348,160 fresh complete-source pairs: five actual programs, all 65,536 seeds at count one plus 16 edge seeds at every byte count. Original loaded AST/types/mutability, private roots/effects, canonical allocations and whole-emission edits are independently certified. Complete actual register/flag/RAM values, retained source identities and integer oracles agree. Raw CPU matches at group entry/exit, every outside original instruction and physical/public/root/other logical boundaries. Only certified pure internal carry-entry registers may differ; actual full source arguments still match. Only certified cross-X operand reads are grouped by source role; all other memory/hardware journals remain ordered and exact.
- 26 independent certificate rejection cases and 11 runtime adverse controls cover incorrect identities, byte roles, carriers, stale X, public roots and extra real PHA/PLA with identical final CPU. The latter is rejected by actual hardware events. Peddle's historical PLA callback coverage limitation remains disclosed; no blanket memory-event relaxation is introduced.
- Full compiler/report/protocol gates: 1,439 Zig tests, 14 report tests, four protocol tests; two pipeline regressions are red before/green after. Section verification covers 74 fixtures. Host suite covers 230 language passes, 571 compile failures, nine runtime failures and 109 smoke cases.
- Compact normal-IRQ VICE batch: 35 independent oracle cases/fourteen steps, five changed static source families and real leaf/nested stack counterparts, including counts zero and 255. Generated-main harness sizes are separate from original benchmark sizes and are correctness evidence rather than an ABI-matched timing comparison.

The source grids use D-clear language execution; arbitrary backend status/invalid-BCD coverage is separate. Closed private intermediate values are not promoted to a public ABI. No comparison to a competitor is refreshed for this individual bundle; pinned Oscar64/Prog8 context and their differing ABI/ZP budgets remain in the earlier comparison record.

The next target is a broader measured loop/recurrence transformation and stack-call work, selected from emitted code across varied fixtures. Module pruning must retain public/DLL entry roots and everything reachable from them. Historical module byte equality is a control for this round, not a permanent ban on optimizing module bodies.

## Complete static/stack analysis matrix

Every row below uses its own frozen R210 source and protocol. Variants and protected-entry/default-entry policies remain separate. Different calling conventions may have different intrinsic ABI costs.

| Profile | Workload | Calls | PRG bytes before → after | Protocol cycles before → after | Working bytes before → after |
|---|---|---:|---:|---:|---:|
| zeropage-static | branch | 257 | 278 → 278 | 1,330,545 → 1,330,545 | 18 → 18 |
| zeropage-static | leaf | 225 | 193 → 189 | 797,345 → 733,025 | 13 → 13 |
| zeropage-static | nested | 225 | 239 → 239 | 1,475,293 → 1,475,293 | 15 → 15 |
| zeropage-stack | branch | 257 | 310 → 310 | 1,543,400 → 1,543,400 | 16 → 16 |
| zeropage-stack | leaf | 225 | 253 → 253 | 1,459,815 → 1,459,815 | 13 → 13 |
| zeropage-stack | nested | 225 | 365 → 365 | 3,108,151 → 3,108,151 | 13 → 13 |
| zeropage-default-static | branch | 257 | 252 → 252 | 1,322,835 → 1,322,835 | 18 → 18 |
| zeropage-default-static | leaf | 225 | 194 → 181 | 965,265 → 815,185 | 15 → 13 |
| zeropage-default-static | nested | 225 | 287 → 255 | 2,306,605 → 1,921,261 | 23 → 19 |
| zeropage-default-stack | branch | 257 | 310 → 310 | 1,543,400 → 1,543,400 | 16 → 16 |
| zeropage-default-stack | leaf | 225 | 253 → 253 | 1,459,815 → 1,459,815 | 13 → 13 |
| zeropage-default-stack | nested | 225 | 365 → 365 | 3,108,151 → 3,108,151 | 13 → 13 |
| zeropage-expression-static | leaf | 225 | 190 → 190 | 754,465 → 754,465 | 13 → 13 |
| zeropage-expression-stack | leaf | 225 | 249 → 249 | 1,363,335 → 1,363,335 | 13 → 13 |
| zeropage-xor-static | xor | 225 | 258 → 258 | 1,487,277 → 1,487,277 | 20 → 20 |
| zeropage-xor-stack | xor | 225 | 369 → 369 | 2,596,038 → 2,596,038 | 20 → 20 |
| zeropage-xor-direct-static | xor | 225 | 227 → 227 | 1,057,248 → 1,057,248 | 16 → 16 |
| zeropage-xor-addition-static | leaf | 225 | 218 → 206 | 889,405 → 739,325 | 16 → 14 |
| zeropage-masked-static | leaf | 225 | 235 → 227 | 1,103,805 → 1,018,045 | 18 → 16 |
| zeropage-masked-stack | leaf | 225 | 291 → 291 | 1,543,855 → 1,543,855 | 18 → 18 |
| zeropage-byte-static | byte_branch | 257 | 244 → 244 | 1,160,352 → 1,160,352 | 17 → 17 |
| zeropage-byte-stack | byte_branch | 257 | 267 → 267 | 1,476,812 → 1,476,812 | 15 → 15 |
| zeropage-byte-static | byte_nested | 257 | 244 → 244 | 1,269,966 → 1,269,966 | 18 → 18 |
| zeropage-byte-stack | byte_nested | 257 | 355 → 355 | 2,801,693 → 2,801,693 | 15 → 15 |

All 1,125 changed production calls are freshly timed; 4,531 unchanged after timings and all 5,656 before timings transfer through exact saved images. The full record retains per-row loaded/working storage, source policy, hardware peaks, timed/lifecycle ZP sets and software-stack written/reserved bytes. Original 321-program history since R137 is now 6,127 PRG bytes and 105,128 protocol cycles smaller across those separate images. The 24-profile calling matrix has its own history and is not folded into that corpus total.
