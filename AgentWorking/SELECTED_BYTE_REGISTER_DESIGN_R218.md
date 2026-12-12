# R218 candidate: complete private selected bytes in actual X

R218 is verified as `960e189a25bee717426e1f78ffe31a07400487d05942b88e089499dc586284b4`,
against R217 `2b079e0b…`. Final installation is recorded separately. Main thread only; preserve all existing first-class source
memory/callconv/ZP artifacts and the dirty refactor. No new flags, syntax, ABI,
commits, remotes or subagents. Keep all30 calling profiles and350 existing corpus
inputs, all original/prior histories, source archives and public/DLL controls.

Measured target: the static byte-branch loop assigns private mutable u8 delta
through ordinary RAM (29/3/17), then loads state, clears carry and adds that cell.
A more general recipe selects a complete byte into X across a forward selector
CFG, then uses actual TXA/CLC/ADC state. The old/new byte ADC operands commute;
all actual A/C/V/N/Z results require native proof. Borrowed X must die before any
real read, source publication, call or return. A byte result is not an X-dead ABI.

The implementation prototype reuses existing source-purity, logical inline
ownership, canonical typed allocation, storage identity and numerical pointer
bounds. Only explicitly typed one-byte locals in a unique sealed private inline
body qualify. Every reference/assignment/alias/address/source RAM carrier is
audited globally. Each actual STA must belong to the original logical owner,
including nested inline scopes. Default initialization precedes a closed forward
selector; external/interior entries, backward branches, unknowns, mode/stack
operations and any selector X read/write are rejected. Every store has an actual
adjacent immediate LDA. All paths reach the one actual three-instruction final
byte consumer. The other operand is disjoint owned ordinary RAM.

Changing LDA/STA to LDX preserves the same constant N/Z but removes an A
definition. Source-aware liveness checks A after every assignment with **all**
removed assignments already absent, using the actual replacement TXA as the
proved A kill. Source events and actual instruction reads participate. X liveness
after the ADC uses full protected call/return state and read-free-cycle reasoning,
with no return masks. Accepted entries close later proofs; overlapping plans do
not compose speculatively. One-byte storage is reclaimed only after the complete
typed/allocation/reference/alias proof, not merely because a store disappeared.

Each assignment publishes its complete actual selected X byte using the existing
source local-store marker. Original AST type/mutability/parameters remain intact.
No source value or CPU register comes from a snapshot/shadow. Labels and helper
counters retain names/order; the scalar allocation may disappear under its private
elision marker. Modules, placements, software-stack images and observable/public
owners retain conservative guards. Stack controls remain part of every analysis.

Important native verification detail: a zero-byte assignment marker immediately
before a join label shares that label's PC, but a branch **past** the marker did
not execute the assignment. Source-value proof must follow the actual native edge
from its real defining STA or LDX, not unconditionally emit an event just because
PC equals the join address. Validate previous completed native instruction and
fallthrough PC, plus actual old RAM/new X. Verify exact assignment counts against
an independent selector oracle, including the default-only path. Do not fabricate
assignments or values at bypassed source statements. The compiler CFG already
models marker/label positions separately; native proof must respect that too.

Tests precede/parallel implementation: all-path mutable values, A/X observations,
full returned X, roots and original widths, aliases/escapes/source RAM carriers,
unknown/source consumers, backward entries and nested logical ownership. Add
first-class literal/static-inline and real-stack runtime controls with varied
constant sign/carry boundaries; preserve their baselines separately from retained
corpus measurements. Before adoption use actual backend native pairs, full CLI
source/parameter/assignment/hardware proofs, fresh all30-profile comparisons and
full host/section checks; batch normal-IRQ VICE after meaningful measured output.
No projected improvement was used for admission; the actual results follow.


## Actual measured results

All 30 calling profiles have fresh 7,070 Peddle calls per compiler. One improves;
29 are exact, including every stack profile and all six explicit real-call
static/stack profiles. All per-case deltas are retained; no measured regression.

| Profile | PRG bytes | Protocol cycles | Working RAM | HW peak |
|---|---:|---:|---:|---:|
| Static byte branch |242→230|1135288→1030798|17→16|4→4|
| Stack byte branch control |267→267|1476812→1476812|15→15|6→6|

The changed profile is9.20% faster,12PRG bytes smaller and uses one fewer ordinary
working byte. Eleven native code bytes and the one-byte scalar allocation are
removed. All ZP byte sets, software-stack written/reserved budgets and hardware
peaks remain equal across all30 profiles. Fresh24 real-call witnesses retain160
actual complete typed helper entries; none of those six explicit call images
changes. This is a workload result, not a compiler-wide rate or ABI-only ranking.

The corpus expands from350 to352 images with two first-class literal runtime
fixtures. All350 retained images are exact. New static fixture2159→2147B/
78655→71565cycles/17→16working B; new stack control2197B/100112cycles/15working B
is exact. Each has16 independent literal wrapping-byte expectations over volatile
RAM inputs, threshold/sign/carry edges and zero/255 trip counts. The static helper
is private and inlined under existing policy; the stack helper is an actual
callconv(.stack) callee. Both drivers have explicit static interfaces. Do not
misrepresent this as equal helper-inlining policy; six separate retained
explicit real-call examples cover actual helper JSRs in both conventions.

All106 prior source artifacts stay unchanged;108 are now archived.103 module/
placement PRGs and818 sidecars remain exact. Original R137321-input cumulative
history remains−6156B/−106917cycles, separately from calling profiles and added
fixtures. No original/prior baseline or growth is hidden.

## Executed verification

* Six feature tests and full1497 Zig tests pass, plus14 report/4 byte/4 real-call
  tests. Positive mutable/full-value selection and negative A/X observers,
  returned X, roots/widths, dynamic definitions, aliases, source RAM carriers,
  unknowns, backwards edges and nested logical ownership are included. New
  module tests have an explicit root import; a filtered run that discovers only
  the common three import tests is not a feature test result.
* Full host237 pass/571 compile-fail/9 runtime-fail/109 smoke and74 section
  fixtures pass. All source validation/unsupported and unused diagnostics stay
  in the original full frontend.352 corpus+30 profile emissions use the actual
  ordinary normal-CLI executable, never a QA compiler entry point.
*256 actual backend-selected native kernels pass12648448 pairs. All256 constant
  bytes occur in each of the three assignment roles, with all256 state bytes,
  all three complete selector paths and every64 C/Z/I/D/V/N setting plus raw-P
  supplements; incoming A/X/Y are derived and SP rotates among16/127/241/249.
  Actual ADC A/P/Y/SP is observed before later flag kills, preserving full NMOS
  decimal/invalid-byte evidence separately from source binary semantics. Raw
  endpoint CPU, ordinary reads, hardware/live stack and actual defining-edge
  assignment lists match. Binary sum/C/V/N/Z has an independent oracle. The
  source contract is still binary; no new decimal-language promise is made.
  These are not all-register/SP Cartesian cases or complete source executions.
* Two exact complete-source image pairs pass163840 cases (81920 per family): all
  seed/count bytes with a derived selector plus eight seed/count edges/all256
  selectors. Profile P24/SPf7 and source D-clear; the literal fixture executes
  actual run through a real external JSR/RTS with derived incoming registers/
  C/Z/I/V/N and four rotating SP.491520 raw physical entry/return boundaries and
  all complete original parameter bytes match.52802560 actual source values,
  including32281600 actual selected assignments, match independently expected
  counts and bytes.296458240 retained operand RAM events, corresponding complete
  RAM and live caller stack match. Only the exactly proved old one-byte scalar
  object disappears: every old write and sole ADC read is checked. Hardware
  journals validate actual encoded JSR return bytes before comparing callsite
  identities; no spill/idle exception or CPU/source substitution is used.
  Normal code fetch/prefetch/dummy cycles are distinct from ordinary source RAM
  operands. Not every three-byte tuple/all CPU state/internal X is compared.
* Every257 changed-profile cases has actual opcode/cycle traces reproducing the
  saved timing/instruction counts. Exact gain per call is6*count+4*overrides
  cycles and count+overrides instructions, where overrides independently counts
  selectors below160. Branch/indexed extra cycles remain identical. Total−104490
  cycles/−19985 instructions comes from the actual selected-byte recipe.
* Independent exact-assembly audit proves unchanged source markers have no later
  same-PC labels that could bypass them. Changed scalar markers have native
  defining-instruction guards. Four faults reject: unconditional skipped-join
  events in BOTH phases, wrong new value carrier, wrong full parameter address
  and wrong retained RAM identity. The first fault would pass simple old/new
  value equality, so independent assignment-count/path oracles are essential.
*46 normal-IRQ VICE cases/8steps pass: changed byte profile, its stack control,
  and both new literal fixtures. All original native code/data stay exact; only
  same-width BASIC SYS2061→8192 selects an external harness at$2000. The fixtures
  exceed$1000, so that older wrapper address would overlap them. Actual full
  three-byte parameter cells, source-defined stack SP/FP/base and real JSR/RTS
  are used. Host-only test6502 fixture mains are not executed in VICE.

Initial QA kernels with PHP/PLP were conservatively declined by the existing
image/domain proof. That protection was not relaxed for a test. Native kernels
instead retain their ordinary admitted tail and observe real ADC flags directly
before the following actual flag definitions. Native builds use fresh candidates,
promote only on success and bind source/executable hashes. No stale executable
or weakened production guard supplies proof.

Pinned Oscar64 native liveness/register-selection and Prog8 extra-register-load/
Y-modification cleanup provide the target-aware lesson: use an actually free byte
register with precise flag/source/call effects. There is no new competitor run.
Current measurements remain against the saved compiler, with explicit calling
and memory policies.

## Next native opportunity

The promoted byte-branch loop still reloads its ordinary captured input into A.
The first load follows STA of that same input from A, with only the new LDX and
source publication intervening. The else-arm load follows CMP/BCS, which preserve
A; every incoming path holds the same captured byte. This suggests general CFG
ordinary-RAM load availability, not another source-specific select matcher.

Audit actual predecessors, register writes and all possible memory aliases. Prove
the loaded register already equals that exact byte on every incoming path, then
prove removed N/Z dead against all retained removals/source events. Preserve
volatile/MMIO reads, full call/return state, widths and actual parameter cells.
Use real source-aware CFG paths and canonical ordinary storage; avoid inferred
call-preservation or deleting reads just from source names. Start with an actual
all-image census and small tests, then measure all30 profiles/352 inputs. This
next pass is not implemented or timed here. Wider word/array/pointer loops remain
important broader targets for the overall Oscar64/Prog8 goal.
