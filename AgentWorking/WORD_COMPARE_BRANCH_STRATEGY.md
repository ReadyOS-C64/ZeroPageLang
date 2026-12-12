# Narrow word comparison reduction after R28

Read-only strategy and before-code census. No implementation, changed PRG or
achieved improvement is claimed. Ownership during this task is this document and
private `build/word-compare-agent/` artifacts only.

## Recommendation

Prioritize a carry identity for comparisons against an exact multiple of 256,
with a shared all-path N/Z-dead proof. This has a stronger size/performance case
than adding a general high-byte branch diamond or inserting padding.

```asm
    cpx #H
    bne cmp_word_N_done
    cmp #0
cmp_word_N_done:
    bcc body                 ; BCS is also admissible
    jmp end
```

Retain CPX, the join label, consumer branch and all subsequent code. Remove only
BNE and CMP #0 when both N and Z are dead along every path after the join.

For X != H, the old branch skipped CMP and the old C already came from CPX. For
X == H, CPX sets C=1 and CMP #0 also always sets C=1 for every A. Thus C is
identical for every A/X/H; A/X/Y/SP/V/D/I and memory are unchanged. Only N/Z can
differ on the equal-high path. This algebra holds for H=0 and H=255 as well,
independently of decimal mode. Keeping CPX also keeps its original flag kills.

This removes four instruction bytes. Existing removed instruction costs are
three cycles for a taken BNE, four when that BNE crosses a page, or four cycles
for the not-taken BNE plus CMP #0. Other branch/page/layout changes must be
measured after assembly. No memory access or expression evaluation disappears.

Start with literal byte-immediate CPX and exact literal CMP #0. A later extension
could retain a memory CPX unchanged, but no new memory addressing proof is needed
for this increment. Reject low comparisons against memory, even a zero-looking
constant storage object: removing that read could change volatile/ROM behavior.

## Actual frozen corpus

The census consumes all 288 actual R28 pre-ZP trace files from
`build/x-trace-agent/corpus-manifest.json`, verifying every stage SHA256. These
traces were independently accepted by complete-PRG identity against the pinned
R28 compiler and saved outputs. The initial parent gate excludes modules and
placements; retained inline ASM is excluded separately.

| Scope | Images containing a shape | Exact CPX/BNE/CMP/join shapes | Low #0 + first consumer BCC/BCS |
| --- | ---: | ---: | ---: |
| All traces | 69 | 285 | 47 |
| Gate enabled, no retained ASM | 61 | 274 | 45 |

The guarded first-consumer counts are BCC 76, BCS 21, BEQ 158, BNE 19. A first
BEQ is not necessarily equality: many are the first branch of <= or > logic.
These are textual machine shapes, not inferred source operator counts.

Of the 45 carry/zero-low candidates, a conservative private N/Z walk admits 39
across 16 images. All 39 require only the first consumer carry branch's two
successors, labels/unconditional jumps and straight-line instructions until N/Z
is overwritten. None requires a further conditional or loop proof. Every join
has one definition and one symbolic incoming reference. The census walk is a
projection tool; the implementation must use the shared real instruction-effects
CFG proof rather than treating these counts as proof artifacts.

Thirty sites are the ten wide-index comparisons in each of default/scalar/
scratch variants. Eight per variant pass the N/Z census; two do not. The
remaining fifteen sites are in thirteen language fixtures, including condition
branches, word boundaries, immediate arithmetic, byte constant multiplication,
stack cleanup and comparison operands. The three tic-tac-toe core variants have
no matching word comparison diamonds, so this pass projects no core benefit.

Projected instruction-byte opportunity for all 39 admitted shapes is 156 bytes
across independent images, including 32 bytes in each wide-index variant. This
is not an assembled PRG reduction.

## Existing executions and the scratch page regression

`dynamic.py` executes the existing frozen R28 PRGs only. Every candidate BNE PC
is decoded and checked against its join and exact CMP #0 operand. It counts
CPX's actual C/Z state at that BNE, checks equality/hit-count/string assertion
hooks, and uses the same entry choice as the host runner (ZP entry when its
lifecycle exists). All sixteen cycle totals exactly equal their saved R28
snapshot rows. No after assembly is generated or run.

The following counts are identical in each wide-index variant:

| Join | High less | High equal | High greater | N/Z census |
| --- | ---: | ---: | ---: | --- |
| cmp_word_1_done | 1,280 | 1 | 0 | dead |
| cmp_word_3_done | 1,280 | 1 | 0 | dead |
| cmp_word_7_done | 768 | 256 | 256 | dead |
| cmp_word_9_done | 256 | 256 | 0 | dead |
| cmp_word_13_done | 768 | 256 | 256 | dead |
| cmp_word_15_done | 256 | 256 | 0 | dead |
| cmp_word_19_done | 256 | 1 | 0 | dead |
| cmp_word_22_done | 256 | 1 | 0 | live |
| cmp_word_24_done | 256 | 1 | 0 | dead |
| cmp_word_26_done | 256 | 1 | 0 | live |

The eight admitted sites execute 6,660 times per variant. Existing removed
instruction costs project 21,008 cycles for default/scalars and 21,264 for
scratch. Current whole-fixture cycles are 730,726 / 701,638 / 703,904 respectively;
the projection is roughly 2.9–3.0% of those existing totals. It is not an
after-code speedup estimate accounting for layout.

In scratch, the concrete problem is exactly BNE at $08FC, next PC $08FE, join
$0900. It is taken 256 times and not taken 256 times; its taken page penalty is
256 cycles. Default's corresponding branch is $08FB → $08FF, and scalar's is
$08F8 → $08FC, with no taken page crossing. Removing the redundant instructions
addresses the cause without a padding rule tied to one layout.

The two rejected sites are `fill` and `indexBytes`. Their loop exit goes to RTS
with N/Z still live under the compiler's physical return-state contract. A
body-path load killing N/Z is insufficient; the false/exit path must also kill
them. `retainLast` has a return-value load before RTS and passes this census.

The fifteen other admitted sites execute 1,060 times in total, with 3,194 cycles
of existing removed instruction cost across their thirteen independent images.
Four 257-check cases account for 772 cycles each. Do not present this sum as one
application speedup.

## Required implementation proof and phase

- Match CPX #byte, BNE unique join, CMP #0, join and a carry-only BCC/BCS
  consumer in one source function. No intervening entry labels may bypass CPX
  and execute the removed BNE/CMP with unrelated flags. Preserve all labels,
  comments and stable counters. Initially require the join's sole symbolic use
  to be that BNE and reject aliases/extra address/data/call references.
- Prove N/Z dead after the join using actual `Instruction.effects`, read before
  kill, both branch successors, unique same-scope direct targets and conservative
  cycles. PHP, N/Z branches, calls/returns, unknown syntax/addressing and section
  boundaries keep the diamond. Memory writes do not kill flags. BCC/BCS read C,
  so they do not by themselves prevent the N/Z proof.
- Reuse/expose the existing CFG proof as a pure query, with pending removals
  reflected in its input. Do not fork a second handwritten instruction table
  from the private census script. Apply multiple decisions in reverse/progressive
  order, so a removed instruction cannot be a later proof's only N/Z killer.
- Prefer this producer before final CFG cleanup; the final CFG then sees the
  actual retained instruction graph. Keep CPX unchanged. This avoids weakening
  register, carry, memory-read, source ABI or lifecycle contracts.
- Preserve parent module/placement guards and whole-pass retained-ASM decline.
  Unknown/numeric/offset/indirect control must not provide an unexamined entry
  into the matched instruction sequence. Reuse the strict section/control
  conventions established for the branch pass.

Tests should cover every high byte and A/X boundary, H=0/255, both carry branch
directions, high less/equal/greater, all physical flag and decimal states, low
zero versus nonzero, live N and live Z independently, PHP/call/RTS exits, two
successors where only one kills flags, alias/bypass/extra references, unknown
controls, ASM/modules/placements, progressive multiple diamonds and OOM cleanup.
Native full AXYP/SP/memory comparison must run to an endpoint after the proved
N/Z kills. If N/Z differ at the intermediate join, that is the explicitly proved
dead state, not an excuse to mask flags at an observable endpoint.

## Why general fusion and blind padding come later

For a nonzero low bound, a flag-exact fusion can use CPX #H; BCC true; BNE false;
CMP #L; join: BCC true. It preserves the original high/low comparison flags at
the selected final path and every register, but adds two bytes. With direct
final targets and no page penalties, high-less/greater paths save three cycles
while high-equal paths cost two extra cycles. Branching to the nearby existing
false-JMP label weakens the high-greater benefit. Direct distant false targets
also require a real relative-range/long-branch proof. This is inappropriate as
an indiscriminate peephole and can slow the common high-equal case for small
bounds. Defer it until actual distributions and a cost/range policy justify it.

Pure equality consumers offer a separate later branch-threading opportunity:
high-not-equal guarantees Z=0, so the initial BNE can jump to the final equality
false destination, or the inequality true destination, bypassing only flag-free
control instructions. That can preserve all flags exactly, leave equal-high
work unchanged and retain all existing labels. However a first BEQ followed by
BCC/BCS is not this case. Only 37 guarded BEQ shapes and 16 BNE shapes have an
immediate branch/JMP consumer form in this census; destination reach and entry
references need separate proof. It is not part of the recommended first pass.

Padding an unfortunate branch can fix a particular page cost but adds bytes,
can shift later branches onto another bad page and retains all redundant work.
Code reordering can affect address observability and labels/relocations. The
zero-low identity is a smaller semantic optimization with measurable hot use.

## Primary lessons, pinned and inspected locally

- Prog8 `f5981a9817b8c855ebb82478cee968001b3aa4cd`,
  `ExpressionSimplifier.kt::after(BinaryExpression)`, lines 589–644, explicitly
  reduces unsigned `word >= $HH00` to `msb(word) >= HH` and `word < $HH00` to
  `msb(word) < HH`; related $HHFF rules are adjacent. This is the direct
  architecture-aware technique to adopt, with ZeroPage's stronger machine-state
  proof at its late assembly layer.
  [Pinned source](https://github.com/irmen/prog8/blob/f5981a9817b8c855ebb82478cee968001b3aa4cd/codeOptimizers/src/prog8/optimizer/ExpressionSimplifier.kt#L589)
- Prog8 `AsmOptimizer.kt::optimizeJsrRtsAndOtherCombinations`, lines 810–828,
  removes compares against zero after flag-setting operations. ZeroPage cannot
  copy that unconditional flag assumption: CMP #0 also sets C=1, so a load's
  N/Z alone does not prove physical C dead. Its branch-inversion work around
  lines 858–882 illustrates using final branch consumers rather than retaining
  materialized control diamonds.
  [Pinned source](https://github.com/irmen/prog8/blob/f5981a9817b8c855ebb82478cee968001b3aa4cd/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L810)
- Oscar64 `443e3232275d43e02928c5f39681ccf4186afeb8`,
  `NativeCodeBasicBlock::RelationalOperator`, around lines 14585–14635, separates
  high/low word decisions into blocks and branches directly according to the
  relational consumer. Around 14882–14912 it specializes word equality/nonzero
  tests using ORA over constituent bytes, and unsigned >=0/<0 to unconditional
  decisions. These are typed/value-level optimizations, not permission to change
  an observable A or physical flags in ZeroPage's late assembly pass.
  [Pinned source](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/NativeCodeGenerator.cpp#L14585)
- Oscar64 `RemoveJumpToBranch` and `MergeBasicBlocks`, around 16968–17062,
  follow/invert known flag decisions and update entry-block ownership. Its
  branch emission around 5960–6030 checks relative reach rather than assuming
  retargeted branches fit. These support keeping CFG incoming/range proof as
  part of any future general fusion.
  [Pinned source](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/NativeCodeGenerator.cpp#L16968)

Oscar's OR-based word-zero tests may be useful later at typed lowering, but
they overwrite A and produce different N/C from the current CPX/CMP chain.
Removing existing volatile operand reads or changing their order is also unsafe.
The recommended zero-low carry identity changes no register or read and only
requires the explicit N/Z-dead proof.

Private artifacts: `census.py`, `census.json`, `census.log`, `dynamic.py`,
`dynamic.json`, `dynamic.log` under `build/word-compare-agent/`. Census SHA256
`3ab31e4e4b2716d2c6867e0809fcb227d4cd6137ab91cfc33e87e2bc81e85609`;
dynamic profile SHA256
`f9c0bf9d39a4c73bc486e6058f284d61c716d9bfad0635f91c3688b6d7a48619`.

## R31 detection-only preparation handoff

The isolated `src/codegen/tass64/word_zero_compare_plan.zig` is now prepared,
with no root/pipeline imports, liveness query, actual rewrite or changed PRG.
Its API is:

```zig
pub fn analyze(allocator: std.mem.Allocator, assembly: []const u8) !Plan;
pub const Plan = struct {
    candidates: []Candidate,
    pub fn deinit(self: *Plan, allocator: std.mem.Allocator) void;
};
pub const Candidate = struct {
    high_compare_line: usize,
    branch_line: usize,
    low_compare_line: usize,
    join_line: usize,
    consumer_line: usize,
    high_value: u8,
    join: []const u8,
    owner: []const u8,
    consumer: enum { bcc, bcs }, // exported named type Consumer
};
```

Line indices are original zero-based raw `splitScalar('\n')` indices, including
blank/comment lines. Candidate order follows source order. The array is owned;
names borrow the assembly, which must remain alive and unchanged throughout the
plan lifetime. `deinit` frees only the array and resets the plan empty.

The planner requires a literal byte CPX, BNE to a uniquely defined internal
`cmp_word_DIGITS_done`, literal zero CMP and an immediately following join-label
group whose first instruction is BCC/BCS to a unique same-function target. All
co-located aliases must be unique and unused except the matched join's one BNE.
Comments/blanks are retained by raw indices. Labels between CPX/BNE/CMP reject
the shape. Cross-function joins/consumer targets and runtime/data-section shapes
are excluded. Duplicate definitions/references use case-insensitive assembler
identity, while opcodes retain the compiler's normalized lowercase convention.

Whole-plan guards decline retained ASM, unknown code syntax, malformed section
boundaries, BRK/RTI, numeric/indirect/unresolved/non-simple named controls, and
symbolic code-address observations outside direct named control transfers. Even
syntactic `+0` control operands are declined in this initial planner. Unknown
unsectioned runtime paths must be parsed through to RTS or real code entries;
named jumps into data do not count as proved control. Code-label aliases outside
section metadata and ambiguous origin remaps are conservatively guarded too.
Opcode and directive names are excluded from symbol-operand scans, so functions
named `byte`/`word` do not falsely collide with `.byte`/`.word`; actual `.word
function+2` observations still decline the plan.

This initial strict detector identifies 43 shapes in 14 of the immutable R28
pre-ZP traces, with all ten wide-index shapes per variant present. Its difference
from the earlier 45-shape census is two images containing the unsectioned
`zeropage_mul16` `.if/.fill/.endif` alignment preamble, which the conservative
runtime-path guard declines. Intersection with the separate earlier N/Z census
is 37 potential removals. That intersection is still **not** a liveness proof or
authorization to delete any candidate. A deliberately N/Z-observing PHP fixture
is returned as a shape in the tests to make this boundary explicit.

The later consumer must reanalyze the current exact assembly, query the shared
actual CFG all-path N/Z-dead proof at that candidate's join, and validate its
exact shape again before editing. Never apply saved raw indices or borrowed
names to a different/modified buffer, or promote this detector's candidates to
an implicit flags-dead assertion.

Private verification: all 18 tests pass (14 planner groups plus 4 instruction
tests), including all 256 high literals, raw-index/borrowed-name checks, live
flags without authorization, aliases/entry/reference/control/scope negatives,
code-address observers, runtime controls, deterministic multiple candidates and
allocation-failure cleanup for successful and declined analyses.
`build/word-compare-agent/plan-unit.log` records the unit run. The real detector
scan is in `plan-census.jsonl`/`plan-census.log`, generated by private
`plan-driver.zig` against all 288 verified frozen trace paths; no assembly is
rewritten. Module SHA256
`2d3623bf6077eba542c18912529a03ba05fe7c1ec8be3a93e110f705f8c1ae52`;
detector-census SHA256
`1212bd513c591b372e313ffffe5b24b57c16caa7b717ac803e20ddae73bec9eb`.
