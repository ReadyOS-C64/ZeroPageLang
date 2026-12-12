# Typed local ZeroPage promotion: implementation design

2026-11-10. This is the next allocation design under the existing optimization
request. It is not implemented or a measured compiler improvement. The source
policy remains `.zero_page.allocation = .scalars`; there is no new flag or mode.
Evidence and cost probes are in ZERO_PAGE_LOCALS_STRATEGY.md. R31 machine-code
verification finishes before existing compiler files change for this work.

Current prerequisite status: R36 owns typed retained-emission facts; R37's
bounded domain repair is integrated and undergoing main verification. It adds
no local placement. Raw access facts and explicit stride lineage remain private
review candidates. The independent domain probes also found an existing
aggregate pointer-field high-byte lowering defect; its separate focused repair
must precede any claim of complete native pointer-field forwarding. Do not use
either a rejection-only summary or raw annotation coverage as a placement
certificate.

## Intended result

Extend the existing scalar mode from typed private parameters to independent,
non-escaping scalar locals, range/item captures and hidden counted-loop cells.
Keep each complete cell uniquely allocated at its current width. Preserve all
source operations and logical object values, physical CPU behavior, existing
public ABI, range/reserve/profile rules and normal-return lifecycle. This is
placement, not store removal, packing, lifetime overlay or interprocedural
specialization.

The actual R30 scalar core has a 42-byte restored low span and four separate
legacy pointer bytes. Eligible ceiling is 38 private cells/53 bytes/112 direct
references, with 41,427 measured accesses. The existing low pool fits 95 restored
bytes without evicting current claims. Actual unchanged lifecycle code remains
61 bytes, snapshot42→95 and enter+leave1853→4079 cycles. Removing resident cell
data offsets the extra snapshot data, projecting about112 PRG bytes and39,201
cycles saved before layout/alias filtering. These are projections, not outcomes.
The default unconfigured source does not implicitly opt in.

## Typed inventory and ownership

Use the emitter's actual declaration/item/counter type resolution. Add a shared
owning facts representation with stable function/binding identity, generated
label, origin, source declaration/loop identity and actual width/type. Origins
are ordinary local, hidden counter, item capture and index capture. Do not infer
ownership or source type from an assembler label, `.word 0` shape, software-stack
frame planner, or an independent partial type checker.

Accept bool/u8/i8/u16/i16/usize and byte enums. Defer pointer locals, aggregates,
flattened fields, optionals/unions/payloads, return buffers and unknown types.
Hidden counters keep their full two-byte cells even when high-byte reads vanish.
Read-only facts/decisions precede allocation. If markers carry facts, emit them
with data declarations before labels, leaving label+data pairs and instruction
adjacency intact. Preserve all source/helper label counters; metadata uses its
own identity namespace. No private marker can authorize allocation by itself.

Initial owner policy uses retained private static functions with known call
closure, no recursion/reentrancy, ASM, modules/loaders, placements or configured
software stack. Reuse the existing owner graph, including no-parameter owners.
Ordinary exported entries remain excluded. Main-entry locals are a subsequent
explicit tier using `zeropage_entry` lifecycle ownership; do not stop the overall
optimization effort at the first tier. Public parameter ABI exclusions are not
a justification for permanently excluding every private main local.

## Required machine/source alias proof

For each fact, prove a unique zero-initialized full-width cell in its actual
matching static frame, with no duplicate/case-colliding definition, co-located
alias, assignment alias, remap, out-of-cell offset, address escape, indexed or
indirect slot reference. Use visible-RAM and canonical whole-object bounds.
Inspect the whole image for other-base expressions reaching the cell. An
arbitrary native pointer is not automatically disjoint, and unknown indexed or
indirect writes must not be silently ignored.

Define the valid source/object domain explicitly: source addresses of independent
objects and their declared bounds matter; compiler-private numeric addresses do
not acquire a stable ABI by coincidence. This does not permit masking arbitrary
native alias cases. A private read-only audit must turn the core ceiling into
proved decisions, define conservative unknown-access pinning and document any
source-domain assumption. Take-address and overlapping/index-wrap negatives are
mandatory. Keep aggregate/escaped objects intact and preserve actual pointer
object identities. Existing parameter proofs do not automatically prove locals.

## Allocation and map contract

Add internal `ClaimKind.local`, available only through existing scalar mode for
proved one/two-byte cells. Merge with scratch/parameter requests under the current
deterministic benefit/byte and label ordering; preserve off/scratch selection.
No zero-benefit fill, splitting, overlap, or hidden lifetime reuse. Measure cold
cell initialization and tight-pool evictions; static lexical weight is a
heuristic, not dynamic execution evidence. Keep both gains and regressions.

Add structured local decisions and byte-neutral provenance (`zeropage_zp_local`)
covering allocated/spilled/excluded status and reason. Semantic map replay must
reconstruct the actual typed inventory and reject phantom, missing, duplicate,
wrong-owner/type/width/origin/status claims. Original storage eligibility is
proved before relocation; post-relocation aliases cannot retrospectively prove
original layout. Local source-object claims must not masquerade as parameters.
Lifecycle replay includes exactly the newly claimed bytes and respects every
reserved/unclaimed byte and current `restore_basic` scope. Never restore an
application reservation merely to simplify a copy loop.

## Testable increments and ownership

1. Shared typed inventory, read-only local decisions and map validation; no
   allocation enabled and PRGs remain identical. Add unit/negative/OOM tests.
2. Enable the proved private cells under scalar mode, then verify broad typed
   ordinary/capture/counter coverage. A hidden-counter-only bridge may be an
   integration increment, not the final scope. Keep remaining tiers explicit.
3. Pinned before/after Peddle tests: source-cell values before leave, physical CPU,
   caller stack, borrowed/unborrowed ZP, reservations and BASIC restoration.
   Cover byte/word/enum/bool boundaries, calls, status/decimal where legal,
   alias/escape/unknown/recursion/module/placement/stack exclusions, fragmentation,
   capacity and eviction. Off/scratch/default PRGs and source labels stay stable.
4. Full corpus size/performance history against original and previous baselines;
   actual CLI facts/map/claim/lifecycle audits, no source/flag blanket masks.
   Run one focused real-ROM KERNAL/IRQ/SYS/RTS/BASIC gate after fast proofs because
   this broadens borrowed masks. Do not repeat full VICE sweeps per increment.
5. Admit main-entry locals only with the same typed/alias proof and explicit entry
   ownership, including main-heavy AoS/SoA examples; preserve other exported ABI.

Main owns design, existing root/pipeline/allocation integration, accepted baselines
and final documentation. Assign exclusive files/subtrees to workers for typed
facts/emitter hooks, pure policy/classification, semantic map validation and
independent native tests. Runtime remains main plus three workers. No worker may
replace another's source or overwrite shared compiler/corpus measurement output.
