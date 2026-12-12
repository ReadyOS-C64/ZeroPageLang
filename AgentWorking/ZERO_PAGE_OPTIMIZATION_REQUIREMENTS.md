# Source-configured zero-page optimization requirements

Requested 2026-11-10. This design extends the active optimization goal; compiler
flags are not the configuration interface. Main application `zeropage_options`
owns the policy, like memory regions/arenas. The exact recent Oscar64 discussions
and primary-source evidence are recorded in `OSCAR64_BENCHMARK_STRATEGY.md` and
`OSCAR64_ZERO_PAGE_STRATEGY.md`. Distinguish researched design, implemented slices
and measured results; never describe an unimplemented policy as available.

## Application declaration

Proposed first-slice supported shape (ordinary Zig anonymous structs/tuples):

```zig
pub const zeropage_options = .{
    .zero_page = .{
        .profile = .kernal,
        .allocation = .scratch,
        .ranges = .{
            .{ .addr = 0x02, .size = 0x18 },
            .{ .addr = 0x40, .size = 0x20 },
            .{ .addr = 0xfb, .size = 4 },
        },
        .reserve = .{ .{ .addr = 0x40, .size = 4 } },
        .restore_basic = true,
        .interrupts = .system,
    },
};
```

`.ranges` REPLACES profile allocation candidates; omitted uses the profile's
candidates. `.reserve` subtracts application/assembly reservations. Ranges use
start plus nonzero size, exclusive end <= $100; reject overlaps, duplicates,
protected hardware/system workspace, wraparound and unsupported fields/values.
An explicit range cannot override a profile's system protection. Imported options
remain rejected. Unknown or unsupported syntax remains a diagnostic. No new
compiler flag selects these settings.

## Default rules and profiles

1. Omission / `.compatibility`: preserve existing PRG behavior, fixed pointer
   pairs $FB/$FC and $FD/$FE, and existing software-stack conventions. No automatic
   extra allocation. This is the baseline and prevents silently claiming ZP.
2. `.basic`: preserve BASIC and KERNAL workspace. Candidate set $FB-$FE only;
   $00/$01 and $FF are always protected. Four existing pointer bytes consume
   this default pool; extra scratch spills to resident storage. This profile
   does not promise arbitrary user ROM calls preserve compiler state.
3. `.kernal`: application owns BASIC workspace while running; no in-program
   BASIC services. Candidates $02-$8F and $FB-$FE; protect $90-$FA, hardware ports
   and $FF. Ordinary documented KERNAL services/IRQ may remain in use. Destructive
   initialization/reset/RAMTAS and unclassified raw ROM calls are outside the
   contract. Banking ROM out is not proof of workspace ownership.
4. `.bare`: candidates $02-$FE, but requires explicit `.interrupts = .application`
   and no generated KERNAL/BASIC services. The BASIC stub is rejected, and the
   external caller must establish ownership BEFORE zeropage_entry. App owns IRQ/NMI and their handlers;
   SEI alone is not an NMI solution. Unsupported combinations fail explicitly.
5. Explicit range sets replace candidates within that ceiling. Reservations and
   fixed software-stack pairs are deducted before automatic placement. Word slots
   and indirect pointer pairs are contiguous, never cross $FF/$00. Prefer existing
   pointer addresses when admitted, otherwise choose deterministic valid pairs.
6. `.allocation = .off` keeps automatic scratch in resident storage. `.scratch`
   opts into deterministic profitable compiler scratch placement. The initial
   implementation may spill when full; report allocation and spill reasons.
   Hot private scalar frames follow after separate alias/escape/ABI proofs.

Software-stack pointers are existing explicit claims. Compatibility retains its
current defaults. Strict profiles reject protected/out-of-pool SP/FP pairs;
KERNAL apps can use the existing `.stack.zp` source settings to relocate them into
allowed BASIC workspace. Do not silently make RS-232-owned $F7-$FA general RAM.
All pointers and automatic claims appear in the map. Application reservation
ranges must include opaque assembly's fixed ZP use; no inference from names.

## BASIC lifetime and interrupt boundaries

For `.kernal`, default `.restore_basic = true`: snapshot every claimed BASIC byte
before generated initialization, and restore it on normal executable return.
Capture only actual claims, not all low memory. Preserve return registers and
live stack balance through cleanup; store snapshot outside ZP. `.restore_basic =
false` is an explicit ownership choice and must appear in map/docs. Never call
BASIC with borrowed workspace live. Startup copies and main initialization must
run after snapshot; source return/defer behavior must precede restore.

Normal-exit restoration does not make stock STOP/RESTORE, reset, cartridge/NMI
hooks or forced BASIC warmstart transparent. The first slice documents this
boundary explicitly; it does not claim to intercept asynchronous exits. Programs
requiring that transparency must keep the BASIC profile or provide app-owned
handlers/exit restoration. A later tested handler ABI can preserve the exact
transitive ZP use set, as Oscar64's generated interrupt handlers do. Do not
silently copy Oscar64 CRT's narrower three-byte BASIC repair and call it a full
restore. Standard KERNAL calls do not require whole-BASIC-workspace swapping.

## Allocator and code-generation constraints

Start with dedicated, nonoverlapping claims; lifetime overlays/call-graph sharing
come later. Deterministic size/benefit ordering and stable tie breaks. Required
indirect pairs precede optional profitable scratch. No scratch alias becomes a
public ABI. No allocation of arrays/indexed objects, aggregates, exported/module
storage, address-taken/opaque-assembly-sensitive locals in the first slice.
All declared code still undergoes semantic validation before dead-code pruning.

Run placement after existing assembly optimizers initially, preserving their
ordinary-RAM/alias proofs and source label IDs. Model only compiler-owned data
shapes and uses, never user assembly. New startup/snapshot labels use their own
namespace. Generated indexed modes must not acquire zero-page wrap semantics.
Custom ranges must remap ALL generated fixed-pointer references consistently,
including startup copies, runtime and software-stack interactions; user asm is
never silently rewritten. Keep conventional module/DLL code and relocations
unchanged; reject unsupported opt-in packaging until a shared host ABI exists.

Explicit-policy images below $0200 are rejected so claims cannot overwrite
loaded code or hardware-stack bytes. Maps record profile, candidate/reserved/fixed/allocated bytes, normal-exit
restoration, register ownership, candidates spilled and reasons. Report PRG,
resident bytes and ZP use separately. Zero-page initialization bytes are runtime
state, not fake bytes in the contiguous PRG image. Host runner must execute
startup when required; direct-function native tests initialize deliberately.

## Optimization examples and proof

Create fresh idiomatic `.zp64` algorithms inspired by the verified Oscar64 tests:
wide index rebasing, page-cross copies, bounded comparisons, odd multipliers,
equal-semantics AoS/SoA updates, active index chains, short scalar calls, bounded
reductions/tails, and effect-count checks. Retain the existing exhaustive shift
proof. No C-only __assume/templates/striped/function-pointer syntax. Pure tests
stay in lang; IO/volatile device behavior stays smoke/native. No unsupported
32-bit Mandelbrot translation disguised as a comparable workload.

Measure current compiler first on every new fixture. Same source, compiler/input
and PRG hashes, same hook counts; original/prior-round baselines retained.
Competitor benchmarking remains deferred. Peddle is the fast inner loop. Required
negative tests cover malformed policy/ranges/ownership, imports, ABI conflicts,
capacity, modules and bare-ROM violations. Native tests seed ZP canaries and BASIC
state, run entry/return, verify restoration/reservations, page boundaries, scalar
results and register/stack behavior. Full host/assembler batches follow meaningful
increments; VICE milestone remains optional and environment gated.

## Parallel ownership and integration

Main owns requirements/plan/north-star and final docs, backend integration,
entry/exit, map and runner changes, baseline acceptance and final review.
Research workers initially own separate strategy documents. Implementation splits
into benchmark new files, pure policy/allocator module, and AST/parser/negative
metadata tests; only their assigned paths may be edited. No shared compiler,
install, corpus-output or accepted-report writes by independent workers. Each
worker returns a patch and exact checks. Main integrates sequentially, pins the
compiler, runs fixture batches and accepts measurements. Up to ten workers are
authorized; actual runtime concurrency is four total here, so queue more work
as slots become available. Keep the active optimization goal running overnight;
do not mark it complete on merely finishing configuration or these examples.


## Round21 implemented checkpoint

`.scalars` now adds typed private static parameters, not general scalar locals.
Source/graph/ABI/storage eligibility and per-parameter map reasons are validated.
276old binaries unchanged;288same-source artifacts/ten smaller/-646bytes;
core5219→4885B/613485→596366hostcycles. Full443units/host/sections/demos and
357952native pairs/two actual-ROM scalar SYS roundtrips pass. Tiny-entry
regressions remain visible. Explicit fixed addresses in pool must `.reserve`.
Next implementation priority: scalar call-argument copies and lifecycle-aware
profitability, while retaining current profiles/ranges/reservations and publicABI.


R23 isolated design authorized after R22: fold compiler boolean 0/1 materializer
immediately consumed by CMP#0/branch. Preserve exact A/NZ/C (SEC perselected
path), V/I/D/X/Y, argument/evaluation effects and memory/stack. Require exact
instruction/label-reference shapes; retain source-label identities; no new flags
or language features. Worker owns only boolean_materialization.zig and its design
note; main owns pipeline after old optimizer/before ZP and accepted baselines;
independent QA owns Peddle/source fixtures. No performance claim before measured.


## Planned R24 follow-up after boolean folding

Investigate conservative CFG-aware removal of dead immediate LDA/LDX/LDY and
SEC/CLC assignments. Follow only known internal direct branches/JMPs and labels,
prove every written register/flag is overwritten before any read on ALL paths.
Treat all CPU state live at RTS/calls/unknown/ASM, reject cycles without a proven
kill and preserve memory/stack operations. No branch or source label renumbering.
Start with LDA#0/1 and SEC left by R23 materializer folds; preserve physical flags
at all observable exits and source-call boundaries. Pure planning/review can run
in parallel; production integration waits for measured R23 acceptance. Modules/
placements/opaque ASM keep existing paths. Native branch/status/loop/alias proof
and actual size/cycle history are mandatory before accepting this next pass.


## R27 planned: eliminate stores to unread private capture bytes

R26 has passed full514unit/host/section/demo/native28800 gates and whole288
symbolic/dataaudit:63smaller/-184B,92unusedwordsremoved,allhostcyclesunchanged.
Next use one shared R26 ownership/family/alias/domain analysis to identify
compiler-private capture bytes with NO reads/address escapes in completeoutput.
Remove only STA/STX/STY to those precise bytes, preserving every producer,
formal/source write, call, volatile/read/RMW, register/flag/stack effect. Whole
zero-usewordcells thenprune throughR26. Guarded public/formal storage, modules,
placements, ASM, uncertain aliases/layouts remain unchanged. Per-byte masks may
remove an unread low-byte store while retaining a read highbyte and its word;
no raw-name-only proof. Maintain exact source objects/rawCPU/canaries and compare
only explicitly eliminated compiler scratch bytes outside source ABI. Initial
textual146whole-writeonlywords/93images is upperbound, notacceptedselection.
Core1739existing stores projects6956RAM or5217ZPcycles, notmeasuredwin.

Parallel ownership: worker owns sharedR26analysisrefactor +newdead_call_writes.zig
and puretests; main owns productionpipeline/root/baselines/history; independent
worker owns newR27backendtests; QAworker owns native/symbolic storeproof. R26
rewrite API/output mustremainunchanged; currentafterpin staysimmutable. Integrate
newDSE onlyafterpuretests/review andbaselinefreeze; Peddle thenfullsuite/metrics.
No compilerflags/newsyntax/ABIchange. Sharedanalysis prevents divergentguards.


R28 planned isolated next: canonicalX/A RAMvalue tracking within basicblocks,
LDA→TXA onlywhenX equals preciselythat provenvisible ordinaryRAMbyte. Preserve
A/NZ/X/Y/C/V/I/D/SP; neverelidevolatile/IO/ROMread or unprovenmemory. Invalidate
atcalls/labels/unknown/ASMbounds, aliasing/unknownwrites, X/Aclobbers. Known
owned directwrites maypreserve disjointfacts usingrealstorage_model domains.
Module/placementpaths unchanged. SourceASMblockitselfuntouched, factsreset both
sides; no global noalias. Independentpuremodule/tests first, productionlater.
RunbeforeDSE so newlyredundant privatecapturereads canremove unusedstores via
existingproof. Do notclaim projected sizes/cycles asmeasured. Mainownsintegration.

## Next allocation slice: typed private locals (design, not implemented)

After R31 verification, extend the existing `.scalars` mode to independent typed
private locals/captures/counters following ZERO_PAGE_LOCALS_IMPLEMENTATION_PLAN.md
and ZERO_PAGE_LOCALS_STRATEGY.md. Keep off/scratch/default behavior, profiles,
ranges, reserves and public interfaces unchanged; add no mode or compiler flag.
Use actual emitter types and retained-owner graph, full canonical cell/whole-image
alias/escape proof, unique whole-width claims and explicit local source origins.
No source-label regex, `.word 0` guess or arbitrary native no-alias assumption.
Add ClaimKind.local and independently replayable local map decisions; distinguish
original storage proof from post-relocation semantic alias replay. Preserve all
source operations and actual lifecycle masks. Main/export-local tiers require
explicit executable-entry ownership; other exported entries stay excluded.

The measured ceiling is 38 private core cells/53B/41,427 accesses. Existing exact
lifecycle probes project ~112B and39,201cycles saved after startup/cleanup costs,
not an achieved result. Whole-image alias audit is still required. Typed inventory
and read-only decisions precede allocation; then complete ordinary/capture/counter
coverage, main-entry tier, full native/corpus history and one broadened-ROM gate.
Do not declare the overall optimization goal complete at a tiny initial subset.

## Immediate prerequisite: fail-closed layout address observations

The read-only audit found that per-candidate-name scans alone do not describe
cross-base uses. A valid parsed `@ptrFromInt(@intFromPtr(&neighbor)-1)` can inspect
another cell or code after placement changes. This is layout-sensitive raw
address code, not a promise of a stable private-frame adjacency ABI. Nevertheless,
eligibility must not claim a complete alias proof while ignoring the derivation.

Before enabling local claims, add a conservative program-wide retained-observer
barrier for explicit `int_from_ptr` and unproved/nonliteral `ptr_from_int` values.
Keep existing exclusion precedence and use an explicit `layout_observer` reason
only for otherwise eligible private scalar decisions. Retained means the actual
reachability graph; an unreachable observer does not disable optimization.
Fixed literal C64 pointer controls retain existing checks; this first repair does
not prove arbitrary raw pointers or public/native alias roots disjoint. Whole
source/index-origin proof remains required for locals and later precision recovery.

Shared parameter decisions also authorize direct argument copies, so this safety
barrier can change default/off/scratch code as well as scalar allocation. Measure
all 288 original/prior inputs; do not promise off/scratch binary identity for
this repair. Current census predicts 30 observer programs, 104 prior argument
selections in 19 images, and 12 parameter claims/22 bytes in three scalar variants;
these are impact projections, not accepted results. The core has no such casts.
Do not scope the barrier to allocation alone without a separate consumer proof.

Tests must cover cross-base observation/fallback, direct escaped parameter,
nonliteral and literal pointer cases, unreachable observers, public/module/stack
reason precedence, map replay and exact CPU/source/reservation/lifecycle results.
Fallback tests must not establish a permanent source ABI for private frame order.
This is a safety prerequisite, not a new language feature, flag or allocation
mode, and it does not finish the broader local-alias proof.
