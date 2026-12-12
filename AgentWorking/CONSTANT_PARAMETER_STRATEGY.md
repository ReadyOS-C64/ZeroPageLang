# Private scalar parameter constants: measured opportunity census

2026-11-10. Read-only investigation; no backend implementation, language feature,
compiler flag, caller write removal or frame change. Prioritize the final-word
argument optimization in `LAST_WORD_ARGUMENT_STRATEGY.md` before this smaller
opportunity. The census below uses frozen R23 artifacts, not pending R24 results.

## Scope and actual counts

The same 39 source variants used for the final-word investigation were checked:
three core memory policies, nine Oscar64-inspired bodies under three policies,
two additional scalar workloads, and seven native call-argument fixtures.
Policy variants intentionally repeat bodies. The private census uses the actual
parser/emitter and `zero_page_allocation.parameterDecisions` on emitted storage;
it does not treat an AST scalar declaration as sufficient storage proof.

Of 275 actual parameter decisions, 259 are eligible. Exclusions are one slot
address escape, four opaque-ASM-sensitive slots, two exports, two configured ABI
roots, four module-ABI slots, and three recursive-SCC slots. This selected corpus
has no additional fixed-placement or global-unknown-call exclusions; those remain
required guards rather than purportedly exercised positive results.

An analysis-only copy of the existing scalar graph recorded every call expression
from retained source owners, preserving static call-site multiplicity instead of
using its deduplicated callee edges as a call count. For each eligible parameter,
the census requires at least one retained call, every actual argument to be a
supported typed literal, and identical bits at every call. Any nonliteral or
different value rejects the slot. A retained unresolved/untyped call rejects the
whole closed-world proposal. This leaves **36 unanimous literal slots**.

Literal means integer/character, bool, or a tag resolved in the formal's actual
enum type. Ordinary emission must already validate its type/width; compare the
bits that lowering passes. Identifiers, arithmetic, casts, pointer constructors,
address expressions, forwarded parameters and function results are excluded in
this first census. No general constant evaluation was performed.

Read-only machine checks reduce that set substantially:

| Proof tier | Parameter instances | Replaceable static read instructions | Projected local bytes |
| --- | ---: | ---: | ---: |
| Private leaf; no unknown/indirect writes | 9 | 58 | 36 |
| Also follow known source callees transitively | 27 | 95 | 56 |

The transitive tier scans every reachable source-owned code section, rejecting
recursive paths, unresolved runtime helpers, nonlocal jumps/branches, unknown
instructions and writes without a proved disjoint address. It is an analysis
estimate for a later effect-summary implementation, not an implemented compiler
proof. One/two-byte target addresses and alias overlap are taken from actual
assembled labels. Eligible direct read opcodes were counted only in the owning
callee; ordinary caller instructions are not replacement sites.

The strict nine parameter instances are:

- `moveCursor_cursor = 0` under three core policies: four retained source call
  sites, 17 static LDA sites in each body. Local size projection is 17 bytes for
  default, zero for scalars, 17 for scratch-ZP. Scalar parameter promotion places
  that byte in ZP, so the immediate form saves a cycle but has the same size.
- `signedByte_value = 7`: one source call/read in `scalars_typed_calls`, zero
  projected bytes and one cycle at that executed load.
- `inner_mask = $a55a`: one source call and two read sites in the nested native
  fixture, zero projected bytes because the parameter is already in ZP.
- `byteFold_tail = $81` and `wordFold_tail = $81`: one source call/read each in
  both resident and scalar native fixtures. The resident pair saves two local
  bytes; the ZP pair saves zero local bytes.

The core's four source calls are `moveCursor(0,17)`, `(0,145)`, `(0,29)` and
`(0,157)`. Their existing paths execute 2, 2, 4 and 2 cursor loads respectively:
ten loads total. Substitution alone therefore projects **20/10/20 cycles** saved
for default/scalars/scratch-ZP. This is a path-count estimate from existing code,
not a measured improvement. Future CFG folding could make more of this
constant-heavy cursor code disappear, but that requires a separate flags/control
flow proof and is not included in these counts.

The source-transitive tier adds `choose_value = 7` and `choose_other = 541` in
the short-scalar-call example under all three policies: one retained source call
site, three and four static reads. Combined local bytes are seven in default,
zero in scalars, seven in scratch-ZP. Other additions are private wrappers in the
native boundary/nested/resident/scalar fixtures. Most reference bodies have no
unanimous literal parameter at all.

`rolled_seed = 0` is unanimous in each bounded-reduction policy, but its body
calls `zeropage_mul16`. The current analysis deliberately does not invent a
runtime-helper effect summary, so those three are excluded from both proof
tiers. Auditing that helper's owned scratch could admit two read instructions
per variant, a small additional opportunity. `readThenChange_value = 29` in the
short-scalar example is also unanimous, but its indirect store rejects the
read-only proof. A simple direct-write search would mistakenly call it read-only.
The recursive `rotate` descendant and stack-overflow trap path cause further
transitive exclusions.

Evidence is private under
`build/call-argument-agent/constant-parameter-strategy/`: `census.log` records all
275 decisions and retained call multiplicities; `opportunities.json` records
typed candidates, exact read opcodes, rejection reasons, source/artifact hashes
and command provenance; `analyze.py` and `shapes.log` hold the frozen-machine
analysis. No optimized executable or new performance result was produced.

## Proposed implementation boundary

Keep every ordinary caller argument evaluation, staging/parameter write, callee
frame, return path and public ABI. Replace only eligible direct reads in the
callee's own machine-owned section with their same-byte immediate form. This
preserves source object contents and eliminates a narrow repeated load cost
without relying on object deletion or argument-evaluation removal.

Reuse actual typed storage and retained-graph decisions. Reject entry/exported
owners, configured ABI roots, modules/loaders, fixed/banked placements,
software-stack owners, recursive owners, escaped/aliased/indexed slots,
retained opaque ASM and unresolved/untyped calls. Require a complete scalar
definition in the correct function frame and ordinary visible RAM; writes under
ROM do not establish what an old load would read. Private closure matters as
much as ordinary memory ownership.

Prove that the full parameter cell remains unchanged throughout each call, not
merely that its source binding has no assignment. Direct RMW/store instructions
to either byte are writes. Numeric or indirect stores can alias it even without
an AST `&parameter`. Descendant source functions, runtime helpers, foreign calls,
stack bridges and trap paths need complete write effects or conservative
rejection. Every alias must resolve by canonical identity/interval, not by a
different textual label. An initial leaf-only pass is simple and sound under
these constraints, but its 36 projected bytes make it a lower priority than
final-word staging's 133 sites and 601 projected local bytes.

Do not specialize caller-side reads of another function's constant slot.
Its initialization timing and live value outside an invocation differ from the
callee's entry fact. Keep all source-semantic diagnostics through ordinary
lowering, and collect constants over the same retained graph used for emission.
Unreachable source calls may be omitted only after the existing validation pass;
source sites on possible retained branches must all contribute. Zero calls must
never vacuously establish a constant. A duplicate known call with a different
literal must invalidate the candidate rather than disappear in a graph edge set.

Apply proof/rewrite before ZP relocation and preserve the existing object
ownership model. Later ZP allocation may change whether immediates improve size,
but does not change the scalar's proven bits. If inspecting already relocated
code, rebuild physical ownership proofs rather than reusing pre-alias locations.

## Flags, decimal mode and external observation

NMOS 6502 permits immediate `LDA/LDX/LDY`, `CMP/CPX/CPY`, `ADC/SBC`, and
`AND/ORA/EOR`. Replacing an ordinary RAM operand with its identical byte leaves
the opcode's register and flag result identical. Resident forms save one byte
and two cycles per executed instruction; ZP forms save no bytes and one cycle.
These are local instruction costs, not a sum of dynamically executed reads.
Do not invent an NMOS immediate `BIT`, immediate stores, or immediate RMW forms.

For ADC/SBC, the incoming A/C/D and operand byte are identical, including when D
is set or BCD digits are invalid; substitution itself adds no decimal assumption.
Do not fold the arithmetic or its flags as part of this pass. Word parameters
need byte-accurate high/low immediates and the existing typed representation.
Y, SP and unrelated flags remain exactly as the original opcode leaves them.

Only ordinary nonvolatile private parameter storage qualifies. Volatile pointee
reads elsewhere must retain their exact count/order. IRQ/NMI/foreign code must
respect existing compiler-private static-frame ownership; changing or observing
those slots asynchronously is not a newly supported reentrant ABI. Do not add
interrupt masking as a workaround for missing effects. Keep source ASM globally
conservative until a separate section/symbol proof supports narrower barriers.

## Native verification has a narrower valid input domain

This optimization deliberately relies on a closed retained source call set.
Existing native QA sometimes directly invokes private functions with arbitrary
parameter bits. A private function specialized for source-only `mask=$a55a`
cannot also promise generic behavior when a foreign test invokes it with a
different mask, even though its frame and caller writes remain unchanged.

Record every specialized slot/value in proof provenance. Native differential
tests of that private entry must supply the proven literal for that slot while
sweeping unconstrained parameters, flags, aliases and surrounding memory. Keep
generic arbitrary-input native tests on excluded public/exported entries or on
functions whose retained source calls intentionally have varying arguments.
Never silently filter an old arbitrary-parameter failure or claim its original
domain still passed. Full source corpus execution remains mandatory, along with
negative tests for conflicting literals, later nonliteral calls, parameter
mutation, indirect aliases, transitive effects and all ownership exclusions.

For now, finish final-word staging first. After that, scoped ASM barriers for
pure CFG/materializer passes may address more real UI work than literal-only
parameter specialization, provided section boundaries and all symbolic/address
references receive a complete proof.
