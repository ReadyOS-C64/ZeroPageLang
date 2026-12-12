# R29 single-edge A reuse

Strategy/census against frozen R27, followed by the isolated pure R29 producer.
No changed binary or achieved improvement is claimed here. R28 must be accepted
and its same-source baseline pinned before production integration.

## Small first increment

The counted-loop shape already loads its hidden counter before entering the
body:

```asm
loop_top:
    lda hidden_counter
    cmp #9
    bcc loop_body
    jmp loop_done
loop_body:
    lda hidden_counter
    sta source_index
    tay
```

On the taken edge, CMP and BCC leave A and memory unchanged. If that edge is the
only possible body entry, A already equals the byte the body reloads. Replace
only that reload with `ORA #0`, retaining every label and source operation.
ORA restores exactly the N/Z that LDA would produce; both preserve X/Y/C/V/I/D
and SP. This works under decimal mode and does not assume comparison flags
describe A. Simply deleting the reload after CMP #9 would leave different N/Z.

First implementation should always emit ORA, even for CMP #0. CMP #0 does leave
N/Z equal to A, so complete deletion can be proved separately, but no admitted
counted-loop census match below uses CMP #0. Do not broaden the first increment
for an unmeasured case.

## Mandatory entry and memory proof

- Header LDA, numeric-byte CMP and conditional branch are consecutive significant
  real instructions in one source-function code section. No intervening label
  can permit entry after the establishing LDA.
- Target has one unique definition and exactly one case-insensitive symbolic
  incoming use, the matched branch. Count address immediates, data, aliases,
  calls and unknown expressions as uses, not just branches.
- Guard every co-located body-label alias: unique definition and no other use.
  A preceding JMP/RTS must prevent fallthrough into the complete label group.
- The body group's first real instruction, across comments only, is a direct
  LDA of the same canonical `(frame, byte offset)`. No preceding real operation
  is skipped. Header and body have the same source-function scope.
- Both loads resolve to canonical ordinary permanently visible RAM. Use the
  existing whole-frame bound: upper <= $a000, or $c000 <= lower and upper <=
  $d000; the model already requires >=$0200. No ROM-shadow/MMIO/volatile guess.
- Start with compiler-generated private counted-loop index cells and internal
  body labels. Do not treat ordinary external/public entry labels or a volatile
  source pointer as a hidden loop counter merely from a convenient spelling.
- Global retained ASM, module/placement paths, unknown/numeric/nonzero-offset or
  indirect control entries, unresolved/ambiguous targets and extra references
  keep the old path. Numeric/offset entry into CMP could bypass the header LDA
  even when the body label itself has only one named branch.

This is a narrowly checked edge proof, not general CFG value propagation or a
global memory no-alias assumption. No memory is modified between the header
load and body entry on that edge. Keep normal compiler ownership/interrupt and
private-label ABI contracts; do not infer arbitrary externally patched control
flow is safe.

## Actual static inventory

All 288 frozen R27 PRG identities were checked against
`AgentWorking/optimization/round27-after.jsonl`, using
`build/opt-after/round27/artifacts/` and `comparison/`, not shared `build/emu`.
The final assembly census found:

| Stage | Reload sites |
| --- | ---: |
| Generic unique-edge textual shapes | 183 |
| Generated counted-loop counter/body shapes | 125 |
| After conservative image/control and final-map visibility checks | 88 |

Those 88 occur across 39 images, all use BCC and nonzero literal CMP. Every one
has a straight-line N/Z overwrite before the first flag consumer, call or
control barrier. This last result is an opportunity for a later identity-op
liveness proof, not a license for the initial producer to omit ORA.

The census's final map checks are not a replacement for rerunning the shared
canonical model on actual **pre-ZP** pass input. Allocated parameter aliases in
final scalar-mode assembly can make whole frame parsing deliberately decline;
the future producer must prove its own normal resident input. Re-census R28
after acceptance rather than treating R27 as the next round's baseline.

Largest groups: core variants have seven sites each; `parity/arrays_for_switch/
for_loops.zp64` and `parity/unit_lowering/optimization_loop_invariants.zp64` have
ten each. Oscar-inspired bounded-relations/AoS/SoA variants usually have two.
Across independent images, 88 absolute-LDA→ORA replacements project 88
instruction bytes; removing the identities later projects 264 original load
bytes. Neither number is an assembled PRG reduction or one-app total.

## Actual core executions

Read-only Peddle samples checked all 43 hooks in default/scalar/scratch R27 core
variants. At all seven body PCs the current opcode is absolute LDA, costing
four cycles. All three variants execute the same body reload counts:

| Body owner | Executions | N/Z overwritten by |
| --- | ---: | --- |
| maskFor | 1,080 | TAY |
| winner | 1,445 | TAY |
| hasPotentialWin | 360 | TAY |
| boardFull | 246 | TAY |
| findWinningMove outer | 209 | LDA #0 |
| findWinningMove inner copy | 1,134 | LDA #0 |
| firstPreferredEmpty | 16 | TAY |
| Total | 4,490 | |

The initial ORA substitute therefore projects 8,980 removed instruction cycles
and seven instruction bytes per core. A separately proved dead-N/Z identity
cleanup would project 17,960 cycles and 21 original load bytes. Existing cycles
to pass are default 579,147; scalar 562,438; scratch 577,834. These are existing
instruction costs, **not measured after-code speedups**. Branch page crossings,
padding and downstream optimizations can change actual totals.

Frozen PRG hashes, in that order:

- `5977f3aa61f6ba5e0e78950c976f1d6ff39f0d333215b4990a100912620b075c`
- `49670bcf0682655e3b762f3d65a5d769097bf96d39f6a30892fda0f00ebd67f4`
- `7fad8566759a8b32c76ee659f3720f0bf617642dd70ea59f8443197899ac706e`

## Separate CFG identity cleanup

ORA #0, EOR #0 and AND #255 leave A unchanged and write only N/Z semantically.
Their generic instruction effects include an A write, so a future CFG candidate
must explicitly use **only N/Z** as its removable output mask. Do not add these
as ordinary immediate-load candidates or remove a real A-changing logical op.

Existing CFG read-before-write/all-successor rules can then prove the identity
dead before TAY, another load, comparison or another N/Z writer. STA reads A but
does not read N/Z, so the identity may die across the unchanged source-index
store. A branch on N/Z, PHP, call/return, unknown path or unresolved cycle with
live N/Z keeps it. Preserve C/V/I/D and the unchanged A on every path. Continue
progressive deletion so a removed identity cannot serve as the sole surviving
kill for an earlier candidate.

## Why this precedes broader value flow

A general A-memory identity analysis across diamonds and loops needs meet states,
write/alias invalidation and a fixed-point/loop policy. This single unique edge
avoids merging predecessors and handles the observed hot loops with a small,
reviewable producer. Keep it separate from the CFG N/Z consumer change so each
has exact flags/control tests and a pinned comparison.

Required tests: forward/backward target layout, header-bypass label, body
fallthrough, all alias entries, duplicate/case-variant defs, data/address/call
references, direct offsets/numeric/indirect controls, unknown syntax, ROM bounds,
canonical same-byte aliases, scope boundaries and allocation failures. Native
tests must compare all physical flags, A/X/Y/SP and memory under all flag/decimal
states, with both taken/not-taken paths and source loop exit/early-return cases.
Preserve every source/helper label and verify exact maps plus complete entry/
normal return. No new CLI flags, source syntax or labels are required.

## Isolated producer handoff

`src/codegen/tass64/branch_a_forwarding.zig` exposes
`rewrite(allocator, assembly) !Result`, with owned `Result.assembly` and
`Stats{reloads_replaced, bytes_saved}`. Bytes are the nominal resident absolute
LDA (3) to immediate ORA (2) difference before later optimization/placement.
It never removes an identity or edits another producer.

The implementation initially restricts candidates to compiler-generated
`OWNER_for_DIGITS_index` cells owned by the source function's static frame and
their matching `for_DIGITS_body` labels. Canonical aliases must resolve to the
same byte; the header uses offset zero. Case-insensitive symbol reference and
unique-definition checks cover all assembly tokens, including data/address
uses. Every co-located entry alias is checked, and a body load that itself
establishes another matched header is retained to prevent interacting proofs.

Global retained inline ASM, numeric/offset/indirect/unresolved control targets,
BRK/RTI, malformed section boundaries and unknown syntax in any code section
decline the pass. Named control targets must be actual code entries or parsed
unsectioned runtime/test-hook entries: every reachable unsectioned path is
walked until a return or a real code entry, rejecting data/directives/unknown
paths. This admits the existing unsectioned test-hook RTS stubs while rejecting
named jumps into raw opcode data. Ordinary compiler call/return discipline is
part of the input contract; this is not an analysis of manually constructed
return addresses. The parent also gates modules and explicit placements.

Private validation: 28 tests pass (15 producer groups plus 13 shared instruction/
storage tests), including exhaustive allocation-failure cleanup of the positive
rewrite path. Logs: `build/zero-page-agent/branch-a-unit.log`. A separate driver
ran the actual pure pass on frozen R28 default core assembly and selected exactly
seven body reloads (`build/zero-page-agent/branch-a-core.log`). This verifies
admission on real output; native all-register/flag/memory equivalence and final
PRG performance remain integration/QA obligations.
