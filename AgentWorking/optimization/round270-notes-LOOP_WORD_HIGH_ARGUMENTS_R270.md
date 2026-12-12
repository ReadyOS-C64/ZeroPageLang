# R270: invariant high-component publication in complete application loops

Baseline: installed R269 `604234566426681aca44d01f1e5f66a7d58c314549332fc98e7fb41fe45416d7`. Installed checked compiler: `c78ca0ed929b89e9e9635453b0623439dc210db1477af67987df86639b71d1a9`. Goal active; main thread only, no agents/git mutation/new flags/features. This captures the measured repeated word-high packet, with the original source and input domains intact.

## Actual target results

| Unchanged original domain | Cases/application | Before cycles | After cycles | Reduction |
|---|---:|---:|---:|---:|
| Original complete renderer | 4,608 | 86,316,440 | 83,662,232 | 2,654,208 / 3.074974% |
| Idiomatic complete renderer | 4,608 | 86,938,520 | 84,284,312 | 2,654,208 / 3.052971% |
| Original startup | 32 | 868,224 | 849,792 | 18,432 |
| Idiomatic startup | 32 | 865,184 | 846,752 | 18,432 |
| Original keyboard/scenario suite | 272 | 21,350,790 | 20,913,606 | 437,184 |
| Idiomatic keyboard/scenario suite | 272 | 21,277,585 | 20,840,401 | 437,184 |
| Original direct drawCell | 81,920 | 178,607,816 | 173,364,936 | 5,242,880 |
| Idiomatic direct drawCell | 81,920 | 178,935,496 | 173,692,616 | 5,242,880 |

Both 741,347-case original kernel domains remain exact in timing (56,341,651 and 56,435,554 cycles/application). No regression occurs in the entire1,656,358-pair current native matrix. Timings exclude the real external caller as in prior rounds. The renderer's gross2,985,984-cycle high packet budget becomes a2,654,208-cycle net saving: each drawCell publishes once instead of nine times, saving64cycles; 41,472drawCell calls yield the measured reduction. Do not add the gross budget to the net gain.

PRGs remain7,518/7,677B. Resident working memory remains262/250B. Software arenas, zero-page policy/allocation, hardware-stack peaks, function entries, all JSR PCs/targets and every static data/lookup address stay fixed. The existing compiler argument word is still allocated and retains its final full value. No allocated-memory or loaded-size saving is claimed. The change removes eight repeated high reads/writes per nine-trip call, not a parameter byte or frame. Source APIs/ABIs remain intact. Spreadsheet35,058B is exact, with no new performance claim.

All34original static/stack profiles, four additional division/guard controls, and their saved timings/resources remain by exact current native identity. This retains the R268 static/stack word-return gains. R268's stack-XOR225cases2,161,882cycles/360B and stack-parameter division5,879cases42,548,723cycles/558B remain; the common division engine is static. No new gain is attributed to those controls. Both paired ABI families remain in the analysis; prior2,048paired case executions are not relabeled as distinct inputs.

## Implementation and proof

`loop_word_high_arguments.zig` shares the existing complete original source/native recurrence certificate before `loop_word_recurrence` emits its private entry/cold continuation. The actual full-u16 source argument's high LDX/STX moves to the dominating positive-loop initializer. No generic regional/source-call/lookup gate changes. R269's exact producer replay still certifies the actual resulting generated entry and cold JMP; no JMP is called an ordinary source JSR and no fake Program function is introduced.

The proof binds the original complete word, separate actual source/target storage, ordinary RAM >=0200, canonical absolute operands, caller/compiler ownership, all early reads/escapes/aliases, source and target stability through transitive callees and all source-derived indirect writes. Full low-byte publications, helper formals, source bodies/frames and real calls remain. The first call is mandatory, before any backward edge. Source-value carrier notes participate in X/NZ liveness. Unknown/public/image/hardware/module/ABI/placement cases keep fallback.

The actual original callee must kill incoming X/NZ before any native/source observation on every path. All removed-load X/NZ outputs and the longer early-X lifetime must be dead before that real call entry. The finite-loop proof establishes zero<count, so a first-entry-only liveness projection removes the impossible initial guard exit; it changes no emitted guard and proves nothing about a later traversal. The call is reached before any backedge. All source notes and real native effects remain in the query.

Both ordinary absolute accesses cost exactly8cycles. The conservative model charges the maximum one-cycle alignment penalty only for branches whose opcode or target moves between initializer and old publication. Initial eight-trip testing exposed an overbroad model that charged unchanged later predicate branches. Refining the affected span preserves the eight-trip case without changing its domain or source. Independently prove complete old/new caller branch ranges and equal maxBytes/ownership/control, preventing assembler long-branch expansion from changing physical extent. A130NOP branch-range counterexample retains fallback.

The same six bytes move within the caller. Actual final CLI re-emission matches measured PRG/ASM/labels/full normalized maps after cost/layout refinements; first measurement compiler hashes are retained separately. All actual JSRs, entries, data and remaining tables are independently checked at exact addresses.

## Behavior evidence

Four substantive tests cover both actual complete sources, a renamed eight-trip source, early read/write/register/source-carrier/alias faults, public/code/hardware observers, empty/single-trip fallback and long branches. Full original source serialization and complete high publications stay. Seven filtered Debug entries and all1,700checked root tests pass.

The current Peddle matrix retains every prior domain:32startup,272keyboard/scenario,741,347kernels,81,920direct drawCell and4,608renderer cases per application. Renderer includes all256uniform board bytes over12cursors and six patterns over all256cursors. Direct drawCell retains full-byte cell/index cases, both selections, all64status combinations (including D set), and hardware SP0/127/249/253 coverage. Kernel inputs retain full word bases, all selectors/status supplements, all131,072normal glyph-entry cases, cursor/key and board histories. Arithmetic/address source ABI remains D clear; supplemental D-set matrices are retained rather than redefining that ABI.

Fresh actual frontend snapshots retain all31functions and bodies/types/options in each application. Production retained emitter facts bind full scalar/pointer/aggregate parameter storage,86/72declared parameter bytes and120/121roots. Their assembly is exactly the normal CLI assembly. The old generic frame-plan diagnostic did not support these static aggregate expressions; no source was trimmed or type guessed to work around that. Actual emission inventory is the authoritative replacement.

Independent assembly adds labels only and is byte exact to normal images. The checker validates each actual moved LDX/STX opcode/address/value, complete expected raw CPU change, original parameter/source cuts, all retained ordered reads/writes/MMIO, real own-PC JSR/RTS, final objects/external RAM and all256raw hardware bytes. Only the certified packet runs asynchronously. Scoped pending X/NZ cannot be consumed; it resolves only at actual common overwrites. Pending calls bind the real generated entry. No global flag/register masks, state repair or comparison shadow drives a CPU read.

The checker separately rejects early target reads/writes before the original first publication even if raw values/CPU happen to match. A valid independently assembled pair adds a real equal-value read and consumes matching tail fill: rawCPU matches, the strict guard rejects, and disabling only that guard lets the complete case pass. This control is not performance evidence. Six actual opcode/operand mutants reject. A separate final last-writer metadata fault rejects even with identical rawCPU and hardware bytes; it is not an opcode fault. Every surviving return producer must match its own actual PC+2, site/serial/byte.

Fresh full checked host tests pass241language/571compile-fail/9runtime-fail/109smoke with all350metric rows exact. The corpus keeps356inputs:354PRG/ASM/labels/full maps exact and two changed measured Tic applications with unchanged byte sizes. All103module PRGs,818sidecars and117source archives remain exact. Original321cumulative loaded-byte/host-cycle history remains−6,682B/−126,442cycles; additive35remain separate. The corpus reporter was corrected to treat the two applications among its six no-timing extras as changed images rather than expecting all356unchanged; the already-completed host run and artifacts were retained, not reclassified as a failure.

All74section-marker checks pass. The settled normal-IRQ interactive VICE batch passes46steps across both actual changed normal application images.41fresh installed CLI emissions match final measured PRG/ASM/labels/full normalized maps. Installation/source/artifact hashes are frozen in the round manifest. Prior unchanged benchmark VICE/comparison history stays distinct from fresh application steps. R265's201Bcompaction remains unaccepted.

Five alternating real CLI+assembler medians: Spreadsheet1.070→1.108s, original Tic1.502→1.526s, idiomatic1.776→1.783s. Concurrent verification makes host scheduling noisy; no host speed gain is claimed. Target cycle reductions are deterministic Peddle clocks.

## Next priority

Measure the current renderer after this pass. The remaining generated word-entry call/return and repeated decimal check are substantial. Evaluate private-entry inlining and loop unswitching using the original D-invariance/counter/source/native proof and available fixed padding. Preserve all normal direct helper/source entries and every original D/status/SP case. Charge any cold-path or alignment cost, and prove real old-only hardware pushes/returns and all final raw bytes; do not use fake after entries or blanket flag masks. Inspect actual caller padding/branch capacity first. Reuse R269's certificate for real entry/continuation bounds; keep public/module/ABI and physical byte/address observers unchanged. Broader recurrence/address-loop coverage and software-stack costs remain strategic priorities, with size compaction requiring its own unresolved R265 observation proof.

Fresh installed post-R270 profiles confirm remaining setup331,776cycles,373,248word-entry calls,4,478,976gross call/return cycles and3,732,480D-guard cycles per original renderer domain. Caller tail fill is55B. An exact entry copy with two RTS→JMP and cold JMP→JSR would occupy57B versus its3Bcall:54Bnet, hypothetically leaving1Bfill. This is capacity/cost arithmetic only, not admission or an implemented gain. Nominal binary saving9cycles/call and D-set3cycles/call must be charged for alignment and verified over the whole original matrix, with strict actual source/HW/entry/byte-observer proof. Keep the original direct normal helper and existing private entry unless separately licensed to change them.
