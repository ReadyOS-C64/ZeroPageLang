# R35 ordinary single-edge A forwarding

Private implementation/proof; no production files were edited by this worker.
The frozen original opportunity census remains
`NEXT_HOT_OPTIMIZATION_STRATEGY.md` SHA
`f017d936e3d3b29d6267744cc2940e7f8a94a7ff05a805fc5101bf44dbcb1932`.
This note supersedes its implementation-stage suggestions, not its saved
frequency/projection evidence. R35 before/after compiler measurements belong to
main integration; none is claimed here.

## Two explicit APIs and exact phase order

The private candidate reuses `branch_a_forwarding.zig`'s existing parser,
canonical storage, label/control/scope and effect proof. Both APIs borrow ASM
and return owned `Result{assembly,stats}`; stats remain
`reloads_replaced`/`bytes_saved` (one nominal pre-ZP byte per replacement).

- `rewrite(allocator, assembly)` remains **legacy counters only**, before
  boolean materialization. All 42 saved R29 graph outputs and stats are required
  byte-identical. Old counter/body-ID and immediate-CMP restrictions remain.
- `rewriteOrdinary(allocator, assembly)` runs **once after boolean
  materialization and the existing first CFG cleanup, before word comparison
  cleanup**. Call a second actual CFG cleanup only when ordinary identities were
  introduced. It never deletes the identity or guesses N/Z liveness itself.

Main owns AST guards around the new invocation: executable image, no explicit
placements, no `zeropage_options.modules` loader configuration. The pure ASM API
also retains global opaque-ASM and unknown-control rejection. Keep the old
legacy invocation unchanged; do not replace it with the new API or invoke the
ordinary API repeatedly at arbitrary phases.

These stages matter. Boolean folding leaves `LDA #1; SEC` on blocksLine's true
path. Only the first CFG removes those dead instructions, exposing the exact
root-load/CMP/branch/target-reload proof. Running ordinary forwarding before
that cleanup misses the hot second comparison.

## Corrected actual-stage evidence

A private driver composes the actual emitter, argument rewrite, old optimizer
with **all real pipeline flags**, pointer forwarding, X forwarding, legacy
branch pass, boolean pass and first CFG. It checks the candidate on saved actual
stage buffers for all three unchanged core source policies:

| Actual stage | Legacy edges | Ordinary edges |
| --- | ---: | ---: |
| Before boolean materialization | 7 | 9 |
| After boolean materialization, before CFG | already applied | 9 |
| After the first CFG | already applied | 10 |

The nine early sites are winner (3) and moveCursor (6). First CFG exposes the
tenth site in blocksLine. Source/cell/line selection sets and complete stage
ASM are saved in `build/general-a-implementation-agent/stages/` and
`stage-counts-authoritative.jsonl`.

An earlier research driver mistakenly called `finalizeAssembly` with default
disabled optimizer options. It reported 11 ordinary sites, including spurious
chooseAiMove reloads that real value cleanup removes. Those counts are explicitly
**superseded**; `stage-counts-before-api.jsonl` and `stage-counts-final.jsonl`
remain as investigative history and must not become performance evidence.
The authoritative driver calls `finalizeAssemblyWithOptions` with pointer reuse,
value cleanup, loop pointer hoisting and range reduction exactly as the actual
executable pipeline does.

## Exact ordinary proof

Admit consecutive source-function code instructions:

```asm
lda visible_owned_cell
cmp numeric_byte_or_visible_canonical_RAM
conditional_branch unique_internal_target
```

The target's first real instruction after safe colocated labels must be an LDA
of the **same canonical byte in the same source-owned frame**. It has exactly
one symbolic incoming reference, that conditional branch; colocated aliases
have no other observers. Its predecessor is an explicit JMP/RTS in the same
scope, so there is no fallthrough. Header labels cannot bypass the initial LDA.
All global control targets remain known, uniquely defined, unoffset direct code
entries; numeric/indirect/unresolved calls and jumps remain declined globally.

The source and replacement compare-memory operands require visible canonical
RAM, not MMIO/ROM/unknown/indexed/indirect addresses. The compare is retained
exactly. It does not change A or write memory. Therefore taken-edge A remains
the loaded byte, and the replacement `ORA #0` reproduces the old reload's
A/N/Z while preserving C/V/I/D/X/Y/SP. No source read with possible I/O effects
is removed. All labels, comments, source counters, source/formal writes and
hardware-stack effects stay intact.

New ordinary proofs require exactly defined symbol spelling as well as
case-folded duplicate rejection. This prevents removing an unresolved
mixed-spelling LDA from making an invalid assembler program valid. Existing
legacy spelling behavior remains unchanged for compatibility with its saved
regression suite. Ordinary aliases and offsets are permitted only when actual
canonical byte identity is equal; no label-prefix guess substitutes for it.

## Rooted chains and cross-invocation protection

Hot winner/blocksLine reloads can themselves begin the next comparison header.
Blanket rejection of a body that is another header would lose the main
opportunity. Instead, ordinary header-as-body dependencies are admitted only
when the body node is strictly later than its establishing header. Headers are
visited in ascending original order. Backward or self header dependencies are
rejected; a backward body that is not a header remains eligible.

Every accepted replacement records `Establishment{from,root,cell}`. If a later
header has already become ORA, it must have an earlier accepted establishment
of the exact canonical byte, rooted in an unchanged real LDA. The root is pinned
against later replacements in that invocation. A final independent producer
pass audits every recorded root is still unchanged. The native preparation
script separately reconstructs incoming edges, alias/reference counts and
final unchanged roots from actual before/after assembly.

Proof records do **not** survive API invocations. Therefore the ordinary API
skips the entire legacy candidate family and additionally refuses to replace
any possible legacy establishing-header LDA. This protects roots underlying the
ORAs created by the earlier R29 invocation. It does not rely on reachability
intuition, on old original text after edits, or on retained in-memory proof state
from another call. A mixed ordinary/direct-CMP/backward-legacy synthetic corner
is kept; a mode-composition regression verifies the earlier legacy root remains
real after ordinary processing.

This is local exact-state edge reasoning, not general CFG value propagation,
AST range inference, storage relocation, parameter specialization or inlining.
The subsequent real CFG pass alone decides whether ORA's N/Z is unobserved.

## Tests and native evidence

Tests were added with the feature. The old implementation produced actual
wrong-count failures for four ordinary positive groups while guard controls
passed; evidence is `before.log`, not a missing-method compile failure.
The final standalone module/dependency run contains 42 tests, including the
unchanged R29 tests and new ordinary cases for direct/immediate compares,
forward/backward layouts, offsets/aliases, all conditional branches, rooted
chains, prior-root pinning, old-mode composition, alternate label/address/data
entries, header bypass, cross-owner scopes, case duplicates, MMIO/ROM/unknown
compare addresses, exact retained ORA/comments and allocation-failure cleanup.

The native generator invokes the actual candidate's `rewriteOrdinary` for 47
new graph pairs and `rewrite` for the 42 frozen legacy output-identity cases.
No mocked optimized assembly substitutes for the pass. New graphs cover all
eight branch opcodes, immediate/direct compares, forward/backward layouts,
colocated aliases, same-byte offsets, progressive chains, address-observed
roots, mixed legacy-root protection and finite entry/control/memory barriers.

Native comparison uses identical combined code/data images in both Peddle
machines, with before and after routines at fixed separate origins. It compares
exact A/X/Y/P/SP and raw **all 65,536 RAM bytes**, including both code images,
all zero page and all page one; no masks or source/stack exclusions exist.
PHP/PLP observers test the flags and real stack write after taken-edge reloads.
Simple branch paths also have an independent A/result-memory oracle.

Positive inputs cover every source byte across all 64 physical flag states,
including D=1. Direct compares additionally vary 16 comparison-byte boundaries;
this is not falsely described as all 65,536 byte pairs. Guard controls use compact
16×16 edge seeds. The mixed-root cyclic control compares 256-instruction bounded
prefixes for nonterminating inputs, and complete returns otherwise; its pass
result is unchanged assembly. That distinction is recorded separately.

Final matrix scope: 5,931,008 paired calls/prefixes, 2,965,504 with D set.
This proves the standalone ORA producer with all real memory/stack effects;
it is not a PRG-size/cycle improvement or a complete pipeline/ROM execution claim.
Main's independently owned backend/CLI QA validates actual phase composition,
source effects, maps, lifecycle and compiler pins before acceptance.

Evidence and final hashes are in
`build/general-a-implementation-agent/{unit.log,native-proof.json,native-manifest.json,frozen-provenance.json}`.
`assemble_native.py` retains the independent final-root replay;
`native_graphs.cpp` binds unmodified pinned Peddle source and performs full-memory
comparisons. The original 42 R29 output buffers are required exact in the native
generator. No original strategy/census or prior optimization history was rewritten.
