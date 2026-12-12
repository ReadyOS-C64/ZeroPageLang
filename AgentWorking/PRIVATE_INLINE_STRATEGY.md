# Private leaf inlining and tail-call strategy

Read-only follow-up to R22. No compiler implementation, source changes or claimed
before/after improvement are part of this investigation.

## Recommendation

Start with **costed private leaf body expansion after the existing argument
copies**, retaining actual parameter/local cells and every body instruction's
effects. Do not substitute argument expressions. For a straight-line leaf,
copy the instructions before its first RTS, prove the rest is unreachable
duplicate RTS padding, and fall through at the call site. This removes JSR+RTS
(12 NMOS cycles) without introducing a destination reload or changing AXYP.

Next admit closed, small branchy leaves with renamed internal labels and a
shared exit. Prefer the physically last reachable return as fallthrough; other
returns become JMP to the inline exit. Those paths save 9 cycles, not 12. Count
the actual exit jumps in the byte/cycle decision. Mechanically replacing every
RTS, including unreachable duplicate epilogues, with JMP can make even tiny
single-site candidates grow unnecessarily.

The highest core frequency is `blocksLine`; cloning its existing large boolean
materialization is not the first size-efficient win. Its return expression is a
separate high-value predicate-lowering target after the small leaf pass.

## Actual candidates

Code sizes below come from assembled section maps, not source-line counts.
Sites are actual direct JSRs in the assembly. Executions are instruction-level
Peddle samples of the current accepted fixture path, stopping at its pass hook.
The sample is a frequency investigation, not a new equivalence/performance
gate. No compiler or artifact was rebuilt.

| Artifact / function | Code bytes | Static sites | Sample executions | Assessment |
| --- | ---: | ---: | ---: | --- |
| R22 core `nextTurn` | 18 | 1 | 52 | Small closed enum switch, one converged return; first branchy candidate |
| R22 core `bitFor` | 25 | 1 | 250 | Guarded lookup; requires explicit immutable-rodata/index proof beyond own-frame-only allowance |
| R22 core `blocksLine` | 49 | 3 | 1,080 | Pure branchy predicate; cloning all sites grows code considerably |
| R22 core `moveCursor` | 184 | 4 | 4 | Too large/cold for initial expansion |
| R22 core `emptyBoard` | 47 | 2 | 135 | Aggregate return cells; exclude from scalar first increment |
| R21 short calls `byteStep` | 7 | 2 | 6 | Straight-line byte leaf; two emitted RTS bytes, five live nonreturn bytes |
| R21 short calls `combine` | 23 | 4 | 12 | Straight-line word leaf with balanced PHA/PLA; expansion cost is relatively high |
| R21 typed calls `signedByte` | 4 | 1 | 1 | Two live nonreturn bytes; very small identity leaf |
| R21 typed calls `chooseMode` | 19 | 2 | 2 | Branchy with early returns; low frequency and extra exit costs |
| R21 typed calls `adjust` | 74 | 6 | 42 | Pure branchy leaf, too large for initial unrestricted cloning |
| R21 private AoS `advanceWord` | 15 | 2 | 48 | Thirteen live nonreturn bytes; useful small speed/size tradeoff |
| R21 private AoS `nextLife` | 22 | 1 | 24 | Closed small branchy leaf; worthwhile after exit/label support |

For straight-line/converged-return candidates, if the original code size is S,
the copied live nonreturn body is L, and all N sites are expanded so the old
code section can be removed, code delta is `N*L - 3*N - S`. Keep frame/data
sections, so their sizes are excluded from this calculation. Illustrative
projections with the observed layouts:

| Candidate | Projected code delta | Projected removed control cycles over sample |
| --- | ---: | ---: |
| `byteStep` | -3 bytes | 72 |
| `signedByte` | -5 bytes | 12 |
| `advanceWord` | +5 bytes | 576 |
| `combine` | +49 bytes | 144 |
| `nextTurn`, with last return fallthrough | -5 bytes | 624 |
| `bitFor`, with last return fallthrough | -5 bytes | 3,000 |
| `blocksLine`, with last return fallthrough | +83 bytes | 12,960 |

These are projections of control/body bytes, not measured PRG/cycle changes.
Subsequent optimizers, ZP ranking, branch page crossings and whole-image layout
can change actual results. A size-first rule admits only nonpositive complete
code deltas. A bounded speed rule could admit the +5-byte AoS helper in a known
trip-count loop while rejecting the +49-byte `combine`; record actual byte/cycle
tradeoffs rather than choosing a source-node-count threshold. A partial expansion
must retain the original body and is more expensive than the all-sites formula.

### Profile provenance

Current core: `build/opt-after/round22/core.prg`, SHA-256
`7e7d79f1d10c9d9a6a107ecac89c4353b9ef26761a61efce4af436d51691c6a7`.
The R21 files are under `build/opt-after/round21/artifacts/`, with prefix
`tests_fixtures_emu_lang_pass_optimization_reference_` and suffix `_zp64.prg`:

- `scalars_oscar64_short_scalar_calls`:
  `bae15bd5bb85fb99429bd283d0c23c25cb3e274fa1d90c98f1b59af62682c3a4`.
- `scalars_typed_calls`:
  `d53b5783a3f4e6f777340ec4ba3ed9b26f5c3b683855e22b71729e61e21c6f6d`.
- `scalars_private_aos`:
  `096e3fab22dae30f116a4b3e6a17f7e6512c5b315277a63ec6c0259ddcbe5660`.

Sampled with `scripts/verify_pointer_reuse.py`'s Image API and
`build/opt-after/round13/peddle-profile.dylib`, entering `zeropage_entry` with
SP=$f9/P=$20. Count hits at function entry labels; count adjacent JSR/RTS by
actual opcodes. Stop before `zeropage_test6502_pass`. Test hooks are existing RTS
stubs in these artifacts; sample cycle totals were deliberately not used as
host benchmark results. Regenerate this inventory against frozen R22 artifacts
before making a final profitability choice.

## Typed eligibility and machine proof

- Reuse the scalar classifier's source graph/ABI rules with **actual storage
  facts**, including source slot-address escapes. Exclude entry/exported and
  configured ABI roots, module/loaders, placements, software-stack frames,
  recursive SCCs and retained opaque assembly. A leaf with no parameters needs
  an explicit equivalent owner check; an empty decision list is not proof.
- Initial AST body whitelist: supported scalar parameters/return, ordinary
  scalar local bindings/arithmetic, no calls, pointer dereferences, volatile or
  MMIO reads/writes, arrays, aggregates, heap/REU/modules or address escape. A
  pointer value can be a scalar without granting permission to dereference it.
- Machine proof admits only known instruction effects; direct memory references
  resolve to the callee's uniquely owned scalar frame. No numeric, indirect,
  indexed, computed/equated or unknown memory accesses. Add immutable bounded
  rodata reads as a separate tested extension for `bitFor`. Do not assume an
  arbitrary pointer cannot name page one or another private frame.
- Balanced PHA/PLA used for word arithmetic can be admitted with an explicit
  abstract stack-depth proof. No TSX/TXS, stack-address reads, unbalanced stack
  operations, external jumps, inline bytes or return-address inspection. Check
  minimum relative depth never pops the return address and all exits balance.
- Preserve argument evaluation/copy order exactly, including R22's selected
  stores and nested-call temp depths. Body expansion starts at the original JSR;
  it does not repeat expressions, omit parameter writes or migrate locals.
  Mixed aggregate signatures stay on the existing path.
- Keep every original parameter/local write and read, so persistent private
  frame state and alias identity remain intact. Early body expansion is not
  source-expression substitution or frame elimination.
- For branchy leaves, all branch/JMP targets must be internal known labels.
  Clone labels and every reference with a separate namespace/counter; never
  perturb source statement/helper numbering. No external incoming references,
  immediate address-taken labels or partial matching by text substring.
- Preserve AXYP and live caller stack at inline exit, including physical C/Z/N/V
  under ambient decimal machine tests. Removing JSR/RTS changes live SP inside
  the body and dead page-one bytes, which requires the preceding no-observation
  proof; do not hide unrelated RAM/frame differences in verification.
- Initially insert the pass after R22 argument rewriting and before existing
  RAM optimizers/ZP relocation. Remove a code section only when every actual
  reference was selected and no public/root/address dependency remains. Retain
  frame sections and lookup data still referenced by copied code. Existing AST
  reachability before emission will not automatically remove an assembly-only
  inlined code section.

## Tail calls: useful but separately proved

`JSR target; RTS` -> `JMP target` saves one code byte and 9 executed cycles.
Actual sampled adjacent tail JSR counts: short-call `combine` 7, typed `adjust`
19, core `firstPreferredEmpty` 7 and `applyAiIfNeeded` 16. The latter core targets
have pointer/transitive effects and are **not eligible** merely because their
tail shape is recognized.

A first tail pass can use the same proven private pure leaf whitelist as body
expansion. `combine` and `adjust` then avoid cloning large bodies (projected 63
and 171 control cycles respectively on these samples). An explicit graph summary
is necessary before allowing nonleaf callees: no raw/indirect/page-one or SP
observation, opaque ASM, unmodeled runtime, return-address protocol or foreign
call anywhere in the reachable closure. Known function names alone are not that
proof. Keep caller frame stores/copies and callee return registers/flags intact.
Do not generalize Prog8's convenient adjacent peephole without these obligations.

## Larger next opportunity: boolean return materialization

`blocksLine` currently emits 49 bytes for `cell != .empty and cell != mark`,
materializing and retesting intermediate booleans. It runs 1,080 times in the
core path. `emitConditionBranch` already recursively emits short-circuit branches
for comparisons/and/or/not, while `emitLogicalToA` materializes both operand
booleans before the final result. Reusing the condition path to materialize only
the final 0/1 could shrink this leaf before inlining and make three-site cloning
more attractive. Exact status flags must be checked: the existing outer CMP #0
leaves C set on both outcomes, whereas jumping directly from a byte comparison
can leave a different carry. Do not count a value-only rewrite as CPU parity.

## Reference lessons and work partition

Oscar64's pinned `GlobalAnalyzer::AutoInline` traverses the graph bottom-up,
excludes exports/recursion/variable/unsafe functions, uses caller multiplicity,
local-size bounds and a complexity score discounted by parameter bytes. Its
size choice recognizes single-use same-section functions. Adopt graph closure,
all-sites accounting and parameter/copy cost awareness, then measure our real
6502 bytes rather than copying Oscar's complexity constants.
[Primary source](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/GlobalAnalyzer.cpp#L179).

Prog8's pinned `optimizeJsrRtsAndOtherCombinations` implements adjacent JSR/RTS
to JMP and deliberately excludes floating routines that depend on JSR. This
confirms return-address protocols are a real exception, not hypothetical.
[Primary source](https://github.com/irmen/prog8/blob/f5981a9817b8c855ebb82478cee968001b3aa4cd/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L776).
Both primary files were read from the existing pinned research cache; no web
fetch or replacement revision was required.

Suggested parallel slices after the next checkpoint:

1. Pure leaf/CFG eligibility and byte-cost planner, with source/storage and
   stack-depth tests; no emitter changes in that slice.
2. Separate assembly body clone/label rewrite/code-section removal, consuming
   only accepted plans; preserve frames and add allocator-failure tests.
3. Independent Peddle proof: exhaustive byte/word boundaries/flags, branch paths,
   balanced stack, named frame state, readonly/alias/ASM/public/module negative
   cases and actual full entry/return. Compare saved same-source controls.
4. Cost/history integration after measured artifacts: record predicted versus
   assembled bytes, kernel/body/entry/exit cycles and all slower outcomes. Full
   host gates first; use targeted VICE when lifecycle/system behavior changes.
