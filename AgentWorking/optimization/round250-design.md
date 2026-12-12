# R250: bounded private return-tail duplication

R249 installed baseline: `c5872157877b5fb052ec669e3f26d789b4e2a9b86f06277f4c9035c227acda13`.
Final checked ReleaseSafe candidate: `41751af4bcff73fa0d06fcaa5379bd16e413a46bfdba44b579156b773d5b36ed`.
Goal remains active; main thread only. No source-language/ABI/arena/zero-page feature, source rewrite, flag or git mutation.

This is a modest application cleanup. It does not resolve the remaining large application gaps. Following the user's priority assessment, stop extending this bounded tail whitelist after this increment; next pursue reusable private-helper/loop transformations in complete applications, ranking dynamic gain against implementation and proof cost.

## Transformation and proof

`return_tail.zig` follows a private local absolute JMP through label-only entries and unconditional local JMPs to an RTS. Only literal-byte LDA/LDX/LDY and SEC/CLC may precede the RTS. The entire copied instruction sequence must fit the old JMP's **three encoded bytes**. Remaining bytes are unreachable NOPs after the new RTS. Thirty-two visited nodes bound the query. Memory reads, calls, stack manipulation, conditional control, status-mode operations, oversized immediates/suffixes and intervening reserved source-consumer markers decline. Function entry and every same-address entry alias decline explicitly. Original suffixes, all labels and their addresses stay.

`regional_return_tails.zig` reuses the unchanged R237/R249 complete original source/native/origin/control/immutable-lookup/physical-observer certificate. Every selected region must be a real private source function with exact local controls and ordinary nonobserved code. Public/module/DLL exports, configured stack/arena/ZP paths and unknown ASM/IRQ/physical origins retain their existing fallback. This pass runs after R249 scratch DSE. No source body or metadata is projected to obtain admission. Normal compiler operation uses the full pipeline; the pre-pass checkpoint is internal test/proof support.

Independent validation adds labels to **saved assembly only**, reassembles the exact final PRG and locates all replacements physically. A separate original-byte interpreter whitelists only NMOS opcodes A9/A2/A0/38/18/4C/60, follows each original suffix and reconstructs every replacement. Its reconstruction equals the **entire final PRG**. Every other loaded byte, complete label/address map, normalized full section/storage map, actual JSR PC, source entry, original RTS and typed ABI allocation is identical. Both complete original AST/type/array/options/module inventories are unchanged and bind the saved R249 CLI/pre-pass stage to the actual final normal CLI output. There are 23 selected static sites in the original app and 34 in the idiomatic app; site counts include unreachable original JMPs, and are not claimed as dynamic executions.

## Measurements against R249

All timings below execute actual unchanged full application source emitted by the normal compiler, using pinned Peddle. Renderer cohort: 4,608 cases per app, including all Cell bytes, cursor edges and mixed boards. No source narrowing or parameter/CPU substitution.

| Measurement | Original | Idiomatic |
|---|---:|---:|
| Renderer cycles, cohort total | 138,262,986 → 137,971,182 | 138,955,256 → 138,663,452 |
| Fewer renderer cycles | 0.211050% | 0.209999% |
| Cycles saved per board, observed range | 24–267 | 24–267 |
| Existing 54 legal-game samples, total cycles | 1,605,330 → 1,599,174 | 1,616,994 → 1,610,838 |
| Fewer cycles, labeled legal subset | 0.383473% | 0.380706% |
| Startup through first GETIN, cycles/case | 37,310 → 37,286 | 37,362 → 37,335 |
| Deterministic GETIN-stub key cohort, 272 cases | 29,198,688 → 29,167,620 | 29,230,359 → 29,196,669 |
| Helper/control kernels, 741,347 cases | 62,745,735 → 62,742,675 | 62,840,415 → 62,836,578 |
| PRG bytes | 7,518 → 7,518 | 7,677 → 7,677 |
| Loaded working bytes | 260 → 260 | 248 → 248 |
| Existing explicit tail-fill bytes | 437 → 437 | 486 → 486 |
| NOP instruction bytes, including old 45 | 45 → 85 | 45 → 107 |

All 4,608 renderer cases improve in each app; no regression in any measured mode. The legal subset is part of the original cohort, not extra executions or all legal states. Key timing uses an explicit ROM stub and actual key-up zeros; it is not elapsed real-C64 gameplay timing. Every reservation, arena, source frame, ZP allocation and hardware peak stays: renderer/startup/keys/kernels 7/11/16/3 additional hardware bytes. **No loaded-size or RAM saving**; new unreachable NOP bytes are fixed-width slack, not a saving. Spreadsheet remains exactly 35,058 PRG bytes.

## Behavior verification and provenance

The accepted existing Peddle native checker runs with an **empty selected-RAM set**. Every ordered ordinary write, raw source entry/RTS AXYP/SP, full typed parameter byte, actual call, IO read, final RAM and independent board oracle compares. No private data/formal projection is needed. All actual return payloads are independently checked against their own PC+2 and SP; actual call PCs are identical between images, so their raw bytes are identical too. Every final raw hardware-page byte compares; observed raw hardware differences are zero. Return-role normalization remains inside the unchanged checker, without excusing any relocated call here.

There are **1,492,518 actual native pairs**, covering all 31 source functions. Per phase: 7,104,448 source boundaries, 21,219,456 full typed-parameter bytes, 3,558,258 actual JSRs and 7,116,516 validated return-payload bytes. The checker binary is reused from the accepted R249 pinned-Peddle build; no fresh native-checker build is claimed. The native run occurred once on provisional normal CLI `ca9c59a9…`. A subsequent conservative function-entry-alias guard changes no application or benchmark bytes. Fresh final CLI PRG/ASM/labels/full maps are byte-exact to the executed images, recorded by `final-cli-rebind.json`; the native run is reused by exact image identity, **not rerun or counted twice**. Final original CLI-loader inventories, host runner and unit gates are rerun against final source/CLI. The original provisional source is reconstructed SHA-exact under `before-entry-guard/`.

Final gates: **1,627/1,627 ReleaseSafe unit/report tests**, eight targeted Debug tests, full host 241 language pass/571 compile-fail/9 runtime-fail/109 smoke and all 350 target metrics exact, 74 assembler/section fixtures. The final full host run takes 23.739 seconds; host compilation mode/timing is not target optimization evidence. Unit harness reports 4G execution/2G compilation peak RSS as uncontrolled host observations, not host-memory improvement. One settled two-app normal-IRQ/KERNAL interactive VICE batch passes all **46 steps** (23 per app) after the fast gates; concrete current-image results are in `vice/proof.json`.

Five full-source public/HW/code/opaque/ZP fallback variants remain exact. Native-only wrong-literal and wrong-return-carry faults reject. The carry fault leaves final CPU, all calls, all writes, raw-HW correspondence and final RAM equal, while **actual source RTS flags differ**, proving that return flags were not silently masked. An initial fault targeted an unreachable original post-RTS JMP and correctly had no executed effect; its script/images/logs remain under `adverse-unreachable-trial/`. The corrected fault selects the executed parity-return site following SEC. An early independent binder started before the second inventory completed and failed with a missing-file diagnostic; the saved diagnostic is retained, and the final binder runs only after inventory completion. No production guard was weakened for these harness corrections.

Fresh 34 normal CLI static/stack profile and original matched ABI/arena example emissions are exact to R249 PRG/ASM/labels/full maps. Their accepted 7,070 profile and 2,048 paired-case timings/footprints, including all historical regressions, are reused explicitly; **zero fresh unchanged-profile timing claims**. The four original paired examples remain static/stack 1,049/1,023 bytes and 685,056/702,112 cycles for affine additions, and 637/669 bytes and 254,294/268,504 cycles for mixed comparisons. Full 356-input corpus: two full apps change at fixed size; 354 other PRGs/all 350 host timings exact. Original 321-input saved history stays −6,654 PRG bytes/−124,290 host cycles; 35 additive inputs remain separate. All 117 source archives, 103 module PRGs and 818 sidecars remain exact.

## Next step

The largest remaining measured repeated costs are private pixel/glyph helper bodies/call packets inside renderer loops, and the by-value application's blocked address recipes. Prefer reusing the existing inliner in source/native-proved private application regions, or broader loop/address strength reduction, after a bounded Peddle experiment estimates savings. Preserve each real source frame/formal and public interface; any inlining needs explicit actual entry/return correspondence, caller-live register/flag proof, physical origins, final private data and hardware-return/peak accounting. Do not substitute fabricated callee observations for removed calls. Broaden stack/recurrence work when its real application dynamic cost justifies it. Reclaiming fixed slack is a separate layout/observer problem; don't label it size optimization until loaded bytes actually fall. The small gain here justifies a small reusable pass, not another long tail-specific optimization campaign or a competitor-parity claim.
