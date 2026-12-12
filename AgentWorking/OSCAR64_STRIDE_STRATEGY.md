# Constant row-stride selection and exact NMOS behavior

Integrated and measured in Round20; see OPTIMIZATION_FINDINGS.md and optimization/round20-* evidence.
Original isolated-helper design: `src/codegen/tass64/stride_selection.zig`.
Requested as an isolated follow-up to the Oscar64 workload work on 2026-11-10.
Fresh implementation; no upstream compiler/runtime source copied.

## Measured trigger and integration sites

The fresh `oscar64_records_aos.zp64` workload uses a nine-byte Particle record.
Its pinned round-18 assembly in `build/oscar-workloads-agent/` has **12 static
factor-nine setup sequences and 12 total generic mul16 calls**. This is a useful
size/performance target independent of a C-only `__striped` feature. AoS and SoA
workloads deliberately share logical inputs/results; upstream particle examples
are references, not claimed identical algorithms.

Current emitter integration sites, all after the index is evaluated to full A/X:

- `emitArrayFieldAddressToTmp`: dynamic struct-array field offsets, currently
  `field_ref.elem_size > 2` stages LHS/RHS and calls generic multiply. This is
  the immediate ordinary-RAM AoS target.
- `emitReuViewAddressSetup`: dynamic record offset for far-view access.
- `emitReuViewAddressFromIndexScratch`: a staged word index for range operations.
- `emitNearViewPointerSetup`: near materialized record access.

`emitPointerIndexAddressToTmp` currently scales only scalar word elements by two;
it has its own inline path and is not a generic-stride integration target.
`emitConstantWordMultiply` handles powers-of-two expression multiplication with
its existing semantics. Do not blindly replace that path with this helper:
the helper models the exact generic address multiply, including ambient decimal
behavior. Current dynamic address paths truncate record_size into LDA low/LDX0;
factors above255 require an independent old-lowering correction/semantic test,
not a false claim of equivalence to that truncated setup.

A simple integration can count and rewrite exact compiler-owned constant-multiply
setup sequences after function emission and before runtime/helper emission,
excluding modules/inline asm. That gives honest static site counts without an
AST guessing pass. A/X at that point is the already evaluated full index. Count
unmatched generic calls before deciding whether generic code/RHS can be pruned.
Main owns emitter/storage/pipeline integration and complete source fixtures.

## Why ordinary binary strength reduction is insufficient

`runtime.zig::emitMultiplyRoutine` always ADCs each selected shifted LHS into
an initially zero result. Under NMOS SED, even zero plus a non-BCD byte may
adjust that byte. Consequently **a plain word shift is not equivalent to this
old generic multiply under decimal input, even for a power-of-two factor**.
Likewise copy-original + add shifted-original can differ from the old sequence's
initial zero-plus-original adjustment. No silent CLD or D-clear assumption is
acceptable for an optimization claiming ambient-state compatibility.

The new helper skips only multiplier rounds whose RHS bit is zero. Powers of
two need one exact ADC-zero word addition; factors 2^n+1 need the exact first
ADC-zero addition followed by the exact shifted-LHS addition, with the same
operand order and low-to-high carry propagation. Word left shifts are binary
regardless of D. For shifts >=8, only original low can contribute modulo16.

The generic helper always performs sixteen LHS shifts, leaving final carry
as original input bit0. The specialization saves original low on one private
hardware-stack byte and recovers that carry with PLA/LSR after the final ADC.
It preserves the final ADC's V and entry D/I; final result loads establish N/Z
from high as the generic helper does. **Complete A/X/Y/P/SP is preserved**, not
just the result or an ABI subset. No CLD, SED, Y scratch or runtime D guard exists.
This is a specialization of an existing lowering, not a language guarantee that
source arithmetic generally has useful BCD semantics.

## Module API and scratch/liveness contract

- `choose(factor:u16, call_sites:u32, generic_needed_elsewhere:bool) ?Plan` uses
  conservative old-ZP/new-absolute sizes. It only chooses a strictly smaller
  complete factor body/call-site representation.
- `chooseWithCost(..., .absolute)` permits the less conservative absolute model
  when the caller proves resident scratch cannot be placed in ZP. Do not use it
  merely because the default configuration normally has absolute scratch.
- Factors <=2 and unsupported multi-bit constants return null, keeping their
  current address paths. Supported factors are powers of two and 2^n+1, >2.
- `Usage.emitCall(writer, plan)` emits JSR with a namespaced stable factor label.
  `emitHelpers` emits one shared body per factor, sorted by numeric factor.
- `Usage.usesLhs()` / `usesResult()` request four existing private bytes:
  `zeropage_mul_lhs` and `zeropage_mul_result`, each a contiguous word. RHS is
  unnecessary. Do not prune these merely because `uses_multiply` becomes false.
- When ordinary multiply remains, share its scratch, emitting each label once.
  When none remains, prune the generic loop and RHS while retaining those four
  bytes. There are no calls from inside a specialized helper. Existing private
  scratch/non-reentrancy/interrupt ABI restrictions remain unchanged.
- New source evaluation side effects/volatile loads are not introduced or
  reordered: invoke after the existing single full-width AX evaluation. DLL
  paths remain untouched until relocation/helper ownership is modeled.

Cost model includes three-byte calls and the complete helper body, not just
per-site setup. Old absolute setup is19 bytes; worst-safe ZP minimum15. Generic
helper minimum is53 absolute /39 ZP, excluding optional page padding. Selected
helper lengths are validated against actual assembled code. Scratch-byte and
padding savings are additional, not hidden in the conservative comparison.
For example stride9 is71 helper bytes. With another generic user, six sites are
profitable even under the conservative model (90→89 code bytes); with absolute
scratch, five sites are profitable (95→86). Never supply a fabricated site count.
The workload's twelve sites are amply profitable. Its estimated absolute code
reduction is174 bytes before source/layout/global-data effects; this estimate
is not an accepted whole-source measurement.

## Verification and performance

Private generated probe calls the **actual Zig writer module** for new helpers
and extracts the **actual existing runtime literal** for the baseline. Pinned
64tass assembles both into one private PRG. The Peddle C ABI executes real code,
not a simulated transformation. No compiler installation/shared build artifacts
were changed by this worker.

- Three pure Zig tests pass: complete cost/profitability, helper dedup/scratch/
  decimal instruction contract, and modulo-word byte extraction.
- **3,039,680 paired native calls**, **1,519,840 decimal cases**, pass.
- Every word value in both modes at **23 factors**: 3,4,5,8,9,16,17,32,33,64,65,
  128,129,256,257,512,1024,2048,4096,8192,16384,32768,32769.
- All64 C/Z/I/D/V/N combinations are also tested at17 binary/invalid-BCD/overflow
  boundaries for every factor. Complete A/X/Y/P/SP and result scratch match.
  Independent binary modulo16 products pass. All ZP bytes and adjacent scratch
  canaries retain their original contents. **No native case slows.**
- Every assembled helper length equals its plan's cost. Source labels use no
  source-structure counter. Generic/specialized private LHS/RHS scratch contents
  may differ; result scratch and live stack/registers are checked explicitly.

Fixed generated function costs, excluding final outer RTS (same scope both):

| Stride | Before cycles | After cycles | Helper bytes |
| --- | ---: | ---: | ---: |
| 3 | 613 | 99 | 59 |
| 4 | 588 | 85 | 46 |
| 5 | 613 | 111 | 65 |
| 9 | 613 | 123 | 71 |
| 128 | 588 | 145 | 76 |
| 256 | 588 | 75 | 45 |
| 32768 | 588 | 89 | 52 |
| 32769 | 613 | 115 | 71 |

These are isolated native kernel observations, not whole-application speedups.
The parent must integrate and remeasure unchanged source through Peddle and the
full host/assembler batch, recording any layout regressions and default/opt-in
ZP effects separately. No VICE/competitor result is claimed here.

Evidence is private under `build/stride-agent/`: `unit.log`, `probe.zig`,
`probe-emitted.asm`, `probe.asm`, PRG/labels, `verify.py`, `native-proof.log` and
`native-proof.json`. JSON contains module/assembly/generic-body/PRG hashes and
per-factor counts/cycles/instructions. Main can preserve accepted evidence in
its optimization history after integration. This worker changed only the new
helper module, this strategy report and private research/build artifacts.

## Actual rewrite module (ready for parent integration)

`src/codegen/tass64/stride_rewrite.zig` now implements:

```text
rewrite(allocator, assembly: []const u8, keep_generic: bool) !Result
Result { assembly, usage, generic_needed, stats }
Result.deinit(allocator) // frees owned assembly only; Usage is a plain value
```

Stats contain matched_sites, replacements, selected_factors, legacy_min_bytes,
selected_max_bytes and pinned_assembly. Input is borrowed; unchanged output is a
byte-exact owned copy. Pass the generated source-function text before runtime
helper emission. Parent excludes DLLs; keep_generic protects prepared placements
or dependencies absent from the text. After replacing the emitter writer buffer,
emit usage helpers and retain lhs/result scratch even if generic_needed is false.
Avoid taking a writer pointer across replacement of its allocating writer.

The pass matches only the exact seven contiguous compiler instructions that stage
AX, set a literal word factor, and call mul16, inside source-function code sections.
Labels, metadata, data, unsupported operands and asm prevent a match. Explicit
opaque-asm references to zeropage_mul* pin all original sequences because private
scratch contents can then be observed. Unmatched calls or helper-address references
retain generic code. Ordinary asm SED is left unchanged and does not inhibit the
exact-decimal specialization. Existing names/references to a planned stride helper
prevent creating that helper; the parent must also guard conflicting function
labels in prepared placements omitted from the text.

Local profitability assumes generic remains. Complete portfolios may receive the
minimum39-byte generic-removal credit **once total**, never once per factor.
`selection.estimate` exposes eligible costs even when a single group is not locally
profitable; the rewrite is responsible for this shared accounting. The stats bound
the affected representation only: retained helper alignment/page padding and whole
program layout still require actual measurements.

**All23 private Zig tests pass**: seven rewrite tests cover unchanged/partial
inputs, profitable9 sharing, residual generic calls, placement hint, opaque-asm
pinning/SED, single global credit, data/control boundaries and helper-name collisions;
three selector tests and imported instruction/storage tests also pass.

A private raw-assembler integration prototype on the actual pinned AoS fixture
rewrites12 sites, emits the real helper and removes the unused generic body/RHS.
Hook-aware Peddle checks all independent source assertions:

| AoS prototype | Before | After |
| --- | ---: | ---: |
| PRG bytes | 1,978 | 1,802 |
| CPU cycles | 168,542 | 51,922 |
| Instructions | 40,454 | 14,274 |
| Intercepted hooks | 25 | 25 |

That is **69.19% fewer cycles** in this deliberately stride-heavy workload.
This is explicitly a private raw-assembly prototype, **not accepted compiler
integration/full-corpus evidence**. Its minimal map is intentionally empty because
the hook-aware check needs only labels and independent return values, not invented
frame-map addresses. Evidence: `build/stride-agent/aos-rewrite-proof.json`,
`aos-rewritten.asm/.prg`, `rewrite-unit.log`, `rewrite-probe.zig` and generation logs.
After adding the cost-estimate API, actual helper writer output was regenerated
and is byte-identical to the exhaustive native-proof output; no native claim
relies on a changed helper binary.
