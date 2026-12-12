# Private tail calls: frozen R30 census and implementation requirements

Status: read-only research, 2026-11-10. No tail-call optimization or inlining was implemented. Keep this behind the larger ZeroPage local-allocation opportunity: the deliberately safe tail-call slice has **zero current core-game benefit**.

## Evidence and counts

The checkpoint is `build/opt-after/round30/zp64c`, SHA256 `209eb8883c852e44140c566b81a5d20d48383b13095f29c8f032d0270e7d52ed`. All 288 inputs came from the accepted [actual-stage manifest](../build/x-trace-agent/round30/corpus-manifest.json), whose instrumented CLI PRGs were already byte-identical to fresh pinned and archived compiler outputs. This census rechecked each trace PRG hash. Actual pre-CFG and final assembly are inspected separately; pre-CFG still contains scratch that later passes remove, so its physical-storage eligibility is only indicative when cross-checked against the final map. Final-assembly figures below are the authoritative cost census.

A private coherent source copy exposed the existing CLI import loader and `zero_page_scalars.Graph.ownerReason` for reporting. It parsed all 288 complete programs, including imported functions. This is real typed ownership/retained-graph classification, including functions with no parameters; it does not infer eligibility from parameter names or an empty decision set. It distinguishes enum `custom` types from aggregate `custom` types.

| Census tier | Sites | Meaning |
|---|---:|---|
| All JSR instructions in source-function sections | 9,888 | Includes runtime/test hooks; not an optimization target count |
| JSR to another actual source-function section | 1,505 | Direct typed-source call universe |
| Immediately adjacent source JSR / unlabeled RTS | 29 | Same raw count before CFG and in final assembly |
| Both caller and callee have private eligible owner classification | 25 | Four UI shapes fail retained opaque-ASM protection |
| Private scalar, direct owned RAM, balanced-stack leaf proof | 15 | Nine source variants; projected 15 local bytes |
| Same proof with fully checked private source-call closure | 18 | Adds three short-call `choose -> caller` sites |
| Recommended first slice, also decline any configured software-stack image | **14** | Eight source variants; projected **14 local bytes** |

The leaf proof rejects unknown instructions/control, numeric/indirect/indexed memory, visible ROM/MMIO and hardware-stack-page memory, unowned storage, pointer or aggregate interfaces, nonlocal jumps, stack-depth underflow/mismatched joins, and any callee call. Balanced PHA/PLA/PHP/PLP are allowed only with a complete CFG depth proof. Caller-prefix memory effects remain untouched and need not be pure; the caller must reach the selected site with its entry stack depth. The transitive tier applies the same callee body/ownership requirements recursively to every known source callee and rejects cycles or unknown helpers. These are conservative census rules, not a production verifier.

[Detailed census](../build/tail-call-agent/census.json), [summary](../build/tail-call-agent/census-summary.log), [typed loader/graph report](../build/tail-call-agent/typed-census.log), and [hash provenance](../build/tail-call-agent/provenance.json) retain exclusions and actual function sizes/site multiplicities. No corpus-wide claim is based on text matching alone.

## Actual opportunities and dynamic weight

| Source family | Eligible final tail sites | Observed tail executions | Projected control cycles saved |
|---|---:|---:|---:|
| Oscar short scalar calls, default | Three leaf `combine` sites; one further transitive `caller` site | Seven leaf executions; transitive site not taken in this run | 63 |
| Same source, scratch policy | Same | Seven | 63 |
| Same source, scalar policy | Same | Seven | 63 |
| Scalar typed calls | `relay -> adjust` | 19 | 171 |
| Other ordinary corpus fixtures | `callAsReturn -> add3`, `returnCall -> pickByte`, `byteFromNestedCall -> chooseByte`, `nestedReturn -> add` | No completed dynamic claim for these four fixtures | Static one byte/site only |
| Stack/static bridge control | `staticCallsStatic -> staticInner` | One | Nine, but exclude in the recommended global software-stack first slice |

The short-call target `combine` has four source call sites and 12 observed total invocations; seven happen in tail position. Final body sizes are 25 bytes under default/scratch and 21 bytes under scalar allocation. `adjust` has six source call sites and a 72-byte final scalar-policy body; 19 of its 42 total observed invocations are tail calls from `relay`.

For **each** of default/scalar/scratch core-game policies, the only two raw tails are:

* `chooseAiMove -> firstPreferredEmpty`: seven executions.
* `applyHumanAiMove -> applyAiIfNeeded`: sixteen executions.

Both targets use pointer effects, and the second has a larger call closure. They are rejected by the initial proof. A future stronger pointer-domain/transitive proof could project 23 × 9 = 207 control cycles and two local bytes per policy, but **none of those savings is currently legal under the proposed first slice**. Do not label this a measured optimization win.

The normal `zeropage_entry` path was executed through the final main/wrapper RTS using Peddle. The existing QA dispatcher checked all **43** assertion/pass hooks for every core policy, and all nine hooks for each short-call policy; scalar typed calls checked 25. BASIC restoration and live caller/application canaries were checked by the same runner. The [dynamic evidence](../build/tail-call-agent/dynamic-profile.json) records unmodified PRGs, per-caller/callee frequencies and endpoint state. Four additional broad fixtures stopped on unsupported dispatcher hook families; their errors remain explicit and no complete-run metrics are claimed. These are D-clear normal-source profiles, not decimal matrices or exact host benchmark cycle totals. No transformed PRG was executed.

## Required semantic contract

Replace `JSR callee; RTS` by `JMP callee`, removing only the unlabeled selected RTS. JSR is three bytes/six cycles, RTS one byte/six cycles, and absolute JMP three bytes/three cycles: **one static byte and nine executed control cycles per selected execution**. There is no instruction-level flag or A/X/Y change. Existing parameter evaluation, capture/formal stores, static frames, return objects and helper reachability remain intact.

The callee and its descendants enter with SP **two higher** than before. Its final RTS returns directly to the caller's caller. Final caller SP and live caller return bytes are preserved; intermediate callee SP and unused hardware-stack bytes are not. Never describe this as exact callee-SP equivalence. The [ABI](../docs/abi.md) already reserves the hardware stack for return/status/KERNAL use and gives unused bytes at or below SP no stable content guarantee. This does not authorize changing a deliberate source observation of live stack content or a return-address protocol.

Ordinary pointers can target page one even without ASM. Therefore declining ASM alone is insufficient. Initial proof must reject absolute page-one accesses, pointer/indirect accesses whose target is unbounded, TSX/TXS, stack test hooks/snapshots, raw status/stack observers, computed calls/jumps, foreign runtime calls and return-address manipulation throughout the complete callee closure. Source test hooks include SP/stack/snapshot observations; source AST and lowered instructions both matter. Helpers cannot be accepted merely because their names begin `zeropage_`. Current generated source lowering has no TSX/TXS emitter, but instruction support and inline ASM can contain them; absence today is not a future-proof contract.

Balanced compiler PHA/PLA or PHP/PLP sequences can be allowed: their own data move by two stack addresses, while relative values and flags remain identical. Prove nonnegative relative depth and matching join depth on every reachable path; each return must restore entry depth. Require entry depth at the caller's tail site, and decline unknown control. Avoid assuming termination: conservative depth proof may accept a balanced loop, but any unmodeled exit declines.

Normal balanced KERNAL IRQ stack frames do not require an extra source return pair; the ordinary live-stack contract still applies. Timing of IRQ arrival is not cycle-identical after any speed optimization. Any application interrupt/ASM/stack observer that deliberately reads interrupted SP/return-chain shape needs exclusion or an explicit stronger contract. This research supplies no new real-ROM proof and no permission to relax existing IRQ, KERNAL or BASIC protections.

## Concrete first production slice, if later prioritized

1. Consume the typed retained AST plus actual source-function sections. Exclude entry/export/ABI roots, all module/loader images, placements, configured software stacks, recursion and retained opaque ASM. Resolve both caller and callee names case-insensitively against actual owned definitions; fail closed on collisions/aliases/extra code entries.
2. Start with private scalar leaves, numeric immediates and canonical visible RAM cells outside page one. Retain current parameter/frame ownership and escape checks. Prove each actual instruction and all stack paths; do not use source expression purity as a substitute for lowered helper effects.
3. Select only contiguous JSR + **unlabeled** RTS with no directive or alternate entry between. Keep other source/helper labels and any separately labeled/final unreachable RTS unchanged. Never erase a return shared by a branch or address reference. Preserve generated statement/helper counters and emit no source-label renumbering.
4. Prefer pre-ZeroPage integration after established CFG cleanup, while canonical storage is still available. Rebuild any storage proof after a rewrite; never reuse a pre-relocation physical proof after ZeroPage alias installation. Tail JMP references must still retain the callee even when no JSR remains. Do not accidentally prune it with a JSR-only helper-usage scan.
5. Test ordinary leaf and nonleaf fallback, nested/balanced temporaries, both return widths/void, final A/X/Y/P, caller live stack/SP, D=0 and D=1, pointer-to-page-one and stack-hook negatives, recursive/SCC/unknown/ASM/export/ABI/module/placement/stack exclusions, mixed-case references and extra-entry returns. Native comparisons must normalize only genuinely private dead stack bytes and relocated pointer identities, while checking every live caller byte. Callee-entry SP change must be explicitly asserted rather than masked as equal.

No syntax, source flag, public ABI change or compiler option is needed. The initial measured surface is small enough to defer implementation until larger allocation work is designed and accepted.

## Comparison with single-call-site inlining and reference lessons

None of the 14 recommended leaf tail sites targets a function with exactly one source call site. The only single-site leaf in this raw tail census is eight-byte `staticInner`, excluded by the recommended global software-stack gate. A separate census of all non-tail single-site functions is required before claiming an inlining opportunity count.

Inlining `combine` at all four sites would duplicate 23 live nonreturn bytes (default/scratch) or 19 (scalar), remove four three-byte JSRs, and remove its 25-/21-byte original body only if no other references remain. Projected code deltas are **+55/+43 bytes**, respectively, compared with **−3 bytes** for its three eligible tail sites. It could save 12 control cycles on all 12 observed calls (144 cycles) versus nine on seven tail calls (63 cycles). These are local projections excluding layout effects and unproven body cloning. `adjust` is branchy and multiply called; cloning is a different, larger proof/cost problem. Keep frames even when considering inlining, as specified by the older [private inline strategy](PRIVATE_INLINE_STRATEGY.md).

Oscar64's pinned `NativeCodeBasicBlock::ShortcutTailRecursion` rewrites a simple final JSR into JMP both for an in-block RTS and a separate one-instruction return successor; `CopyCode` also handles a return successor laid out next. Its `IsSimpleJSR` excludes inline-linker objects and breakpoint-marked calls. The applicable lesson is to use known call/return/control metadata and honor special call protocols, rather than copying an unqualified text peephole. [Primary implementation](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/NativeCodeGenerator.cpp#L72520); [simple-call guard](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/NativeCodeGenerator.cpp#L2138).

Prog8's pinned adjacent JSR/RTS rewrite excludes `floats.pushFAC` and `floats.popFAC` because they depend on a JSR-created stack frame. This is a concrete example of why runtime/helper conventions must be part of the proof. [Primary implementation](https://github.com/irmen/prog8/blob/f5981a9817b8c855ebb82478cee968001b3aa4cd/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L776).
