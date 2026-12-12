# Next hot target-aware optimizations after R33

Read-only strategy/census. No compiler or workload source was changed. All counts
below use frozen R32 PRGs; R33 reports the core binaries unchanged. The samples
are execution-frequency evidence, not optimization results. Do not add the
projected savings to the accepted performance ledger until an implemented pass
has its own frozen before/after compiler and complete correctness gates.

Recommendation: first prepare **write-preserving pointer-add forwarding**, then
**general single-edge A reuse**. Keep **stack-preserving Y reuse** as a smaller
conditional follow-up while pointer-read provenance is unresolved. Do not reopen
the old tail-call, ROM-whitelist, unconditional parameter-constant or broad
inlining studies: their costs/dependencies are already recorded elsewhere.

## Measured sample and provenance

Eight original artifacts under `build/opt-after/round32/artifacts/` were read:
core default/scalars, plus default Oscar-inspired page-copy, wide-index,
bounded-reduction, bounded-relations, records-AoS and records-SoA fixtures.
Private assembly inserts only byte-free PC labels; 64tass output is required to
be byte-identical to each frozen PRG. Peddle then samples original instructions
through the existing pass hook and checks every equality assertion. Ambient
status is $20; this profile is not a decimal-arithmetic proof or ROM test.

`build/next-hot-optimization-agent/profiles.json` records source/artifact SHA256,
actual PCs, function ownership, executions, original opcode costs and projections.
`census_profile.py`, `profile.log` and per-image annotated ASM/labels retain the
method. Conditional assembler code omitted from a PRG has no PC and is excluded;
byte-free labels do not make such code executable. No after image was generated.

Core observed costs remain 559,969 / 543,747 cycles through pass for default /
scalars. Largest owners are winner (170,944 / 170,572), findWinningMove
(122,404 / 119,214), hasPotentialWin (69,806 / 66,433), maskFor
(57,330 / 55,760), then blocksLine (30,652 / 28,184). These totals are specific
to this fixture path and stopping convention.

## 1. Pointer-add forwarding while retaining every write

The current `emitPointerIndexAddressToTmp` captures an index in the compiler V
word and then immediately rereads those bytes. At the start of this exact span,
A holds the byte just stored to Vlo and X holds the byte just stored to Vhi:

```asm
; P = compiler pointer pair; V = canonical compiler scratch word
sta V
stx V+1
clc
lda P
adc V
sta P
lda P+1
adc V+1
sta P+1
```

The bounded proposal keeps all four STA/STX writes in exactly their old order:

```asm
sta V
stx V+1
clc
adc P
sta P
txa
adc P+1
sta P+1
```

Low-half reasoning: stored Vlo equals incoming A, so interchange ADC's operands
and omit the reload. High-half reasoning: no instruction in the low half writes
X, so TXA recovers stored Vhi; the carry entering high ADC must be identical.
Both V bytes and both final P bytes remain identical. No stack instruction,
index-source read, dereference, source/formal store or compiler-scratch write is
removed. This deliberately avoids requiring a dead-scratch exception.

**ADC arithmetic is not yet proved by this census.** Check NMOS binary and decimal
ADC, including invalid BCD inputs, low-to-high carry, final full N/Z/C/V/I/D and
A/X/Y/SP. The primary compiler lessons motivate forwarding; they do not establish
our exact physical-state theorem. Start with low only if combined low/high fails
that proof; never assume a generic commutative ALU property substitutes for it.

Require an exact adjacent instruction span with no labels/extra observer; a
unique canonical compiler-owned V word, both bytes in visible ordinary RAM; real
P alias definitions and nonwrapping two-byte zero-page ownership; V/P disjoint;
and no unknown alias/directive/module/placement/opaque-ASM widening. Do not prove
P ownership from its label spelling alone. Parse the actual compiler alias
artifacts/source policy; late ZP promotion must continue to reserve P's full pair
and cannot coallocate V. If the removed ADC V read would see ROM/MMIO, decline.
The complete proof can work without source index range or pointee provenance:
no pointee access is removed or moved, and V's writes are preserved.

The initial census intentionally counts a strict direct-u16-index subset of the
common emitter template, not every possible expression/word-scaled occurrence:

| Frozen sample | Static setups | Executed setups | Low-only projected cycles | Combined projected cycles |
| --- | ---: | ---: | ---: | ---: |
| page-copy whole program | 6 | 6,957 | 27,828 | 41,742 |
| of which copyWindow kernel | 2 | 1,542 | 6,168 | 9,252 |
| wide-index whole program | 10 | 6,656 | 26,624 | 39,936 |
| of which fill + indexBytes kernels | 4 | 1,024 | 4,096 | 6,144 |

The other executions occur in real fixture initialization/verification code;
do not present them all as kernel speedups. The default V is resident RAM here:
low saves four cycles/three nominal bytes, high another two cycles/two bytes.
If V becomes ZP, costs project three + one cycles and two + one bytes instead.
These local byte deltas exclude branch-page/layout effects and subsequent pass
interaction. Six/ten strict sites project 30/50 nominal bytes combined; no PRG
shrink has been measured. The core has zero instances in this strict census,
so this is primarily a reference-workload win, not a claimed core improvement.

The larger former proposal (delete V stores and directly ADC the source index)
is lower priority: it needs a separate complete scratch-liveness/alias proof and
changes private memory. The write-preserving slice delivers a useful bounded
fraction without that extra assumption.

## 2. Generalize single-edge A reuse beyond generated for counters

R29 currently proves only named hidden-for-counter body edges. The same physical
A fact occurs in hot ordinary predicates:

```asm
lda winner_a_cell
cmp #0
bne rhs
jmp failed
rhs:
lda winner_a_cell
cmp winner_b_cell
```

The first LDA's byte remains in A on the sole taken edge. Replace only the
second visible-RAM LDA with ORA #0 to restore exactly its A/N/Z and preserve
C/V/I/D/X/Y/SP. Existing actual CFG liveness can independently delete the
identity when N/Z is overwritten on every path before observation. Direct-memory
CMP headers can also qualify: their memory read is retained, not moved or
removed; they do not modify A. No range/type guess or pointer read is needed.

Retain all existing R29 global known-control/ASM/module/placement gates, complete
case-folded unique label/reference and colocated-alias checks, no fallthrough
predecessor, consecutive header instructions with no bypass entry, exact same
canonical byte, and visible ordinary RAM. Add no general CFG value propagation
in the first increment. The old for-counter scope is a conservative restriction,
not an inherent requirement of the single-edge machine proof.

The core census finds 10 static additional edge-reload shapes, with 1,778
executed reloads in both policies. Dynamic locations:

- winner first/second comparison RHS: 897 / 173 executions.
- winner successful return: 11 executions; N/Z live at RTS requires ORA #0.
- blocksLine second comparison: 694 executions, including its safe colocated
  true/done/RHS labels.
- moveCursor: three executed shapes and several cold shapes.

A pure ORA replacement projects 3,556 cycles default / 2,859 scalars. Seven
static sites have an immediate following instruction that trivially overwrites
N/Z; broader production removal must still use the real all-path CFG query.
Those sites alone project 7,064 / 6,368 cycles from full reload removal, plus at
most 24 additional default cycles from the remaining ORA substitutions. These
are overlapping alternatives, not additive totals. Estimated local byte ceiling
for remove-when-dead/ORA-otherwise is 24 default / 17 scalar bytes. No after binary
or CPU result exists. The six selected non-core reference bodies have no matches
under this narrow census; do not promise a generic whole-corpus improvement.

Needed new facts: none beyond actual canonical storage, exact edge references
and existing N/Z liveness. A pure module could initially extend the R29 proof to
ordinary internal labels, test separately, and remain independent of broad local
placement and pointer-origin work.

## 3. Retain stack effects while avoiding repeated Y index setup

The findWinningMove inner copy executes this shape 1,134 times:

```asm
; earlier: lda sameIndex; tay
; ... includes lda (compilerPointer),y
pha
lda sameIndex
tay
pla
sta trial,y
```

If Y still equals that canonical visible-RAM index and the index cannot have
changed, remove **only LDA/TAY** and retain PHA/PLA. This preserves the actual
page-one write and final PLA's A/N/Z, plus X/Y/C/V/I/D/SP. It projects four bytes
and 6,804 cycles for either core policy. Do not also claim the seven-cycle
PHA/PLA removal: that drops a real stack write and needs a different proof.
Run after the old adjacent optimizer so retained stack effects are not silently
removed by an exposed old peephole; audit every later pass too.

This is a **conditional ceiling**, not immediately authorized register tracking.
The physical Y path spans an indirect read. Existing value_cleanup and X tracking
intentionally revoke ordinary memory facts on unknown/volatile reads. The census
uses a machine-only read/no-CPU-write interpretation to expose the shape; it does
not silently relax that production barrier. Before implementation, require real
pointer-origin/bounds proof that this read is visible ordinary RAM with no
mapping/side-effect uncertainty, or an explicit reviewed target memory/effect
contract proving it cannot change the owned index byte. Never invent an external
native pointer-domain/no-alias promise. The current core source appears to pass
known Board/Game roots, but the typed pointer-origin worker has not certified
that closure. All intervening writes must independently resolve disjoint from
the index, and calls/labels/Y writes/control/unknown effects still decline.

Thus pursue item 2 before this item while provenance is unfinished. Retaining
stack writes solves the page-one issue; it does not solve unknown-read facts.

## Primary references and adaptation

All references were already locally pinned, read directly, and kept unchanged.
No competitor benchmark or network revision substitution was used.

- Prog8 revision `f5981a9817b8c855ebb82478cee968001b3aa4cd`,
  [optimizeUnneededTempvarInAdd](https://github.com/irmen/prog8/blob/f5981a9817b8c855ebb82478cee968001b3aa4cd/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L979)
  removes a scratch round trip around ADC. Our write-preserving variant keeps
  scratch memory and proves full ADC flags, rather than copying its rule blindly.
- Same Prog8 revision,
  [canDropIndexReload / optimizeSamePointerIndexingAndUselessBeq](https://github.com/irmen/prog8/blob/f5981a9817b8c855ebb82478cee968001b3aa4cd/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L459)
  explicitly checks index operand, Y clobbers, writes, flow, labels and I/O. Our
  retained-PLA form additionally establishes the otherwise subtle N/Z endpoint.
- Oscar64 revision `443e3232275d43e02928c5f39681ccf4186afeb8`,
  [NativeCodeInstruction::ValueForwarding](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/NativeCodeGenerator.cpp#L3791)
  tracks physical register/carry facts and resets call effects;
  [NativeCodeBasicBlock::ValueForwarding](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/NativeCodeGenerator.cpp#L49357)
  handles block-entry/loop facts. Reuse the proof discipline, not the C++ code.
- Oscar64's
  [PerformMachineSpecificValueUsageCheck](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/InterCode.cpp#L15492)
  merges incoming value facts before forwarding. Its
  [LimitLoopIndexRanges](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/InterCode.cpp#L20279)
  remains useful for future range certificates, but our current bounded core for
  counters already use INC-low-only. Count no new savings for those old wins.

Cached primary files are `build/optimization-research/prog8-AsmOptimizer.kt`,
`oscar64-InterCode.cpp` and `zero-page/NativeCodeGenerator.cpp`; revisions are in
neighboring revision/PINNED_REFERENCES files. The sample/profile manifest hashes
are frozen separately under the new private directory.

## Next smallest complete increment

Item 1 can be prepared privately without parser/AST syntax or CLI flags: a pure
exact-shape planner/rewrite, canonical scratch/alias/pointer ownership proof,
then exhaustive native low/high arithmetic and complete memory equality. Preserve
all labels, comments, physical writes and source counters. Independent backend
QA must cover actual emitted templates and barriers; main owns later pipeline
placement, before pin, full host/native/corpus measurement and slower outcomes.
No production pass should be enabled merely because the projected cycle ceiling
is large. Item 2 is the next independent core-specific slice; item 3 waits on
its explicit unknown-read dependency.
