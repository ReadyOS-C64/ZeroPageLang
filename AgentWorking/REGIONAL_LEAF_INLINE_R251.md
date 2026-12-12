# R251: reuse existing padding for private application inlining

Saved installed R250 baseline: `41751af4bcff73fa0d06fcaa5379bd16e413a46bfdba44b579156b773d5b36ed`.
Final checked ReleaseSafe candidate: `422350ee890b327388c853192d677039050f865777a0a402b248f4446d66ee73`.
Main thread only; broad optimization goal active. No source rewrite, language/ABI/arena/ZP feature, new flag or git mutation.

## Why this increment

The user's priority assessment favors reusable application coverage, loop/recurrence transformations and stack overhead by measured gain versus implementation/proof effort. The actual renderer has 81 calls each to pixel and glyph helpers per board. Existing whole-image inlining rejects the complete application's inline ASM, and its closed-leaf mode also expects one physical return. Rather than weaken those guards, a new regional consumer reuses the existing exact one-call census and original complete application certificate. The glyph helper's reachable native body fits already-retired caller padding: a bounded assembly experiment showed useful gains without loaded-code growth. This makes an existing optimization technique safely applicable to a real loop, while retaining the original source and callable helper.

Both current apps already have the earlier 52-byte regional pointer recipe in drawCell. The old plan's general statement that by-value drawCell still lacks it was stale; do not repeat that historical R234 gap as current evidence. Other indexed-origin gaps require a fresh concrete failing site, not an old census count.

## Compiler transformation

`single_call_leaf.singleDirectCallLine` shares the existing exact native one-call check with early/late whole-image consumers. The old consumers still require their original full layout/observer/section proof; extracting their census changes no accepted control outputs. `regional_leaf_inline.zig` runs after R250 and uses the unchanged original Program/options plus full native control/origin/index/immutable-lookup/physical-observer certificate from `regional_control`.

An eligible helper is a real private non-root source function, with a unique actual direct JSR from a certified private caller. Its complete native body, including unreachable instructions, must be read-only and ordinary: literal byte immediates, canonical owned absolute RAM reads, register operations and forward local control/RTS. Reject memory writes, numeric/indexed/indirect/unresolved operands, bad forced widths, calls, stack/SP accesses, mode changes, unknown source consumers, loops, external/interior/escaping entries and explicit/public/module/ABI roots. Every original path must reach an RTS. No source types, source bounds, Program options or frame objects are narrowed or projected.

The caller must have no later actual JSR that expansion would relocate. A separate namespace prefixes cloned labels; original statement/helper IDs and all original labels remain. Reachability prunes only native instructions unreachable from the sole helper entry. Each reached RTS becomes a JMP to a common actual inline join, except the final RTS which becomes fallthrough. All other reached operations/operand bytes/control semantics are copied. Expansion must fit at most 256 bytes of existing zero-filled tail padding immediately after the caller's final RTS, outside any executable fallthrough or possible interior entry. The original helper code and complete typed frame remain unchanged. Every branch gets an independent conservative signed-span check, and the original whole-source/native admission is repeated on the complete output.

In each complete original app, one JSR to glyphFilled becomes a **61-byte** reachable clone using **58 bytes of 79-byte** retired drawCell padding. The caller retains 21 padding bytes. All following frames, functions, data, tables and every remaining actual JSR PC stay fixed. No hardware peak or source reservation shrinks.

## Independent physical/source binding

The actual original CLI loader feeds the unchanged full AST/types/arrays/options/module into the shared pre-pass/final pipeline. Pre-pass assembly equals accepted R250 normal CLI output; the shared pass equals final normal CLI output. All original full parameter allocations and frame objects stay.

Separate Python annotations add zero-byte labels to saved original assembly only, reassemble the exact original PRG, and locate each actual instruction and actual code-end before tail padding. A separate NMOS-byte reachable-CFG walk reconstructs the clone without using compiler pass output: actual original AD/A9/C9/29/49/38/18/4C/60/conditional/NOP bytes, exact internal targets and full typed RAM operand addresses. It rebuilds all 61 bytes, relocates every original caller branch/JMP, consumes 58 actual zero bytes, and reconstructs the **entire final PRG byte-exact**. Every other loaded byte is identical. Full normalized maps are equal except added inline-label names; all original labels remain, only caller interior labels after the former call move +58. The original normal helper entry/body remains available and unchanged, including for all wide-domain native kernel controls.

## Measured results against R250

Fresh measurements execute both original complete application sources emitted by the final normal CLI. Peddle renderer cohort is 4,608 cases/app, including every Cell byte, cursor edges and mixed boards.

| Measurement | Original | Idiomatic |
|---|---:|---:|
| Renderer cycles, full cohort | 137,971,182 → 133,408,346 | 138,663,452 → 134,713,742 |
| Fewer renderer cycles | **3.307094%** | **2.848415%** |
| Cycles saved per board, observed range | 729–1,026 | 684–873 |
| Existing 54 legal-game samples, cycles | 1,599,174 → 1,554,300 | 1,610,838 → 1,568,394 |
| Fewer cycles, labeled legal subset | 2.806074% | 2.634901% |
| Startup through first GETIN, cycles/case | 37,286 → 36,557 | 37,335 → 36,534 |
| GETIN-stub key cohort, 272 cases | 29,167,620 → 28,602,539 | 29,196,669 → 28,590,840 |
| Helper/control kernels, 741,347 cases | 62,742,675 → 62,742,675 | 62,836,578 → 62,836,578 |
| PRG bytes | 7,518 → 7,518 | 7,677 → 7,677 |
| Loaded working bytes | 260 → 260 | 248 → 248 |
| Explicit zero tail-fill bytes, entire image | 437 → 379 | 486 → 428 |
| Existing NOP instruction bytes | 85 → 85 | 107 → 107 |

All current measured modes have zero regressions. Different saved-cycle ranges retain real branch-page effects; do not claim a uniform 972-cycle saving. The 54 legal samples are a labeled subset, not new runs or all legal game states. GETIN timing uses an explicit actual key/release ROM stub and is not elapsed real-C64 gameplay. Normal-IRQ/KERNAL interactive VICE supplies separate behavior evidence.

**No PRG/loaded-RAM/mutable-RAM/arena/ZP or hardware-peak saving.** The live clone consumes existing slack; 58 fewer zero-fill bytes are not 58 bytes reclaimed from the PRG. Renderer/startup/keys/kernels additional hardware peaks remain 7/11/16/3. The unchanged pixel helper still determines the renderer peak. Spreadsheet remains an exact 35,058-byte control. Keeping original callable glyph code also leaves a concrete late reachability/loaded-size opportunity; it has not been reclaimed here.

## Actual source, SP and hardware proof

The final pinned-Peddle verifier executes **1,492,518 actual full-source native pairs** across both normal images, observing all 31 source functions. The only selected call is bound to its actual original PC and target; its clone entry and common join are actual assembled native PCs. Source cuts record actual A/X/Y/P/SP and every typed parameter byte read from real RAM. No CPU state, parameter, read value or missing entry snapshot is synthesized or repaired.

For each selected original JSR, the checker records the **actual full pre-call CPU/SP**, validates the real two pushes and PC+2 payload, observes original helper entry/RTS with SP=actual callerSP−2, and validates the actual RTS. At the clone's actual entry/join it observes SP=actual callerSP. Paired pre-call CPU/SP are exact, A/X/Y/P and all full typed parameter bytes are exact at both corresponding cuts, and every other source cut keeps raw SP equality. The +2 relation is derived specifically from this actual elided JSR and a body proven to have no SP operation; no arbitrary register/SP mask is permitted.

Per phase there are 7,104,448 actual physical-or-inline source cuts and 21,219,456 full parameter-byte observations. These counts include actual inline hooks and must not be called physical original-function entries. Physical source cuts are 7,104,448→5,355,172. Actual JSRs are 3,558,258→2,683,620; actual independently validated return payload bytes are 7,116,516→5,367,240. There are **874,638 actual inline entries and joins**, eliminating exactly **1,749,276 actual validated selected-call return-write events**.

Every remaining actual call target/order/SP, actual raw return PC/value, other ordinary/HW write, actual ordered typed-helper read, final ordinary RAM, outer CPU state, board oracle and peak compares. Hardware correspondence removes only the selected original JSR's two independently validated writes from its comparison journal. A comparison-only hardware shadow does **not** supply machine reads. Each final raw hardware-byte difference must have precisely that original last removed-write producer; all retained actual hardware writes/values still compare. Renderer has one raw stale return-byte difference per case, 9,216 total across both cohorts; startup/key/kernel raw hardware differences are zero. No blanket hardware-page exclusion or arbitrary parameter projection is used. The real CPU executes and reads each original hardware byte throughout.

Five complete source public/HW/code/opaque/ZP fallback variants are byte-exact. Three explicit altered-image witnesses reject wrong return C, an added actual formal read and a stray PHA/PLA. Return-C fault has equal final CPU/RAM/calls/writes but mismatched actual source return flags. Read fault has equal CPU/source cuts/pre-calls/remaining calls/writes/HW/final RAM, but unequal actual typed reads. PHA/PLA fault has equal final CPU/source cuts/reads/RAM and even equal final hardware shadow because later writes overwrite it; the strict ordered raw-HW write journal still rejects it. Fault images are never timing evidence or normal compiler output.

## Gates, histories and development diagnostics

Final source-bound checked normal CLI: 237 compiler source files; 12 source deltas versus R250. Four new targeted tests (seven including imports) cover complete apps, final pipeline/shared-pass identity, exact shared call census, frame/source/interface retention, idempotence, no available padding, forward/native controls, later calls, collisions, source consumers, wrong widths, stack/IO/alias/root fallbacks. **1,631/1,631 ReleaseSafe unit/report tests**, full checked host 241 pass/571 compile-fail/9 runtime-fail/109 smoke with all 350 target metrics exact, and 74 section/assembler checks pass. Final host suite is 23.998 seconds; host-mode timing is not target improvement evidence. Full unit execution reports 4G peak RSS and compilation 2G as uncontrolled host observations, not a host-memory improvement.

One settled two-app interactive normal-IRQ/KERNAL VICE batch passes **46 steps**, after the fast checks. All 34 fresh static/stack profile and four original matched ABI/arena example emissions are exact R250 PRG/ASM/labels/full maps. Accepted 7,070 profile/2,048 paired timings and footprints are reused explicitly; zero fresh unchanged-profile timing claims. Original matched additions static/stack remain 1,049/1,023 bytes and 685,056/702,112 cycles; comparisons 637/669 bytes and 254,294/268,504 cycles. All source conventions, capacities, working/high-water/stack/ZP distinctions and short-count/decimal regressions remain. Full 356-input corpus: only two same-size full Tic PRGs change, 354 PRGs/all 350 host timings exact. Original 321-input history stays −6,654 PRG bytes/−124,290 host cycles; 35 additive inputs stay separate. All 117 source archives, 103 module PRGs and 818 sidecars remain exact.

Profitability-only assembly prototypes and an extra original renderer strong-check run are separate from the final normal-CLI matrix. Initial prototype label assertions hardcoded one app's if IDs; corrected to actual caller-code intervals. The independent byte decoder initially omitted the ordinary zero-page STA opcode 85; its actual encoded bytes exposed the missing decoder case. Neither changes production proof or target bytes. Initial full units correctly flagged seven historical tests assuming later passes retained every JSR. Their call-preservation assertions now stop at the shared pre-inlining checkpoint, while the new test asserts shared inline output equals the **actual final pipeline**. All negative tests/production guards remain. Provisional checked CLI `42a1ab94…` and failing logs/manifests remain under `before-test-checkpoint-fix/`; final CLI is freshly rebuilt/source-bound after test changes and final artifacts re-emitted. The initial PHA-fault harness expected final HW disagreement; corrected to retain the stronger observed witness: final HW agrees, ordered write journal fails. Its diagnostic/script remain archived. No production guard or source behavior was relaxed.

## Next work

Continue ranking actual complete-app loop/helper costs, software-stack overhead and loaded-size opportunities against proof effort. Inlining now exposes native helper control inside the caller for reusable value/liveness/loop consumers. The original unreferenced glyph code remains 201 mapped bytes per app; reclaiming it is a separate real symbol-reachability/layout problem, protecting all public/explicit/module/DLL roots and proving all moved origins/return roles. Existing fixed slack and trailing compiler tables are also concrete candidates, with real full-width indexed/dummy-read guards required before relocating them. Do a bounded normal-CLI/Peddle prototype before another broad audit; do not start another census or competitor rerun. No parity claim follows from these application percentages. Main thread only; broad goal active.
