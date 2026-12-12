# R27 capture storage strategy: dead stores first, byte packing later

Read-only census/design, using frozen R25 artifacts. No narrowing or dead-store
implementation, generated after binaries, or achieved size/cycle improvement is
claimed. The intervening R26 cross-cell alias correction takes precedence over
every textual candidate count below.

## Priority and scope

Prefer removing **write-only private capture stores**, then letting R26 prune
their now-unreferenced words. A surviving byte-sized capture can often disappear
entirely rather than merely shrink from two bytes to one. This removes CPU stores
without changing registers or flags, as well as removing storage/claims later.
Keep byte packing as a subsequent fallback for captures whose low byte is read.

Both operations concern only canonical compiler-owned `zeropage_call_arg_N`
storage. Formal/source parameter cells, return/local storage, exported ABI
frames, public/module storage and other scratch families remain unchanged.
Module images, all placements and retained ASM use the existing conservative
gates. No new syntax or compiler flag is proposed.

## Frozen R25 inventory

Resolved all 288 report records to frozen PRGs under
`build/opt-after/round25/artifacts/` (282) and `comparison/` (six), verifying every
PRG SHA against `AgentWorking/optimization/round25-after.jsonl`. Shared
`build/emu` was not used. Final assembly has resident `.word 0` definitions or
two-byte allocated scratch aliases identified by matching map claims. The latter
represent pre-ZP words; an alias in final assembly is not itself an admission
proof for a pre-ZP rewrite.

| Textual classification | Resident words | Allocated ZP words | Total |
| --- | ---: | ---: | ---: |
| No symbolic uses; R26 category | 94 | 0 | 94 |
| Live low-byte-only uses | 189 | 15 | 204 |
| Actual high-byte uses | 13 | 4 | 17 |
| All captures | 296 | 19 | 315 |

The first inventory deliberately precedes strict alias/ownership filtering.
Excluding 13 retained-ASM images and three placement images leaves 272 images
with 284 captures: 94 unused resident words, 183 low-byte-only captures and seven
high-byte captures. The **183 are an upper bound**, not accepted candidates:
R26's corrected canonical, same-domain, uniqueness, object-bound and family
escape guards have not been executed for this census.

| Low-byte-only upper bound after those obvious gates | Resident | ZP | Total |
| --- | ---: | ---: | ---: |
| Write-only, all uses STA/STX/STY | 134 | 12 | 146 |
| At least one actual low-byte read | 34 | 3 | 37 |
| Total | 168 | 15 | 183 |

All **actual** write-only references in this inventory are STA; no STX/STY or
RMW is being disguised as a store-only use. The 146 write-only captures occur
across 93 images (85 resident-only, eight ZP). Their static stores are:

| Upper-bound footprint | Instructions | Instruction bytes | Slot bytes |
| --- | ---: | ---: | ---: |
| Resident capture stores | 507 STA | 1,521 | 268 resident bytes |
| ZP capture stores | 164 STA | 328 | 24 ZP bytes |

This is a prospective 1,849 code bytes plus 268 resident slot bytes **summed
across independent corpus images**, before the stronger safety guard and actual
assembly. It is not a 2,117-byte reduction in one application. ZP storage is
reported separately; snapshot/helper changes are additional, unmeasured effects.

Representative write-only rows:

| Source | Slots | Static stores |
| --- | --- | ---: |
| `integration/tictactoe_core.zp64` | 0, 1 resident | 11 + 62 |
| `optimization_reference/scalars_tictactoe_core.zp64` | 0, 1 ZP | 11 + 62 |
| `optimization_reference/zero_page_tictactoe_core.zp64` | 0, 1 ZP | 11 + 62 |
| `parity/unit_lowering/optimization_shifts.zp64` | 0, 1 resident | 16 + 8 |
| `parity/unit_lowering/optimization_switch_results.zp64` | 0 resident | 20 |
| `parity/calls/broad_language_parity_extra.zp64` | 0, 1, 2, 5 resident | 17 |
| `parity/control/loops_calls_conditions_extra.zp64` | 0, 1, 2, 7 resident | 16 |
| `smoke/nested_calls.zp64` | 2, 3, 4, 6 resident | 11 |

Paths in that table are below `tests/fixtures/emu/lang/pass/`, except the final
row, which is below `tests/fixtures/emu/`.

### Core execution sampling

Read-only Peddle execution of the existing frozen core variants checked all 43
test hooks and counted only direct capture stores whose PCs belong to source
function code sections. Runtime entry/initialization/snapshot stores were
excluded. Capture zero executed 311 stores and capture one 1,428: **1,739 source
stores, with zero source-function reads**, in each variant.

| Existing artifact | Existing cycles to pass | Nominal removable STA cycles |
| --- | ---: | ---: |
| Default integration core | 586,022 | 6,956 (four each) |
| `.scalars` core | 569,257 | 5,217 (three each) |
| `.scratch` zero-page core | 583,592 | 5,217 (three each) |

These are costs of executed existing instructions, **not measured before/after
speedups**. Removing the 73 static stores would project 219 code bytes plus four
resident slot bytes in the default core, or 146 code bytes and four freed ZP
bytes in each configured core, if every stronger guard admits the cells.
Alignment, branch page crossings, allocator ordering and lifecycle costs must
be measured on actual after artifacts.

Core PRG hashes, respectively:

- `c8d54abc997c0ceab51956812e304ba081d0b97826427a78b6054750dbae78d2`
- `ce7ad5af4058af5374b4cf2f4cc43e075461b9e4f623d021cbb8bed18a90edff`
- `048e4c7873b116d1b03455310932242ed5e438bc0c9d1458a1f4b04fc783a44f`

## Proposed dead-store proof and shared facts

Reuse the **corrected R26 family guard**, not a second weaker token scanner.
Expose a common read-only capture analysis/fact API before introducing the new
selection pass. Facts should identify exact definition/data lines, canonical
object/frame/domain, aliases, global symbolic uses and their actual instruction
lines/byte offsets. A consumer must receive the family safety result and reasons;
it must not infer safety merely from an empty list of own-name reads.

For one uniquely defined canonical `.word 0`, require every actual reference to
either byte to be a recognized direct STA/STX/STY at offset zero or one. Any
read, RMW, control use, address/immediate/data/alias escape, index/indirect access,
unknown syntax, duplicate or ambiguous definition keeps the capture. Retain
R26's neighbor/object-extent checks: `capture0+2`, `capture1-1`, an aliased
`other_scratch+2` and out-of-object source-frame accesses can observe a different
capture without using its own spelling. Count uses case-insensitively under the
pinned 64tass invocation. A family/domain rejection keeps every affected store
and cell. Do not infer an arbitrary global pointer no-alias theorem.

Only remove those accepted CPU store instruction lines. STA/STX/STY leave A/X/Y,
SP and physical flags untouched. Do not remove or reorder producer expressions,
calls, volatile reads, scalar conversions, parameter copies or formal callee
stores. Run R26 afterward to remove the now-unused capture label/word and before
ZP allocation, so dead cells never acquire claims or initialization/restoration.
An optional later CFG cleanup can remove newly dead *pure* register setup under
its existing all-path proof; do not silently add expression DCE to this slice.

Capture labels are shared globally by depth/index. One slot can serve byte,
word, pointer and nested call sites throughout an application. Merge every use
at every site before selection. An unused high byte in one call is insufficient
if a different call still stores/loads it. Public/configured word calls keep
their actual high-byte staging and formal ABI. Software-stack frame-local slots
with similar source names are not these global compiler definitions.

Compiler-private capture addresses are not a stable source/foreign ABI. Source
objects and ordinary pointers retain their valid-object/owned-memory contract;
symbolically exposed captures or neighboring scratch are pinned. Unknown raw
pointers to old compiler-private physical addresses cannot be declared safe by
this analysis. Keep this boundary explicit, as in the corrected R26 design, and
do not hide source-object or broad RAM differences in native verification.

## Actual high-byte references: do not narrow/delete these

Seven captures remain after the obvious image gates; every one has both STX
and LDA of `+1`:

| Source suffix | Slot | Storage | High stores / reads |
| --- | ---: | --- | ---: |
| `optimization_reference/oscar64_short_scalar_calls.zp64` | 0 | resident | 3 / 3 |
| `optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 0 | ZP | 3 / 3 |
| `optimization_reference/scalars_private_aos.zp64` | 0 | ZP | 2 / 2 |
| `optimization_reference/scalars_typed_calls.zp64` | 0 | ZP | 3 / 3 |
| `optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 0 | ZP | 3 / 3 |
| `parity/scalars/u16_math.zp64` | 0 | resident | 1 / 1 |
| `parity/unit_lowering/optimization_general_multiply.zp64` | 0 | resident | 1 / 1 |

The ten additional ungated high-byte captures are in balanced/high-level buffered
hello (one each), standard/idiomatic sample TicTacToe (two each), loop-ranges
(one), pointer-alias-barriers (two) and value-cleanup (one). Their ASM/placement
barriers and actual high reads both prevent treating them as byte captures.

## Width fallback and lifecycle accounting

After accepted dead-store pruning, the initial textual upper bound leaves 37
read-needed byte captures: 34 resident and three ZP. All remaining uses must be
known direct **offset zero** byte operations, not merely load/store mnemonics.
NMOS ADC/SBC/logical/compare/BIT and byte RMW operate on one memory byte; a
word operation expressed as a low/high pair is rejected by the high reference.
Unknown modes, address/index/indirect/data/ASM/public exposure or aliases keep
the word. Change only the canonical `.word 0` to `.byte 0`; keep every instruction
and label, with a full-program merged width proof. Existing Plan/map support
one/two-byte scratch claims already, but claims/init/restore must be regenerated.

Resident packing projects one data byte per admitted cell (at most 34 in this
filtered read-needed subset). Packing an already-ZP cell saves no corresponding
resident data directive: it was already removed. Instead it frees one ZP byte;
all 15 byte-only ZP claims in the original inventory currently lie in restored
BASIC workspace. Same-claim-set projections therefore shrink snapshot storage
by one byte per packed cell, or two per entirely removed word. The 12 write-only
ZP claims would free 24 such bytes across eight images. Newly admitted spill
candidates may consume freed capacity, so net owned/restored changes are not
guaranteed to equal the local reduction.

Benefit-per-byte sorting changes when a cell shrinks, and first-fit packing can
move other private claims. Initialization and snapshot/restore use size-based
straight-line/loop thresholds; helper code/cycles are nonlinear. Report resident
data, executable code, snapshot buffer, owned ZP, restored ZP, entry and exit
costs separately. Do not turn a byte-count projection into a speed claim.

## Native coverage and checkpoint requirements

The 11 frozen R25 native files contain 26 global captures: eight low-byte-only
ZP captures, nine high-byte captures and nine unused resident words. Five of the
eight byte-only captures are write-only (16 static STAs): `mixed` slot one and
`call_argument_resident` / `call_argument_values` slots one/two. The other three
have actual low reads: `mixed` slot zero, alias slot one and nested slot two.
All eight byte-only claims currently restore their BASIC bytes. Module and ASM
controls remain excluded, and boundary/nested word slots with high reads stay.
PRG and assembly hashes were checked against the frozen native provenance.

Add tests before integration for cross-cell offsets/aliases, case variants,
neighbor scratch escapes, shared depth/index reuse with one word reader, direct
byte read versus RMW, public/ABI/module/placement/ASM controls and allocator
cleanup. Native QA must compare exact AXYP/SP, all source objects, ordered reads,
named pointer identity, reservations and actual entry/normal restoration. Check
the former capture low/high bytes only under the proved private-storage contract;
never mask whole frames/RAM. Include calls, nested effects, word/pointer/enum/bool
values, decimal machine cases and repeated entry with seeded BASIC workspace.

R26 must be accepted first; pin its same-source compiler/artifacts before R27.
The data here remains an R25 opportunity census, not the R27 baseline or a
substitute for running the corrected family guard and full behavior gates.

Inventory provenance:

- R25 report SHA: `db5f86c161149b4554e35527503a9135745ca8c071a379de089d40284f959afa`.
- Native provenance SHA: `1006979fb59b123accf47048952c21dd3e8662ab259b7fc29b4362a9cede09af`.
- Assembly census digest:
  `05909e5ff45e9e21ac5de9e88f89f1efb1f79d65a8b327f93edfb559edfc503a`;
  SHA-256 of newline-joined, source-sorted tab triples
  `(source, frozen assembly path, assembly SHA-256)` for all 288 images.
