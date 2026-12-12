# ZeroPage private scalar locals and counted-loop cells

Design/census only, 2026-11-10. No production code, source grammar, compiler flag, map schema or allocation behavior changed. This extends the already accepted [private parameter strategy](ZERO_PAGE_PRIVATE_SCALARS.md) after plan/requirements review and update. Use the existing `.zero_page.allocation = .scalars`; keep `.off`, `.scratch`, default source behavior, explicit ranges/reservations and protected-service rules unchanged.

## Current evidence: this is materially larger than tail-call cleanup

Checkpoint: frozen R30 compiler `209eb8883c852e44140c566b81a5d20d48383b13095f29c8f032d0270e7d52ed`. The accepted [288-source actual-stage manifest](../build/x-trace-agent/round30/corpus-manifest.json) supplies actual final pre-ZeroPage buffers and full-PRG-identity provenance. A private coherent R30 source copy calls the **real CLI import loader**, the existing owner/call graph, actual emitter local type resolution, and the real `storage_model.Model` on those pre-allocation buffers. No second implementation of source type inference was invented.

The broad census identifies 380 typed private local/capture/counter cells, 580 bytes and 1,766 direct static references across 47 source variants after the listed per-cell filters. A separately labeled main-entry-local tier raises this to 875 cells/1,302 bytes/4,432 references across 124 variants. These are **candidate ceilings**, not a production-ready allowlist: whole-image alias/source-domain rules below remain required. The private emitter probe declines 44 module/sidecar-dependent inputs without supplied runtime dependency sidecars; none contributes an eligible candidate. All 288 programs still receive imported typed-owner and actual storage-model reports. No unsupported/partially emitted module is counted as success.

For all three current core policies, there are **38 independent typed private cells totaling 53 bytes, with 112 direct static memory references**. Two aggregate roots (`main.game`, `findWinningMove.trial`) are excluded; flattened scalar fields are not admitted merely because they look like `.byte 0`.

| Core candidate kind | Cells | Bytes | Actual direct absolute accesses |
|---|---:|---:|---:|
| Ordinary named scalar locals | 24 | 25 | 20,983 |
| Compiler-hidden counted-loop index cells | 7 | 14 | 10,538 |
| Source range-item captures | 7 | 14 | 9,906 |
| Total | **38** | **53** | **41,427** |

The scalar types are fourteen `usize`, twelve `bool`, six `u8`, five actual byte enums, and one `u16`. Every hidden counter remains its current full two-byte storage object, even when current range lowering uses only its low byte. No width reduction, lifetime overlay or shared address allocation is proposed here.

[Candidate census and actual canonical-frame facts](../build/zp-locals-agent/census.json), [summary](../build/zp-locals-agent/census-summary.log), [typed-emitter report](../build/zp-locals-agent/typed-census.log), and [actual storage-model report](../build/zp-locals-agent/model-census.log) retain individual reasons, source kinds, widths, offsets, unique definitions, references and lexical-loop weights.

## Measured accesses and projected benefit

Peddle executed the **unmodified** frozen default/scalar/scratch core images from `zeropage_entry` through the final main/wrapper RTS. The existing QA dispatcher validated **43 hooks for each policy**, endpoint CPU state, live caller/application canaries and applicable BASIC restoration. Before each ordinary instruction, the trace counted real direct absolute NMOS memory instructions whose effective address belongs to a typed candidate byte. It did not equate lexical loop weights with execution frequency.

All three runs execute exactly 41,427 candidate accesses. For the direct absolute-to-ZeroPage NMOS forms being counted, each eligible access is one byte smaller and one CPU cycle faster. This is a local cost projection; no locals-enabled compiler or after PRG exists yet. R30 scalar core body time in this dispatcher is 542,555 cycles. Its projected incremental local saving, including measured lifecycle cost below, is **39,201 cycles, about 7.23%**. Dispatcher cycle totals exclude value-hook calls and are not replacements for the durable host-runner benchmark totals. The default image has no allocation policy and must remain unchanged; its matching access count illustrates source opportunity, not permission to enable allocation implicitly.

| Hot core cell | Width | Direct static references | Actual accesses / projected body cycles saved |
|---|---:|---:|---:|
| `findWinningMove_j` | 2 | 4 | 4,536 |
| `winner_a_cell` | 1 | 5 | 3,971 |
| `winner_for_1_index` | 2 | 4 | 3,426 |
| `winner_a`, `winner_b`, `winner_c` | 1 each | 2 each | 2,890 each |
| `findWinningMove_for_5_index` | 2 | 4 | 2,646 |
| `maskFor_for_0_index` | 2 | 4 | 2,520 |
| `winner_b_cell` | 1 | 2 | 2,342 |

Some captures currently receive writes with no surviving reads. Those writes are still real executed instructions and relocation alone preserves them. A future source-local dead-store pass could remove them altogether; do not bundle that separate semantic change into this allocation estimate.

[Validated dynamic traces](../build/zp-locals-agent/dynamic-core.json) contain all per-cell opcode counts and current parameter/scratch traffic. Entry profiles are D-clear. Address-mode substitution should preserve binary/decimal numerical semantics, but implementation still needs independent D=0/D=1 boundary matrices and CPU/source-state parity.

## Actual lifecycle size and speed cost, using the current generator

The existing generator **already emits X loops** for contiguous snapshot/restore spans longer than two bytes and initialized spans of at least five. No new lifecycle optimization is necessary for this core extension.

The current scalar core borrows 42 low bytes for parameters/scratch and four fixed pointer bytes at `$FB..$FE`. The new candidate set would borrow 95 low bytes in total, leaving 47 of the 142-byte KERNAL-profile low pool free. All current parameters and scratch still fit; none needs eviction. Fixed pointers remain outside this low pool. Total ownership would be 99 bytes, while only the 95 actually borrowed low bytes are restored under the existing hosted policy.

A private cost probe invoked **unchanged R30 `emitLifecycle`** with exact proposed policy claim masks, assembled its output, and executed both entry and leave routines in Peddle with D=0 and D=1. Every case checks A/X/Y/P/SP, live caller stack, every ZeroPage byte, initialized cells and restoration behavior. Counts include each routine's final RTS; fixed caller bridge instructions are unchanged and cancel in the delta. Code was assembled at `$4000`, so real-image placement/page-crossing effects remain to be measured.

| Existing-generator mask | Code bytes | Snapshot bytes | Entry + leave cycles |
|---|---:|---:|---:|
| KERNAL: contiguous 42 claimed low bytes | 61 | 42 | 1,853 |
| KERNAL: contiguous 95 claimed low bytes | 61 | 95 | 4,079 |
| KERNAL: 42 claimed, reserve `$20` and `$A5` | 94 | 42 | 1,856 |
| KERNAL: 95 claimed, same reserves | 94 | 95 | 4,082 |
| Bare, restore enabled: 95 claimed low bytes | 61 | 95 | 4,079 |
| Bare, restore disabled: 42 initialized bytes | 37 | 0 | 549 |
| Bare, restore disabled: 95 initialized bytes | 37 | 0 | 1,132 |

Thus the contiguous scalar projection adds **2,226** lifecycle cycles, leaving 41,427 − 2,226 = **39,201** projected net cycles saved. The fragmented reserve example has the same incremental cost, without restoring across the reserved hole. The probe deliberately mutates both `$20` and `$A5` after entry and verifies those application mutations survive leave. Never snapshot a span hull, all 142 bytes or another application's reservations to simplify code generation.

The extra 53 snapshot bytes are balanced by removal of the same **53 ordinary initialized source-data bytes** when those cells become ZeroPage aliases. Lifecycle instruction bodies stay the same size for the 42→95 contiguous masks. The local code projection is therefore approximately **112 bytes smaller overall**, before branch/layout effects, rather than a 53-byte snapshot penalty. Bare `.restore_basic = false` has no snapshot growth: the analogous projection is approximately **165 bytes smaller** and 41,427 − 583 = **40,844** net cycles saved. Bare requires the existing application interrupt/entry ownership contract; this is not a recommendation to change a hosted source to bare.

Compatibility/basic profiles retain their existing protected pools; fixed pointer claims consume the small `$FB..$FE` default pool, so ordinary automatic locals spill. Existing default/no-policy source remains unchanged. Explicit ranges, reservations, fixed stack pairs and arena policy continue to determine capacity; no range is widened automatically.

[Exact lifecycle assembly/Peddle evidence](../build/zp-locals-agent/lifecycle-costs.json) records code/data sizes, command hashes, masks and D0/D1 checks. [Probe source](../build/zp-locals-agent/src/lifecycle_cost.zig) and [runner](../build/zp-locals-agent/lifecycle.py) are private research only.

## Ownership: locals and parameters have different public boundaries

Parameters are externally initialized ABI cells, so the existing entry/export/ABI-root parameter exclusions remain unchanged. A local is not automatically an ABI root because its owning function is exported: the ABI explicitly excludes undocumented static storage labels. Nevertheless, an exported native entry can be called outside the active application lifecycle, and user interrupt/reentrant callers may exist outside the retained source graph. **Initially exclude locals of ordinary exported/configured ABI roots**, module exports and placed functions until their active-lifecycle/reentrancy contract is explicit.

`main` can be a separately approved second tier: source code enters through the configured `zeropage_entry`, which owns snapshot/init/leave. Its genuinely private scalar locals and compiler-generated loop cells do not become public parameters. This would address the original main-heavy AoS/SoA workloads without altering them. Do not infer that every exported function shares this entry guarantee, and do not silently treat direct native `main` entry as the supported hosted executable entry.

The nine current Oscar reference bodies illustrate why a later main tier matters:

| Default reference source | Private candidate cells/bytes | Including separately approved main locals/counters |
|---|---:|---:|
| Active index chain | 5 / 7 | 8 / 12 |
| Bounded reduction | 7 / 14 | 10 / 19 |
| Bounded relations | 4 / 8 | 7 / 14 |
| Odd constant multiply | 0 / 0 | 3 / 6 |
| Page-cross copy | 1 / 2 | 7 / 12 |
| Records AoS | 0 / 0 | 5 / 10 |
| Records SoA | 0 / 0 | 5 / 10 |
| Short scalar calls | 0 / 0 | 0 / 0 |
| Wide-index rebasing | 3 / 6 | 7 / 11 |

These figures count typed, directly referenced cells after listed filters. They are not compiler wins, a proof of every possible native alias, or permission to move aggregate elements. The unchanged policy variants have matching source opportunities.

## Required typed and machine proof

1. Derive identities from actual retained AST declarations and existing type resolution. Accept independent `bool/u8/i8/u16/i16/usize/enum(u8)` locals and typed range/item/index captures. Initially defer pointer locals, optionals, aggregates, flattened fields, return storage and optional/union payload bindings. Treat hidden loop counters as a distinct source origin with their actual generated `for_stmt.id`, full two-byte width and function owner; never regex-enroll arbitrary `function_for_N_index` data.
2. Emit byte-neutral provenance alongside ordinary typed slot emission, or share the emitter's real resolver. `frame_layout.planFunction` is a software-stack planner and rejects valid static aggregates/calls; it is **not** a substitute static-local type service. The private instrumentation here reports real `localDeclType` and `forItemType` results without changing generated assembly.
3. Reuse retained owner/call-graph analysis, with separate local policy. Decline module/loader ownership, all placements, configured software-stack images initially, recursive/SCC or reentrant owners, retained opaque ASM, unknown call closure and nonretained functions. Keep an exhaustive AST walk: adding an expression/statement must require a deliberate effect/type decision. A no-parameter owner still needs an explicit owner proof.
4. Require exactly one concrete zero-initialized definition in the matching static frame, with scalar width and no co-located/root/field alias. Resolve the full cell through actual canonical storage and visible-RAM bounds. Fold names according to 64tass symbol behavior and reject duplicate/colliding case variants, assignment aliases, remaps and unknown origins. Initialization must preserve current zero-before-first-use state and program-lifetime values; allocation is not a license to remove stores or reinitialize on every call.
5. Reject `&local`, addresses escaping through data or immediates, slot indexing/indirection, out-of-cell offsets and assembly-sensitive references. Check source bindings, not substring matches. Catch references through a different canonical base, such as another cell plus an offset into the candidate. A `.word 0` shape or only named-reference scan is insufficient; the R26 cross-cell escape lesson applies here too.
6. Define the source/native domain explicitly. Valid source references to an independent local without address escape are symbolic object accesses; undocumented private storage addresses have no stable numeric ABI. Do not assume arbitrary native pointer arguments cannot alias cells. Whole-image indexed accesses can cross into neighbors: prove disjointness/bounds from actual canonical objects and typed index domains, or pin the affected cell/frame. Unknown indexed/indirect accesses must not be silently declared disjoint because their text uses another symbol. The census records per-cell direct/frame facts; it does not certify this broader analysis. Preserve escaped aggregate objects and existing source pointer semantics.
7. Allocate each surviving whole cell a unique address; no lifetime overlays, byte splitting or caller-save/callee-save convention change. Match the original direct opcode width/address semantics, preserving A/X/Y/P/SP and all source objects by identity. Reject unsupported modes rather than accepting ZeroPage wrapping. Keep the pass last, after code optimizers and before final map/assembly, as for current parameter allocation; do not reuse old physical facts after alias relocation.

## Allocation ranking, spill costs and Oscar64 lessons

Initially merge eligible local requests with current scratch/parameter requests under the existing deterministic benefit-per-byte ordering and label tie-break. Preserve `.scratch` selection exactly. The current lexical-loop weight is eight per static reference inside a loop and one elsewhere; it does not multiply nested depths and is a heuristic, not measured frequency. A small hot helper can receive a low score despite thousands of dynamic accesses. Avoid hard-coded function names or profile-specific addresses.

The scalar core's broad pool fits all 95 borrowed bytes, so ranking cannot evict existing parameters/scratch there. Under intentionally tighter pools, promotion is not free: ranking may spill a current parameter or math temporary. A [read-only ranking simulation](../build/zp-locals-agent/ranking-projections.json) combines current weights and measured R30 traffic. At 32 contiguous low bytes, ten locals would displace ten existing cells, projecting 12,514 direct cycles saved relative to the *hypothetical same-capacity* parameter-only selection. At 64 bytes, 23 locals are chosen, with 36,152 projected direct cycles saved and 22 extra initialized/restored bytes. These tighter-policy configurations were not compiled or emulated; their layout, service and lifecycle costs still need actual before/after tests. They cannot be presented as measured gains.

Opcode-specific saved bytes/cycles and a conservative call/loop frequency estimate are a later ranking improvement. Measure cold-local initialization cost and eviction cost explicitly. A zero-benefit cell should spill; do not allocate unused source declarations merely to fill the pool. Whole-word captures with a dead high byte consume two addresses until a separate width/liveness proof is implemented. Hardware X/Y residency and generic software temporary allocation are separate optimizations.

Oscar64's pinned `MapCallerSavedTemps` uses call relationships to separate temporary classes and maps typed widths into bounded register areas; `CompressTemporaries` uses actual byte usage and collision information before remapping ZeroPage temporaries. These support the design principles of typed widths, whole-program call knowledge and actual-use-aware allocation. They do **not** establish that Oscar uses ZeroPage's current lexical eightfold ranking heuristic; that is our own current heuristic. Lifetime collision sharing, byte trimming and caller/callee save policies are larger later steps, unnecessary to capture this 95-byte unique-allocation opportunity. [Primary mapping code](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/InterCode.cpp#L33369), [primary byte-use/collision compression](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/NativeCodeGenerator.cpp#L72817).

## Proposed schema/API and acceptance sequence

Add `ClaimKind.local`, not a source option. The pure policy layer accepts only sizes one/two and only `.allocation = .scalars`, preserving fixed ownership and deterministic mixed request ranking. A typed local decision carries function/binding identity, size, origin (`local`, `hidden_counter`, `item_capture`, `index_capture`), stable declaration/counter identity, reason, and status. Hidden counters can share `.local` physical claim kind while retaining their distinct typed origin in provenance. All source labels and existing statement/helper counters remain stable.

Add `zeropage_zp_local` markers and map records with allocated/spilled/excluded decisions. Map replay must reconstruct the typed declared local/counter inventory, reject phantom/missing/duplicate/wrong-owner/wrong-width/wrong-origin claims and wrong statuses, and cross-check actual producer storage facts before relocation. After frames are removed from emitted data, synthetic facts can recheck source identity but cannot prove original layout: retain that distinction already documented by `zero_page_parameter_map`. Map restoration replay must include exactly actual local claimed bytes alongside existing scratch/parameters. Update map consumers/native snapshots to recognize `.local` source objects rather than assuming every source claim is a parameter.

Recommended increments after design/requirements review and update:

1. Add shared typed static-local provenance and read-only decisions, with actual frame/alias/escape/graph exclusions and map corruption tests. Keep code bytes unchanged.
2. Enable private hidden counted-loop cells plus the same rigorously proved ordinary locals/captures in existing `.scalars`, using unique whole-cell claims. Hidden counters alone represent 10,538 measured core accesses/14 bytes; this can be a smaller testable milestone without waiting for main/export rules. Keep the remaining typed inventory ready so the larger core opportunity is not reduced to a permanent tiny subset.
3. Verify actual scalar-core before/after on Peddle: 43 hooks, source objects, canonical pointers, exact A/X/Y/P/SP, all live stack, borrowed/unborrowed ZeroPage bytes and BASIC restoration. Add full-byte/word boundaries, decimal/status cross-products, calls preserving caller locals, recursion/unknown/ASM/module/placement/stack/escape/cross-base/index wrap negatives, two-byte fragmentation, reserved gaps, `.off`/`.scratch` identity and stable source-label order. Recompute actual size, lifecycle and spill costs against frozen R30 and the prior accepted round.
4. Only then admit a specifically documented main-entry-local tier and test unchanged AoS/SoA and other main-heavy reference bodies. Ordinary exported ABI roots remain excluded until entry-lifecycle ownership is established. Preserve the existing real-ROM KERNAL/BASIC/IRQ gate contract; run a focused real-ROM gate for broadened borrowed masks after fast host/native verification, rather than running VICE repeatedly during implementation.

No generated lifecycle pass is needed before this work. Keep current exact masks, register preservation, service validation and source-owned ranges. The measured access count makes this a higher-value next allocation target than private tail calls or a tiny unanimous-constant specialization pass, while the ownership and map proof remains the prerequisite for implementation.
