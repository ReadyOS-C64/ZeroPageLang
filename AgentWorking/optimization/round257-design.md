# R257: sink private scratch publication out of positive loops

Checked ReleaseSafe candidate `210aec4a483d86e62235561bdf7f66330eddb24e71a9048c694825296ac29eb1` versus accepted R256 `6c64c7b4…`. A reusable loop pass removes repeated unread compiler value-word stores and publishes the complete final word once at loop exit. Source declarations, full-width formals, real calls, address arithmetic, all volatile stores, raw return CPU and final RAM remain intact. No language feature, flag, arena or ZP policy changes.

## Measured impact

Fresh normal-CLI target images and actual Peddle execution, same original sources/inputs as R256:

| Application /scope | Cases | R256 cycles | R257 cycles | Fewer cycles |
| --- | ---: | ---: | ---: | ---: |
| Original renderer | 4,608 | 103,112,600 | 97,970,072 | 4.9873% |
| Idiomatic renderer | 4,608 | 104,107,928 | 98,965,400 | 4.9396% |
| Original startup | 32 | 984,864 | 949,152 | 3.6261% |
| Idiomatic startup | 32 | 984,416 | 948,704 | 3.6277% |
| Original key/release replays | 272 | 24,117,345 | 23,270,301 | 3.5122% |
| Idiomatic key/release replays | 272 | 24,105,619 | 23,258,575 | 3.5139% |
| Original normal helper kernels | 741,347 | 56,341,651 | 56,341,651 | unchanged |
| Idiomatic normal helper kernels | 741,347 | 56,435,554 | 56,435,554 | unchanged |

Every board saves 1,116 cycles: nine cell loops ×124. The old two word publications per pixel are four byte stores, 16 cycles, repeated nine times; the new six-instruction exit packet costs 20 cycles. Savings are 144−20=124/cell. An initial estimate double-counted word stores; it was corrected from roughly11% to the actual roughly5% before acceptance. All sampled normal cases improve or remain equal. Existing54legal-game cases are an included subset, not an additional benchmark or exhaustive game-state coverage. Cumulative renderer reduction since the accepted R251 result is26.5638% /26.5365%; do not sum percentages or infer elapsed gameplay/competitor parity.

| Resource | Original before →after | Idiomatic before →after |
| --- | ---: | ---: |
| PRG bytes | 7,518 →7,518 | 7,677 →7,677 |
| Loaded bytes excluding header | 7,516 →7,516 | 7,675 →7,675 |
| Mutable working bytes | 262 →262 | 250 →250 |
| Removed staging /added exit code bytes | 24 /16 | 24 /16 |
| Total constant tail fill | 327 →335 | 376 →384 |
| Renderer/startup/key/kernel HW peak | 6/10/16/2, unchanged | 6/10/16/2, unchanged |
| Software arena /new ZP bytes | 0 /0 | 0 /0 |

No loaded-size, allocated-RAM or HW-peak saving this round. Eight executable bytes become eight fill bytes, preserving all subsequent objects. All mapped section descriptors, original function/frame/parameter addresses and every real call PC/target remain exact; internal branch/RTS PCs move within the caller's fixed mapped span. The map includes tail fill in that span, so its code end/size remains fixed rather than reporting the shorter live instruction extent.

Across 97,182 actual cell-loop invocations in the normal matrix, private scratch byte writes drop3,498,552→194,364 (36→2/cell,94.444% fewer). This is one two-byte compiler word's traffic, not all application memory traffic or RAM usage. The new exit packet adds two ordinary source-word reads/cell; all other ordered writes and final actual RAM/HW stay equal.

## Shared implementation and scope proof

`finite_loop_control.zig` factors R255's source-bound counted-loop control proof for both the existing word recurrence and the new consumer. Literal1–255-trip loops need the exact zero initialization, owned disjoint counter/capture, guarded body and INC/JMP latch; initialization dominates entries, internal control stays forward, and the sole backedge is the latch. Consumers still prove memory effects and mandatory work. The new pass additionally requires all entry paths to execute the loop and its guarded exit to lead directly to RTS. Original/new conditional branches must fit NMOS relative encoding, preventing hidden64tass long-branch shrinkage from violating fixed extents. R255's complete old tests and final output correspondence remain verified.

`loop_scratch_sinking.zig` shares the complete original source/native/IRQ/banking/physical-observer and canonical pointer-scratch ownership gates. Forced-byte hints decline globally. Public/module/DLL/configured ABI/stack/ZP/placement/opaque/observer cases retain fallback. Full original source/types/options remain; no enum/member or narrowed-formal assumption is introduced.

The mandatory first source statement produces a full u16 word through a real retained call, immediately followed by actual STA/STX assignment to its original owned word. The body must keep that word stable and X equal to its high byte (or reload the same actual owned high byte). Canonical LDA word /STA compiler-low /STX compiler-high pairs are the only delayed writes. Critical words and all pointer formals must be disjoint. Every other access in the delayed interval must prove separation; source/native-certified indirect writes retain their complete original address recipe. All reachable native callees during that interval must avoid the scratch entirely, with closed calls, full actual indexed/dummy-read bounds, mode/stack/unknown-effect rejection and recursion/budget guards.

The source arithmetic/address alias proof uses the existing D-clear ABI in [docs/abi.md](../docs/abi.md): foreign/bare callers establish binary mode before running source code. No source BCD addressing contract is added. This matters because source-level binary address bounds do not generally enclose arbitrary decimal ADC addresses. The local delayed-store/exit packet does not reassociate arithmetic; the separate full-function decimal tests establish additional machine equivalence for these exact measured images and inputs, not for arbitrary decimal-entered applications. A final review checked this existing contract before promotion; no new mode restriction or flag was introduced.

The important application-proof improvement is scope. The old global protected-origin query correctly rejects indexed accesses in other functions near the final compiler scratch word. Those functions run outside the delayed interval, after its final publication. The new consumer keeps global source/literal/immediate-pointer-origin separation, then checks EVERY actual indexed access and closed callee within the interval. It does not relax the old global query or treat an outside-function store as harmless without restoring the full word first. No arbitrary source note or marker licenses an alias projection.

A forward CFG must-meet computes the minimum number of complete publications on EVERY body path; no path may skip all publications. Positive native control excludes an empty execution. Cost is old minimum8cycles/word publication versus20exit cycles plus one possible page-cross penalty per conditional body branch/iteration. Cheap zero/one-trip work, missing initializations, counter/source/high-register clobbers, reads, partial paths, escapes, hints, malformed address packets and long branches decline. Renamed8-trip and12-trip/four-column sources pass without source mutation or parameter narrowing.

At exit, LDA/STA low, LDA/STA high publishes the actual last source word. LDA #count /CMP #count restores the exact original guard's A/N/Z/C; X/Y/V/D/I/SP remain untouched. There is no decimal reassociation or incoming-mode assumption. Four byte-store pairs statically removed (24B),16B added,8B exact fill appended. The shared source-derived indirect-write certificate accepts omitted staging stores because the direct-base address recipe consumes A/X rather than the staging word; every address input/operation remains mandatory. R255 recurrence stays active after the new pass.

## Verification and fidelity

- Four substantive new tests and three discovery wrappers: seven targeted Debug tests. Full checked ReleaseSafe root1,652 plus isolated runner15 =1,667 Zig units. Three reporting/protocol modules also pass.
- Checked full host241 language pass /571 compile-fail /9 runtime-fail /109 smoke cases,350metric rows exact R256. All74assembler section checks pass.
- 1,492,518 actual complete-source native pairs retain7,104,448 source/call/inline cuts,21,219,456 full formal bytes,2,683,620 real JSRs and5,367,240 own return bytes per phase. All31original functions are exercised. Full RAW flags compare at every actual cut; both phases already have the same R255/R256 algorithms, so there is no borrowed C/V or old bool-A/new-carry projection. Cache writes remain ordered and exact; R254 mask evolution/dummy writes remain independently validated.
- Delayed scratch licensing begins at the actual first loop body and ends after final publication at the actual raw physical return. Each sequential counter/trip, actual prior scratch word, every old8/new2writer PC/opcode/byte order/value against the actual full source word, no-read interval and final word is checked. Before-loop and other scratch writes remain journaled. All other ordered ordinary/HW/IO writes, actual final RAM/outerCPU and raw HW bytes agree. No comparison shadow feeds CPU/source reads.
- 163,840 focused full-function pairs (81,920/app), executing current normal CLI images and real source calls. Perapp256cell bytes ×64physical statuses ×4SPs(0,127,249,253)=65,536, plus4cells ×256indices ×2selection ×2D ×4SP=16,384. Full actual formal slots/CPU/call/inline/writer/IO/RAM checks apply. Every pair saves124cycles, including decimal/invalidBCD paths, with no regression. Per phase combined6,881,280 actual cuts,20,971,520 full formal bytes,1,966,080 real calls /3,932,160 own return bytes; HW peak4 unchanged. Old/new private byte writes5,898,240→327,680.
- Focused direct drawCell has no board argument; decimal color addressing can legitimately write the otherwise unused harness4000page. Only that unrelated board-immutability assertion is inapplicable in this separate checker. ALL actual4000page writes and final bytes still compare. Normal canonical source-board assertions are unchanged. Input slots are set before real harness execution only; no mid-execution register/source substitution.
- An actual retained-helper SEC→CLC fault preserves boolean A but fails the raw physical return flag cut. Wrong publication source-high and an extra private scratch write at an unlicensed PC also reject, using separate adverse journals and a healthy two-case control. Equal current memory values do not license an extra write.
- Independent handwritten removal/publication/fill reconstructs both ENTIRE current PRGs and the earlier prototype images. Non-emitting labels bind all8old/2new actual writer PCs. Every source storage/function entry/real call address/target and every mapped section descriptor stays exact. An early binder assumption that mapped code ends excluded padding was corrected; it now requires exact descriptors and keeps the diagnostic.
- Actual CLI loadProgram snapshots full original functions/types/arrays/options/module BEFORE emission. Shared pre-sinking stage plus unchanged word recurrence equals accepted R256 output; shared sinking plus recurrence equals current final CLI output. Original source stays byte-equal against earlier complete inventories.
- One final two-app normal-IRQ/KERNAL/keyboard VICE batch checks46interactive steps, no degraded steps; Peddle supplies timings. Acceptance uses its terminal manifest.

Normal corpus356sources: two full apps change at equal size,354PRGs/350hostmetrics exact.117source archives/103module PRGs/818sidecars exact. Original321-input history stays−6,662bytes /−124,590hostcycles; additive35 remains separate. All34static/stack profile/pair emissions are fresh and PRG/ASM/labels/full normalized maps exact R256; accepted7,070profile and2,048paired timings/resources transfer by identity, with no new unchanged timing claim. R255's decimal fallback cost stays historical; this pass adds no decimal regression.

Compiler/assembler wall samples are separate in `compile-time.json`, with raw alternating timings and bound binaries. Medians are1.2308→1.3142s /1.4992→1.5977s (about0.08/0.10s extra), with concurrent checks and local noise. They are host costs, not target cycles. The initial global-origin/closed-callee diagnostic declines remain recorded; correct interval scope replaces neither source truth nor actual native-effect checks.

## Technique references and next work

Pinned Oscar64 `443e3232275d43e02928c5f39681ccf4186afeb8` [SingleBlockLoopSinking](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/InterCode.cpp) checks exit/entry structure, effects, uses and operand preservation before moving temporary work to an exit. Pinned Prog8 `f5981a9817b8c855ebb82478cee968001b3aa4cd` [AsmOptimizer.kt](https://github.com/irmen/prog8/blob/f5981a9817b8c855ebb82478cee968001b3aa4cd/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt) warns against deleting symbolic stores that might target IO. Both inspected local source copies are retained under `build/optimization-research/`. This is a target-specific application of those principles, not a claim that either implements this exact word publication or a direct competitor benchmark.

Next broaden source/effect/control facts into multi-argument word/pointer loop-formal hoisting and argument staging, or a substantial private-region optimizer unlock in the spreadsheet application. Measure residual native work before implementation; current V staging, R255 recurrence and R256 spills are already captured. Unreferenced glyph body201B and loaded tail fill remain size opportunities requiring explicit source/public roots and relocation/behavior proof. Avoid another small spill/tail campaign. Goal active, main thread only; no git mutation or source/ABI narrowing.
