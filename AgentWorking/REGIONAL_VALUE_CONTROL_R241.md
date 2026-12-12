# R241: existing value and control optimizers in complete applications

The regional consumer now shares the ordinary boolean materialization recipe, source-aware pure dead-value proof, and local jump-chain bypass. Whole-source/native admission remains the existing `regional_control.Context`: complete application pointer/address origins, native control entries, private functions, source/native lookup certificate and observer/IRQ/MMIO/public/module/placement restrictions. No source changes, narrowed parameters, new ABI, language feature or optimization flag.

## Final measured effect against installed R240

| Actual complete source |4608 drawBoard calls, summed cycles|Fewer cycles|PRG bytes|Resident working bytes|
|---|---:|---:|---:|---:|
| Original by-value Tic|161282630→159762506|0.942522%|7518→7518|260→260|
| Idiomatic pointer Tic|162231150→160380830|1.140545%|7677→7677|248→248|

All board cases independently verify162 ordered screen/color writes. No renderer regression. Original startup through first GETIN stays41846cycles; idiomatic41829→41826, excluding only external harness JSR cost. Additional deterministic key replay timings are explicitly ROM-stub measurements, not interactive C64 timings. See native report for every case and scope. Spreadsheet35058B is exact. Large application gaps remain; this is a modest reusable increment, not competitor parity.

PRG/loaded RAM, complete source/frame/data extents, entry addresses, arrays, mutable/zero-page/HW budgets stay. Live code becomes padding: original total fixed tail fill382→416B, idiomatic385→465B (34/80B more padding). Some threaded regions individually retain more JMP bytes than the old branch shortener while executing fewer jumps; report the net honest totals. Do not claim34/80B loaded-size savings or silently compact padding. Full renderer HW peak7, full main11 and isolated native kernels3 bytes remain. Original four first-class static/stack pairs and all30 profiles have fresh final normal CLI PRG/assembly/labels/full-normalized-map equality to R240; their accepted7070/2048 timing grids and all earlier regressions are reused explicitly, not counted as fresh timing runs.

## Shared proof and implementation

`boolean_materialization.rewriteProvedRegion` exposes the identical ordinary matcher/emitter behind a separately proved complete-region API. The ordinary whole-image inline-assembly guard remains. Existing LDA0/1 and CMP0 retests use SEC to preserve C=1 and raw result/NZ, without changing X/Y/V/I/D or memory.

The ordinary unread-cycle pass and the regional consumer share `cfg_dead_values.rewriteProvedSourceRegion`. Only existing pure candidates are eligible: literal loads, register copies, carry setup and numeric logical identities. Reverse-order proof uses the currently retained instructions; a deleted overwrite never supplies a later proof. All raw return outputs, calls, unknown notes and source publications remain live. Source-aware liveness removes newly dead materializers and intermediate carry setup. The unchanged later RAM-availability pass can then omit more same-owned-byte reloads. Every source/HW write and physical call remains.

`short_branches.threadProvedRegion` follows local label/JMP-only chains, retaining original labels and JMPs for other/fallthrough entries. JSR never participates. Cycles, scope escapes and source-event notes decline; conditional retargets require full signed-span upper bounds. No arithmetic/flag/memory instruction is bypassed. The existing fallthrough deleter/branch shortener then run, final original controls are re-proved, and exact instruction-width savings become tail fill. All following addresses stay.

The test-only full-pipeline view with new regional consumers disabled equals saved R240 assembly. The actual shared regional result and remaining pipeline equal final normal CLI output. Complete original AST/types/options/arrays/module context and full typed physical formals match. Independent emitted projection retains all source/stack writes, real calls/RTS, arithmetic, nonzero comparisons, non-owned memory and labels/order; literal values/transfers/carry, zero retests/control edges and proved owned reloads can differ. Actual zero-byte call annotations reassemble byte-exact and bind the three relocated internal JSR PCs per application. Native execution checks own PC+2/SP/return payloads, comparing only those bytes by corresponding call roles; all other state stays raw.

## Verification and diagnostic history

Final source-bound normal CLI candidate is `a2e4ab6c3abab9d5fe2088137c8129820cebbcd179c7a3daa377230b3297c3b4`; frozen record and installation determine acceptance. Final full unit/host/74section/corpus/source/module gates and one settled two-app interactive normal-IRQ VICE batch are required.

The exact R238 Peddle verifier is reused, with1,492,518 fresh full-source native pairs across both images: renderer4608,32startup,272key replay and741347typed kernel cases per app. It checks7,104,448 raw source boundaries,21,219,456 complete formal-byte observations,3,558,258 real JSRs and7,116,516 own return payload bytes per phase. All31 original source functions are observed. Word/byte/enum/cursor/Board domains, decimal contexts, independent board oracles, source memory, full hardware page and real own-return effects are covered. No final native timing regression; all positive deltas would be retained.

Early retest-only prototype is preserved: by-value renderer161282630→161021166, idiomatic162231150→162266158 with3560 regressions/max72cycles. It was not promoted. Source-aware value cleanup and jump bypass resolve the aggregate regression; intermediate candidates remain archived. A superseded host batch was explicitly terminated because its CLI path had changed between candidate builds; mixed-version output is diagnostic only. Final accepted tests use the settled compiler. The first branch-target+1 fault probe was equivalent on tested equal-CMP paths because it skipped an already-satisfied SEC; it is retained and not counted as a rejection. Replacement inversion changes the actual predicate and must fail. Lost final carry and wrong boolean-result faults must also fail. Accepted detail files are never fault-run outputs.

## Next work

The reusable source-aware regional analysis is now active in actual applications. Next inspect a bounded loop/address induction consumer using real hot traffic and existing complete origin/call-effect facts, versus stronger general boolean CFG simplification. Avoid a specialized new lookup for one helper when shared control facts can remove the work more broadly. Original array bounds are not native X/Y/dummy-read bounds. Keep all-entry/alias/mode/IRQ/public/module contracts, explicit saved original/prior/additive histories, both static/stack examples and all short-case regressions. Address layout/compaction remains a separate measured size opportunity. Main thread only, no git mutations; goal active.
