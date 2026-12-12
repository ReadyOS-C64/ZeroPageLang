# Final word argument staging: R25 candidate

2026-11-10. Analysis only. No production pass, emitter, pipeline, or compiler
installation changed for this investigation. R22's existing nonfinal-argument
rewrite remains the implementation. The next extension should include final
word arguments and single-word-argument calls, retaining an explicit high-byte
reload at the old final copy location. Final byte arguments remain deferred.

## Concrete opportunities in accepted output

The census covers 39 frozen source variants: the three core policies, the nine
Oscar64-inspired workloads in each of three policies, two additional scalar
workloads, and seven call-argument native-proof fixtures. These are policy
variants, not 39 independent algorithms. Current source hashes were checked
against the accepted R22/R23 snapshots or the FINAL R22 native provenance.

An analysis-only private source copy widened the emitter's **comment marker**
gate from `call.args.len > 1` to `> 0`. It emitted the ordinary, unchanged
capture/copy instructions. A read-only census then called the existing
`parameterDecisions`, exact store/copy shape matcher, canonical storage model,
and `suffixSafe` proof on final words. No candidate was rewritten or executed
as an optimization. Out of 137 marked final-word captures, 133 pass the typed
and machine proofs; 57 of those are single-argument calls. The four rejected
marked captures are in the ASM/alias/boundary native fixtures. Module and
placement paths do not emit these proof markers.

Every one of the 133 accepted candidate capture/copy pairs was then found in
both the frozen R22 and current R23 optimized assembler input, using actual
assembled symbol addresses to distinguish resident and zero-page accesses.
The seven native fixtures were compiled privately with the pinned R23 compiler;
the other artifacts came from the accepted frozen directories. This establishes
existing opportunities, rather than counting theoretical AST calls alone.

| Source body | Final word sites | Default local bytes | Scalars local bytes | Scratch-ZP local bytes |
| --- | ---: | ---: | ---: | ---: |
| `tictactoe_core` | 9 | 54 | 36 | 27 |
| `oscar64_active_index_chain` | 2 | 12 | 8 | 6 |
| `oscar64_bounded_reduction` | 3 | 18 | 12 | 9 |
| `oscar64_bounded_relations` | 2 | 12 | 8 | 6 |
| `oscar64_odd_constant_multiply` | 7 | 42 | 28 | 21 |
| `oscar64_page_cross_copy` | 1 | 6 | 4 | 3 |
| `oscar64_records_aos` | 0 | 0 | 0 | 0 |
| `oscar64_records_soa` | 0 | 0 | 0 | 0 |
| `oscar64_short_scalar_calls` | 12 | 81 | 54 | 42 |
| `oscar64_wide_index_rebase` | 3 | 18 | 12 | 9 |

Additional scalar-private AoS: two sites, 12 local bytes. Typed scalar calls:
zero final-word sites. Native fixtures: alias six sites/28 bytes; boundaries
two/eight; nested four/18; resident one/three; values one/four; ASM and module
zero. Across all 39 variants the local instruction estimate is **601 bytes**
per round. These are prospective local instruction savings, not measured PRG
size reductions or performance improvements. Branch relaxation, alignment,
other cleanup and allocation can change the eventual whole-program delta.

All nine core opportunities are single-pointer calls, including `winner`,
`boardFull`, `deadBoard`, `recordSnapshot`, `classifyOutcome`,
`firstPreferredEmpty`, `chooseAiMove`, and `applyAiIfNeeded`. They recur on the
existing game paths. Every current core candidate uses the five-instruction
old form; its prospective saving per execution is eight cycles in default,
six in scalars, and five in scratch-ZP. This is useful in addition to R22's
hot `hasPotentialWin` to `blocksLine` nonfinal-argument improvement.

The odd-constant workload executes five candidate sites seven times each, plus
two `masked` calls: 37 final-word call executions. Its local prospective CPU
saving is therefore 296/222/185 cycles for default/scalars/scratch-ZP, excluding
any layout effect. Neither record workload gains from this specific extension;
their current call shapes do not have eligible final words.

Detailed evidence, per-site costs, hashes and private commands are under
`build/call-argument-agent/last-word-strategy/`:

- `census.log`: existing proof results, including target/temp/site identities.
- `opportunities.json`: all 78 source/round rows and exact artifact hashes.
- `count_shapes.py` and `shapes.log`: analysis of frozen instruction shapes.
- `current-r23/*.prg.log`: seven private R23 native-fixture compile logs.

R23 compiler SHA-256:
`3f33fa0485e435ecfd7c26290d675ad595399251239fe71a289550eb318840e6`.
The saved R22 measured compiler is
`cce3e0a115d592b0d5b55da4ed131b53013c9eda84e5d149088a0da5333b1e13`.

## Rewrite and exact cost

At the final argument's capture point, AX is already the complete parameter
word. Replace only the exact private capture:

```asm
sta zeropage_call_arg_N
stx zeropage_call_arg_N+1
```

with the same stores to the proved callee cell:

```asm
sta callee_parameter
stx callee_parameter+1
```

At the old final copy position, replace its four instructions with:

```asm
lda callee_parameter+1
```

Thus the existing six instructions become three. The old optimizer frequently
forwards the low `LDA`, leaving five instructions; the proposed three still
win. Let `t` be a temporary access's instruction bytes or CPU cycles and `d`
the corresponding destination access cost. The six-instruction saving is
`4*t - d`; the five-instruction saving is `3*t - d`.

| Temp / destination | Six old: bytes / cycles saved | Five old: bytes / cycles saved |
| --- | ---: | ---: |
| Resident / resident | 9 / 12 | 6 / 8 |
| Resident / ZP | 10 / 13 | 7 / 9 |
| ZP / resident | 5 / 8 | 3 / 5 |
| ZP / ZP | 6 / 9 | 4 / 6 |

These are unindexed accesses: resident load/store costs are three bytes/four
cycles; ZP costs two bytes/three cycles. No page-cross or decimal-mode timing
assumption is involved. A final byte would generally replace its temporary
store/load/target store with target store/reload: commonly neutral after old
forwarding. Word-first gives a consistent gain without speculative thresholds.

## Proof and boundaries

The high-byte reload is required even when the high value is still in X.
Old copy code leaves A equal to the high byte and N/Z describing that byte.
New `STA`/`STX` leave the evaluation's registers and flags unchanged until the
copy phase. New `LDA target+1` then reproduces old A/N/Z exactly. X/Y, C/V/I/D
and SP remain unchanged. This argument includes D set: these instructions do
not perform decimal arithmetic. Full source execution may still require the
documented D-clear arithmetic/address ABI; the rewrite itself adds no D
restriction. The parameter's two bytes at JSR match exactly.

Reuse the existing real typed-cell and machine proof, with these requirements:

1. Keep module, any-placement, software-stack caller/callee, exported/configured
   ABI, recursive-SCC, address-escaped, aliased and retained opaque-ASM guards.
   Require every formal to be a supported scalar; aggregate copy phases can
   evaluate deferred source expressions. Use actual complete parameter facts;
   never accept a `missing_definition` classifier result as eligibility.
2. Resolve the full two-byte target and full temporary through the canonical
   storage model. Prove unique ownership, nonoverlap, and visible writable/readable
   RAM. `ordinary_ram` alone includes ROM-under-RAM addresses and is insufficient
   for the new read. Keep the existing stricter frame bound: end <= `$a000`, or
   start >= `$c000` and end <= `$d000`. Reject ROM/banked targets even if stores
   would reach RAM underneath. Retain pairwise actual-cell nonalias proofs.
3. Match exact complete store/copy chunks and a uniquely paired call id/index,
   temp, target and width. Extend the emitter marker gate to include one-argument
   calls. Determine the final **physical** copy, not merely a source argument
   that looks last. Keep the JSR wrapper boundary and normal semantic lowering.
4. From after final capture through the call end, reuse suffix proof against
   both the early target and the removed temporary. Skip only this argument's
   exact old copy. Calls, unknown syntax, branches, numeric/indirect/indexed
   accesses and noncanonical memory remain barriers. Other scalar copy chunks
   must be proved disjoint. Arbitrary helper calls, volatile reads and aliasing
   within the final expression itself are before capture and may stay ordinary
   lowering; they are not grounds to assume a suffix is safe.
5. Perform proof/rewrite before the old optimizer and ZP relocation, as R22 does.
   Later allocation preserves canonical ownership/disjointness and maps only
   admitted ordinary ZP cells. Do not rerun an old storage proof after aliases
   have relocated. If integration moves later, it needs fresh physical proofs
   and recognition of the actual five-instruction shape.

The temp is private scratch: its old final contents need not survive when no
suffix can observe it. Source objects, registers, flags and hardware stack do
need to agree at the JSR boundary. Native tests should seed incoming pointers
to target/temporary/current-parameter aliases, rather than assume a no-alias
ABI. The existing suffix proof handles those aliases conservatively by refusing
unproved indirect operations after capture.

The extra read is safe only for an ordinary private RAM slot, not volatile
MMIO. A `*volatile T` parameter is a pointer value in an ordinary private slot;
its pointee accesses must still retain their original number/order. IRQ/NMI
code must not observe or mutate compiler-private static call frames behind the
existing ABI. Those frames already do not support arbitrary asynchronous
reentrant calls; this extension must not invent a stronger promise. Source or
foreign handlers with declared shared storage need explicit effects/ownership
before such storage could qualify. The extension should not add SEI/CLI or
change interrupt state merely to make a weak ownership proof pass.

## Follow-up scratch pruning

After removing these captures/loads, a conservative executable-reference scan
finds **24 potentially unused two-byte capture cells** across the 39 variants.
Seven resident cells account for 14 additional possible bytes; the others are
ZP allocations and may reduce claim/snapshot pressure rather than PRG data.
The entire call-argument scratch family becomes unreferenced in the odd-constant
multiply and wide-index-rebase workloads under all three policies (six source
variants). Wide-index drops both arg-0 and arg-1; odd-constant drops arg-0.
The core retains other byte/mixed staging and cannot drop the whole family.

This is a separate pass: the emitter currently reserves scratch from
`max_call_arg_temps`, even if later rewrites eliminate all uses. Prune only
compiler-owned capture definitions after reachability and argument rewriting,
before ZP claim planning and lifecycle generation. Count aliases, address
immediates, all runtime/helper code, opaque uses and initializer dependencies;
do not delete storage from a source-only call count. Recompute initialization
and snapshot obligations from retained claims. Keep this separate from final
word correctness so local call savings can land and be measured first.

## Required implementation validation

Add actual parser/emitter tests for one u16/i16/usize/pointer formal, multiarg
last word, nested evaluation and exact high-byte reload at the copy boundary;
verify all label names/order remain stable. Exercise high bytes `$00`, `$7f`,
`$80`, `$ff` and unequal low/high values, every C/Z/I/D/V/N combination, and
page/carry-boundary words. Use Peddle to compare A/X/Y/P/SP, source objects,
canonical pointer scratch and canaries. Seed hostile aliases of both capture
and destination slots. Check source ASM, public/SCC/escaped slots, mixed
aggregates, stack/module/placement and ROM-under-RAM paths remain unchanged.
Sweep complete word inputs in focused native entry probes, plus the frozen
source corpus. Compare saved R22 and accepted prior-round PRGs/metrics; report
actual measured deltas separately from the 601-byte local projection above.
