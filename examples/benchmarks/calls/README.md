# Runtime-input calling benchmarks

`word_sum_{static,stack}.zp64` and `word_expression_{static,stack}.zp64`
are additive full-width profiles. Each iteration makes three `workload_mix`
calls, directly and through `workload_adjust`. Their explicit static/stack
conventions keep actual parameter entries; the stack leaf receives two real
frame bases. `scripts/run_word_context_calibration.py --compiler PATH --library
PEDDLE_LIBRARY --output DIRECTORY` runs 224 inputs per image, independent closed
recurrence oracles, and strict complete call/parameter/return traces. Use
`--reference PRIOR/measurements.json` for unchanged-input comparisons.

R276 reduces these stack PRGs 440→436 and 487→479 bytes, and measured cycles
5,159,680→4,967,872 (3.72%) and 8,324,288→7,940,672 (4.61%). Static controls stay
exact. Resident working RAM, 256-byte arenas and allocated software peaks stay
unchanged. The sum profile's hardware peak grows 8→9 bytes; expression stays
10. These are separate workloads, not cumulative percentages or application
speed claims. See [R276 evidence](../../../AgentWorking/RELATIVE_WORD_TRANSPORT_R276.md).

The additional [explicit real-call pairs](real_calls/README.md) retain native
static/stack parameter calls in branch, leaf and nested workloads. Measure them
separately with `scripts/run_real_call_calibration.py`; keep the original
private-helper profiles below for inlining and whole-program optimization.

The branching, leaf and nested applications each have static and software-stack
variants. Unannotated kernel helpers use the normal static convention; stack
variants annotate the same helpers with `callconv(.stack)`. Drivers remain
static. `benchmark` explicitly declares its static ABI so its entry is retained.
Optimizers remain free to optimize private helpers under their normal rules.

Each PRG reads a little-endian seed at `$C100`. Branching also reads a starting
sample at `$C102` and a byte loop count at `$C103`. Leaf and nested read their
byte count at `$C102`. The result is a little-endian word at `$C110`. These are
ordinary RAM protocol ports, not interactive demos or I/O timing tests. Nested
counts vary because its doubling recurrence discards the seed after 16 rounds;
a single fixed long count would be a weak optimization benchmark.

The main application's `memory` declaration bounds the resident image below
`$C000`, below the ports. Stack variants reserve `$C800–$C8FF`. No optimization
CLI flags select ZeroPage memory/ABI behavior. Comparisons retain the source
policies, actual image extents, ZP touches, working storage and stack writes.

Run from the repository root:

```sh
python3 scripts/run_call_calibration.py --zeropage-only --output build/calls-local
```

The runner resolves `ZEROPAGE_TEST_COMPILER` or uses `zig-out/bin/zp64c`.
`ZEROPAGE_64TASS`, `CXX`, `ZEROPAGE_CALIBRATION_LIBRARY` and `ZEROPAGE_JAVA` can
select tools explicitly. Host executables otherwise resolve from the sibling
`../zeropage-tooling/bin` then PATH. A missing native library is built from
`tests/perf/call_calibration_peddle.cpp` and the vendored Peddle CPU.

The full pinned comparison additionally uses the recorded Oscar64 executable,
headers and Prog8 jar in `../sidetris-compiler-comparison/TOOLCHAINS.json`:

```sh
ZEROPAGE_JAVA=/opt/homebrew/opt/openjdk@21/bin/java \
  python3 scripts/run_call_calibration.py --output build/calls-comparison
```

The six ZeroPage images and independent integer oracles pass before counterpart
compilation starts. C and Prog8 sources are in `examples/comparison/calls/`.
Oscar64 uses native `-Os` and `-O3`, with only the benchmark entry marked
`__noinline`; Prog8 uses basicsafe, stock and no_sysinit. Timings cover the
named benchmark through its RTS. Fixed launcher ROM shims are allowed only
outside that interval. Results include complete per-input observations and
memory traces. This is flat CPU calibration, not VIC/CIA/ROM timing.

Read checks require result-relevant input bytes. A zero-trip branch need not
read its unused sample, and sufficiently many nested doublings erase seed
bits. Inputs remain read-only, all result bytes must be written during timing,
and caller-stack, port and software-stack boundaries are checked. The matrix
does not certify volatile-I/O language semantics across compilers.

Use a new output directory for a different compiler. Sources are generated
deterministically by `scripts/prepare_call_calibration.py`; the runner requires
them to match before building. Inspect intentional edits before regenerating.
The R151 record also contains controls that omit only the explicit benchmark
convention. This reveals broad ABI-policy optimization gates in ZeroPage;
source-policy differences are reported separately from compiler improvements.

[Measured results and limits](../../../AgentWorking/CALLING_CALIBRATION_R151.md)

R157 measures both conventions against the frozen R156 compiler. Static
branching/leaf/nested now use 329/263/377-byte PRGs and 1.17%/1.55%/0% fewer
cycles this round. Stack variants match R156; their direct slot/literal path
was already specialized. Dedicated complex/recursive stack probes exercise
the new general-expression path. RAM, ZP and stack footprints match.
The separate default-entry controls remain separate.
[Current results and proof](../../../AgentWorking/WORD_LOW_ZERO_R157.md)
record all six rows, cumulative results, boundary checks and limitations.

The verification tools reject Python `-O`, which disables their assertions.

The separate `expression_static.zp64` / `expression_stack.zp64` pair measures
`(state + input) + 0x8103`, exposing literal staging after an ordinary expression.
It shares the leaf recurrence and independent oracle, but has its own source
profile and history. Run both conventions with:

```sh
python3 scripts/run_expression_calibration.py --output build/expressions-local
```

R158 reduces this stack profile from 328 to 310 PRG bytes and 2,071,385 to
1,706,905 cycles across 225 calls (17.6%). Its hardware peak falls 8 → 6 bytes,
and software-stack written high-water falls 6 → 4 bytes. The six-byte frame
and 256-byte arena remain allocated; resident working storage stays 19 bytes.
The static expression profile stays 247 bytes / 1,127,045 cycles. All twelve
original primary/default-entry profiles match R157. Keep each family paired
against its own source/compiler baseline when comparing future optimizations.
[R158 results and verification](../../../AgentWorking/STACK_LITERAL_EXPRESSIONS_R158.md)


R159 keeps the expression-chain stack PRG and cycle counts while reducing its
allocated helper frame from six to five bytes. Four source parameter bytes are
still written, one inner-operation scratch byte remains, and the reserved arena
stays 256 bytes. The static expression pair and all twelve original profiles
retain their previous sizes/costs. Separate recursive probes reduce live stack
42 → 34 bytes; targeted shared-helper address conflicts and their speed costs
are recorded explicitly in
[the R159 measurements](../../../AgentWorking/STACK_LITERAL_ALLOCATION_R159.md).


R160's immediate literal-left subtraction keeps these fourteen profile images
and costs. Its separately retained R159 mixed-helper source recovers the word
callee's fixed address: five word wrappers save eight cycles, and the reverse
wrapper saves 38. Raw callee flags, recursive reverse expressions and additional
indexed page boundaries are checked independently. See
[the R160 report](../../../AgentWorking/STACK_REVERSE_LITERAL_R160.md) for the
source-family scopes; these are not gains in the older leaf/branch/nested rows.


R161 extends byte-bound induction beside fixed private stack accesses. The
original stack leaf saves 326 → 304 bytes / 1,974,905 → 1,694,385 cycles
(14.20%); the separate expression stack saves 310 → 288 bytes /
1,706,905 → 1,426,385 cycles (16.44%). The default-entry stack leaf gains the
same 22 bytes / 280,520 cycles. All static counterparts and the original
branch/nested stack examples retain their costs. Source frames, arena capacity,
written high-water, data/ZP claims and hardware peaks stay unchanged. Exact-fit
page-crossing arenas and both software-pointer pairs are checked with the
source-role Peddle harness. See [R161](../../../AgentWorking/MIXED_INDUCTION_R161.md)
for the full matrix and immutable pre/prior-round history.


R162 forwards available byte values through fixed private software-arena cells.
Original stack branch/leaf/nested now use 353/295/534 bytes and
1,696,613/1,692,135/5,405,775 cycles. The nested row gains 27 bytes / 4.57%
cycles over R161; matching static rows remain byte-identical. Expression stack
is 279 bytes / 1,424,135 cycles; its static counterpart stays unchanged. All
source data, stack allocations/peaks, arena reservations and ZP claims match.
[The R162 report](../../../AgentWorking/STACK_REGISTER_VALUES_R162.md) includes
both conventions, exact-fit/overflow checks, raw callee flags, compiler costs
and two separately traced three-cycle page-crossing regressions in the broader
corpus. Original sources and competitor profiles have not been replaced.


R163 extends byte-bound induction through actual proved software-stack pointer
and saved-link packets. Original nested stack is 512 bytes / 5,125,671 cycles,
saving 22 bytes / 5.18% over R162. The other thirteen primary/default/expression
profiles and all memory/stack footprints retain their costs. All benchmarks
remain paired by calling convention and source family. A separate mixed-caller
proof checks the same nested computation through both static and active-stack
contexts; it supplements the original matrix. [R163 results](../../../AgentWorking/STACK_POINTER_INDUCTION_R163.md)
include 4,808,704 native pairs, exact-fit/overflow behavior and compiler costs.


R164 removes only proved-safe private stack-capacity packets whose CPU outputs
are dead. Original nested stack is 489 bytes / 4,922,295 cycles, saving 23 bytes
and 3.97% over R163. Other thirteen primary/default/expression profiles and all
memory/stack footprints retain their costs. Both limit forms, exact-fit/spare/
overflow and ambiguous callers are checked; original sources stay paired by
calling convention. [R164 evidence](../../../AgentWorking/STACK_GUARD_ELISION_R164.md)
records 4,947,968 native pairs, compiler cost and unchanged public/module controls.


R165 specializes proved fixed private stack accesses and removes only dead Y
setup. Primary stack branch/nested now use 352/485 bytes and 1,660,313/4,579,767
cycles, improving 2.14%/6.96% over R164; leaf retains 295 bytes / 1,692,135 cycles.
All static rows, expression pairs and memory/stack footprints match. Default-entry
stack controls show the same gains. Both calling conventions remain mandatory
in size/performance analysis. The full 344-image corpus includes a 23-byte smaller
word comparison that is 129 cycles slower due to branch-page placement; it is
retained in [R165 evidence](../../../AgentWorking/STACK_FIXED_ACCESS_R165.md).


R166 folds exact private SP/FP pointer arithmetic. Primary/default-entry nested
stack falls 485 → 472 bytes and 4,579,767 → 4,365,687 cycles (4.67% fewer).
Other static/stack and expression controls, data/ZP/arena/stack footprints match.
Both pointer stores and demanded flags remain. Fourteen corpus examples save
486 bytes / 2,213 cycles, with no new regressions. The prior slow comparison
recovers 288 cycles, independently traced to instruction and page-placement
changes. [R166 evidence](../../../AgentWorking/STACK_POINTER_CONSTANTS_R166.md)
retains original sources and complete before/after analysis for both conventions.


R167 keeps every image size and label address while replacing proved SP/FP byte
loads with equal-width immediates. Primary/default stack branch/leaf/nested use
352/295/472 bytes and 1,636,113/1,670,695/4,301,463 cycles (another
1.46%/1.27%/1.47% gain). Expression stack retains 279 bytes and improves to
1,402,695 cycles; static rows match. Timed leaf/expression ZP coverage falls six
→ four bytes, while all six lifecycle cells, reservations and other memory/stack
footprints remain. [R167 evidence](../../../AgentWorking/STACK_POINTER_LOADS_R167.md)
records the expanded source-valid/exported caller controls and host costs.


R168 commutes word additions while retaining stores and lowers self-adds to
ASL/ROL only with dead-overflow proof. Primary static leaf/nested now use 257/355
bytes and 1,277,125/2,731,029 cycles (6.29%/9.89% faster); stack leaf/nested use
289/450 bytes and 1,584,935/4,001,976 cycles (5.13%/6.96% faster). Each leaf loses
six bytes, each nested twenty-two. Branch and expression controls match. Loaded
code shrinks; data/frames/arena/ZP/stack footprints match. Stack nested adds one
branch-page cycle per call while saving 28 per iteration, so count-zero cases
are +1 cycle. [R168 evidence](../../../AgentWorking/WORD_ADD_PACKETS_R168.md)
records all fourteen profiles, traces, exported ABI controls and 7.58 million
paired Peddle checks. Both conventions remain in performance and size analysis.


R169 forwards agreed private arena load values. Nested stack improves another
2.67%, from 450/4,001,976 to 445 bytes/3,894,936 cycles; default-entry stack
matches. All other thirteen profiles and RAM/ZP/arena/stack footprints remain.
Corpus 24/344 saves 287 bytes / 1,391 cycles. Both conventions retain original
source hashes and full performance/size analysis. Two supplemental zero-count
boundary placements add one traced branch-page cycle; primary timing has no
new page penalty. [R169 evidence](../../../AgentWorking/ARENA_LOAD_VALUES_R169.md)
records 11.92 million Peddle pairs and preserved exported caller controls.


R170 extends value agreement to ordinary managed static cells. Static nested
now uses 353 bytes / 2,688,213 cycles (another 1.57% gain). Stack branch/leaf/
nested use 346/285/441 bytes and 1,633,029/1,583,135/3,893,136 cycles, saving
8–12 driver cycles per call. Default static nested uses 321 / 2,743,437;
expression stack 275 / 1,400,895. Original fourteen source hashes, all stores,
RAM/ZP/arena/stack allocations and public controls remain. Corpus45/344 saves
525 bytes / 1,439 cycles with no measured regression. [R170 evidence](../../../AgentWorking/MANAGED_LOAD_VALUES_R170.md)
records full static/stack size and performance analysis and host compile costs.


R171 removes proved write-only private static local publications while retaining
all CPU producers, allocations and interfaces. Primary static leaf/nested now
use 251/323 bytes and 1,191,365/2,260,053 cycles (6.72%/15.93% faster); branch and
all stack/expression images match. Default static nested gets 315/2,657,805,
only the six-byte / 3.12% gain. Working RAM and stack/ZP reservations remain;
timed distinct resident write coverage falls 24→22 / 34→28 for primary leaf/nested.
Corpus 28/344 saves 372 bytes / 876 cycles. [R171 evidence](../../../AgentWorking/PRIVATE_LOCAL_STORES_R171.md)
keeps all fourteen original profiles, source-value mutations, branch-edge proof,
exact caller/return state, page traces and host costs. No competitor was rebuilt.

R172 removes unread private arena local stores. Stack leaf is 279 bytes /
1,497,375 cycles (5.42% fewer cycles), nested 411 / 3,464,976 (11.00% fewer);
default-entry stack variants have the same gains. Static and expression-chain
controls are unchanged. Stack leaf/nested written high-water falls 6→4 / 19→17;
allocated 7/20 and reserved 256 remain. [R172 evidence](../../../AgentWorking/PRIVATE_ARENA_STORES_R172.md)
keeps all fourteen original source profiles and independently validates actual
active source frames and logical local values.

R173 reclaims static scalar allocations already proved unread. Primary static
leaf is 249 bytes / working RAM 23, nested 317 / 29 (savings 2 and 6 bytes).
Default static nested is 313 / 27 (savings 2). Every benchmark cycle count and
all stack/expression profiles remain unchanged. [R173 evidence](../../../AgentWorking/PRIVATE_STATIC_STORAGE_R173.md)
checks each retained allocation and distinguishes logical cells from physical
symbols, without a broad RAM mask.

R174's proved zero-high shift saves one byte in each nested profile. Primary
static nested is 316 bytes / 2,208,565 cycles (2.28% fewer); stack nested
410 / 3,413,488 (1.49%). Both matrices save 51,488 cycles; default nested variants
have the same cycle savings. Every branch/leaf/expression control and all target
RAM/stack/ZP costs remain. [R174 evidence](../../../AgentWorking/ZERO_HIGH_SHIFTS_R174.md)
separates fresh changed-image executions from exact unchanged-image oracle
transfers and accounts for the new branch timing independently.


R175 adds `public_shift_static.zp64` and `public_shift_stack.zp64` as
supplementary real-source benchmark pairs. The latter passes a byte on the
software stack through a private bridge to the same exported static arithmetic
kernel; direct stack shifts/exported stack functions remain unsupported.
Public-entry mean cycles improve52→49.5 (4.81%) and293→290.5 (0.85%). PRGs124/319B,
working RAM9/12B, hardware peaks1/5B and live software allocation0/3B are unchanged;
the bridge reserves256B. Whole-main timing includes initialization/output and is
reported separately. Original fourteen profiles remain unchanged. Corpus7/344
saves91cycles/0B. [R175 evidence](../../../AgentWorking/STACK_PRESERVING_SHIFTS_R175.md)
includes exhaustive public parameters/caller prefixes, exact-fit/overflow,
physical hardware stack/bus equality, all memory costs and focused VICE. These
source pairs remain part of subsequent size/performance analyses.


R176 removes only a proved redundant owned scratch reload. The supplementary
public static/stack bridge PRGs shrink124→121 /319→316B and public-entry means
improve49.5→45.5 /290.5→286.5cycles (8.08%/1.38%). Whole-main costs are164.5/421.5cy,
reported separately. RAM9/12B, hardware peaks and software arena footprints
remain unchanged. Original14 images match R175; corpus1/344 saves6B/8cy with no
regression. [R176 evidence](../../../AgentWorking/SCRATCH_RELOADS_R176.md) includes
actual callers, source values, exact-fit/overflow, raw flags and every hardware
stack access with precise actual-JSR return identities.


R177 adds bounded_shift_static.zp64 / bounded_shift_stack.zp64: runtime byte
masking followed by word scaling, with live return flags. The software-stack
parameter path bridges to the same exported static arithmetic helper. Paired
R176/R177 sources shrink123→120 /318→315B; direct means50→44 /291→285cy
(12%/2.06%). Whole-main169→163 /426→420cy. Working RAM9/12B, HW peaks1/5B
(direct) or5/9B (whole-main), live software0/3B and reserved0/256B are unchanged.
Earlier public and original14 profiles match. Corpus7/344 saves45B/76cy without
regressions. [R177 evidence](../../../AgentWorking/BOUNDED_SHIFTS_R177.md) includes
all full-caller, prefix, overflow, live-flag and physical stack-access proofs.
All four public source examples remain in later performance/size comparisons.


R178 adds word_bounded_shift_static.zp64 / word_bounded_shift_stack.zp64 to
exercise all65536 u16 arguments. Static helper52→46cy and135→132B; stack bridge
320→314cy and346→343B. The previous masked byte pair improves44→38 /285→279cy,
120→116 /315→311B. Whole-main byte157/414cy, word187/471cy. Working RAM remains
9/12B for byte,10/14B for word; live software0/3B or0/4B, stack reserves256B;
all paired HW/ZP footprints match. Earlier public and original14 profiles match,
as does corpus344. [R178 evidence](../../../AgentWorking/ZERO_HIGH_MASKS_R178.md)
includes full source/caller/boundary/flags/stack-event proof, twenty archived
source inputs and new instruction profiles guiding the next original-code pass.
All six supplementary sources remain in later performance/size comparisons.


R179 removes unread backing for a genuinely fully inlined private static
parameter. Original static leaf249→241B,1,191,365→1,105,605 aggregate protocol
cycles (7.20% fewer), working RAM23→21B. Default-entry static leaf improves6.76%
and nested3.29%, both8B smaller/2B less RAM. Other original profiles, all stack
variants and all six public supplementary examples remain unchanged. Every
changed case saves8cy/iteration with no page effect. [R179 evidence](../../../AgentWorking/PRIVATE_INLINE_PARAMETERS_R179.md)
records typed caller publications, full source/hardware/RAM checks, distinct
fresh versus transferred domains, source copies and all paired size/memory costs.


R180 uses actual all-caller facts to omit private callee entry loads. Static
branch329→326B,1,520,053→1,471,653cy (3.184% fewer); static nested316→314B,
2,208,565→2,187,157cy (0.969%). Default-entry counterparts improve3.270%/0.849%.
All stack/expression controls and six public sources remain unchanged. RAM,
software reservations, hardware/software peaks and ZP footprints agree. Each
changed case saves4/2cy per branch/nested invocation, with no page effect in
these protocols. [R180 evidence](../../../AgentWorking/PRIVATE_ENTRY_LOADS_R180.md)
retains original source copies, full call/source/HW proofs and explicit fresh
versus identical-image domains; no new competitor comparison is claimed.


R181 follows caller-available bytes through every private branch path. Original
static branch326→314B,1,471,653→1,387,169cy (5.741% fewer); default-entry static
branch265→262B,1,431,519→1,395,435cy (2.521%). Other12 original profiles and all
six supplementary public sources remain unchanged, including every stack row.
Working RAM, hardware/software peaks, reservations and ZP footprints agree.
[Evidence](../../../AgentWorking/PRIVATE_CFG_LOADS_R181.md) separates executed
load savings from branch-page effects, source/hardware proof from unchanged
oracle transfer, and target cycles from host compiler costs.


R182 changes three default-entry static branch high-byte LDA instructions to TXA:
262→256B,1395435→1371235cy (1.734% fewer, exactly2cy/call). Other13 originals and
all six public sources remain unchanged, including every stack row. RAM, peaks,
reservations and ZP agree. [R182 evidence](../../../AgentWorking/PRIVATE_TRANSFERS_R182.md)
retains20 source copies, all four live-NZ transfer proofs, separate instruction/
source/hardware domains, complete protocol reuse and host compiler dispersion.


R183 removes the second indirect sample read while keeping its live LDY setup.
Primary/default stack branch346→344 B and1,633,029→1,587,924cy (2.762% fewer).
Other12 original profiles and all six public sources are unchanged. Working RAM,
reservations and HW/SW peaks agree. Timed ZP6→4 bytes; total distinct use remains
six because startup initializes FP. [R183 evidence](../../../AgentWorking/STACK_AVAILABLE_LOADS_R183.md)
keeps20 source copies, complete source/hardware protocols, independent actual
addresses/byte values, explicit fresh/replay/transfer counts and host costs.


R184 measures every original static/stack and default-entry profile, plus both
expression profiles. Seven stack profiles improve2.15–5.65% cycles this round;
branch/leaf/nested stack now use342/277/398 B and
1,551,624/1,465,215/3,220,591 aggregate protocol cycles. Primary static counterparts
remain314/241/314 B and1,387,169/1,105,605/2,187,157 cycles. All six public shift
examples remain identical. Working RAM/reservations/peaks stay equal; timed ZP
shrinks while six total distinct bytes remain. The original first-class
memory/callconv sources and all20 archived source copies are retained.
[Size/performance/memory analysis and proof](../../../AgentWorking/IDEMPOTENT_POINTER_STORES_R184.md)
keep both conventions, every profile and the prior/pre-optimization baselines.


The [R185 pinned comparison refresh](../../../AgentWorking/CALLING_COMPARISON_R185.md)
retains these original sources, both ZeroPage conventions and the separate
default-entry controls. It changes no compiler code. All12 Oscar64/Prog8 images
and per-case metrics reproduce R151;4242 fresh calls and54 repeated instruction
profiles pass. Since R151, static cycles fall12.62–43.71%, stack8.71–43.15%.
Current ZeroPage leaf variants and static nested beat Prog8 on this protocol;
Oscar64 remains faster on all three. Full sizes, memory and remaining gaps
are recorded alongside startup and ZP ownership differences.


R186 retains every original source and measures both conventions. Primary
static leaf becomes240 B /1,084,165 aggregate cycles; default-entry static leaf
212 B /1,160,925 cycles, saving one TAY/two cycles per iteration (1.939%/1.813%).
All other12 original primary/default/expression profiles and six public shift
sources remain identical. RAM/ZP/stack allocations and peaks stay equal.
[Both-convention matrix and complete proof](../../../AgentWorking/REDUNDANT_TRANSFERS_R186.md)
retain prior/pre-optimization history and the separately frozen R185 comparison.


R187 retains both conventions and all source-policy families. Six original
profiles improve0.665–3.955% cycles through source-aware dead copies; primary
static leaf/nested now238/312 B and1,041,285/2,144,341 cycles. Primary/default
stack nested is397 B /3,199,183cy. Eight original controls and all public examples
stay identical. No RAM/ZP/stack allocation or peak changes. Full source-event,
raw ABI/HW, opcode and page proofs accompany the unchanged first-class examples.
[Complete matrix and history](../../../AgentWorking/SOURCE_AWARE_DEAD_COPIES_R187.md).

R188 coalesces a readonly private word parameter with the caller's stable word.
Primary static leaf238→230 B /1,041,285→955,525cy (8.24%); working RAM21→19 B.
Default-entry static leaf212→204 B /1,160,925→1,075,165cy; expression-chain static
leaf246→238 B /1,105,605→1,019,845cy. Each saves six code and two data bytes.
The other11 original profiles and six public source controls are identical;
ZP and stack reservations/peaks stay equal. Both conventions remain measured.
[Full matrix, snapshots and exact read proof](../../../AgentWorking/READONLY_PARAMETER_ALIAS_R188.md).

The `xor_static.zp64` / `xor_stack.zp64` pair adds a shared XOR core and a
word-returning static API. Both have the same function graph and computation;
`workload_step` changes its parameter convention, with the stack arena declared
in source. Word bitwise operations remain in the common supported static helper.
The direct XOR/addition fixtures under `tests/fixtures/optimization/` broaden
parameter and temporary coverage without replacing the original14 profiles.
Run `scripts/run_parameter_alias_calibration.py --output <directory> --compiler
<zp64c> --library <calibration-peddle.dylib>` to measure all four new profiles.

R189 measures immutable R188/R189 binaries on each identical new source.
Shared XOR/static293→285 B /1623609→1536321cy (5.38%), stack399 B/2699637cy
unchanged. Direct XOR277→269 B /1339923→1252635cy (6.51%); direct addition
289→281 B /1467465→1381705cy (5.84%). Each static gain includes2 allocated
working-RAM bytes; all ZP and stack footprints stay equal. These are separate
new baseline rows. [Proof/history](../../../AgentWorking/BALANCED_PARAMETER_ALIAS_R189.md).

R190 measures the same static/stack sources and all retained profiles. Complete
forwarded caller publication removes a redundant readonly copy in primary
static nested312→304 B/2144341→2058709cy (3.993%), RAM29→27 B. Default-entry
static nested301→293 B/2477869→2392237cy (3.456%), RAM25→23 B. Other12 original,
six public and four R189 parameter rows are identical. Stack nested stays397 B/
3199183cy. Every changed case saves8cy/iteration; no net page effect or stack/ZP
footprint changes. [Full same-source matrix and proof](../../../AgentWorking/FORWARDED_PARAMETER_ALIAS_R190.md).

R191 keeps both parameter conventions and all retained source profiles. Primary
static branch 314→310 B / 1,387,169→1,338,769 cycles (3.489%), working RAM 27→26 B;
default static branch 256→252 B / 1,371,235→1,322,835 cycles (3.530%), RAM 19→18 B.
Each removes a certified unread byte store and allocation while retaining the
real private call and raw entry state. Other 12 original, six public and four
parameter profiles are identical; stack branch remains 342 B / 1,551,624 cycles.
[Full same-source matrix and proof](../../../AgentWorking/UNREAD_REAL_PARAMETERS_R191.md).

`masked_static.zp64` / `masked_stack.zp64` add another matched pair. The caller
keeps a tagged word with the seed high byte, then passes its masked low value as
a complete word. Both use the existing independent leaf recurrence and identical
function graphs; workload_step changes convention and the stack sample declares
its arena in source. Run `scripts/run_masked_parameter_calibration.py --output
<directory> --compiler <zp64c> --library <calibration-peddle.dylib>` for both rows.

R192 measures immutable R191/R192 binaries on the same new sources: static
309→301 B / 1,853,385→1,767,625 cycles (4.627%), RAM 28→26; stack 336 B /
2,010,215 cycles / RAM 24 stays equal. Original primary static nested also
304→296 B / 2,058,709→1,973,077 cycles (4.159%), RAM 27→25. Other 13 original,
six public and four retained parameter profiles are identical. Every changed
case saves eight cycles per call; no page or stack/ZP effect. Full formal high
snapshots stay zero even when caller high is FF.
[Full matrix and proof](../../../AgentWorking/BYTE_READ_PARAMETERS_R192.md).


Round193 retains the matched masked static/stack sources in size, cycles and
memory analysis. Relative to R192, both save9 PRG bytes and14 cycles per call:
static301→292 B /1,767,625→1,617,545 aggregate cycles, stack336→327 B /
2,010,215→1,860,135. Working RAM remains26/24 B; stack written high-water4 B
and configured256-byte capacity remain separate from resident working RAM.
Original nested stack and retained XOR stack also improve; all20 private
profiles remain in the measurement matrix. See
[the measured round](../../../AgentWorking/BYTE_CONSTANT_MASKS_R193.md).


Round194 removes proved dead temporary stack traffic from the same masked pair:
static292→282 B /1,617,545→1,328,105 cycles (17.894% fewer), stack327→317 B /
1,860,135→1,570,695 (15.560%). Each saves27 cycles per workload call. All other18
private rows remain identical, with working RAM and measured peaks unchanged.
See [the round history](../../../AgentWorking/DEAD_HARDWARE_TEMPORARIES_R194.md).


Round195 retains both calling conventions in every comparison. Y loans improve
masked static (1,328,105→1,263,785cy), retained stack XOR
(2,634,171→2,601,438), direct static XOR (1,252,635→1,154,436) and addition static
(1,381,705→1,285,225). Each affected profile uses one fewer peak hardware-stack
byte; PRG size, resident working RAM and software/ZP reservations stay equal.
Masked stack and the original14 rows remain identical. All20 private profiles
are retained; see [R195](../../../AgentWorking/REGISTER_TEMPORARIES_R195.md).


R196 keeps all20 private profiles in the size/performance matrix. Both masked
conventions save2B and2cy per call: static280B/1,242,345 aggregate cycles and
stack315B/1,549,255. The other18 images are byte-identical. Working RAM26/24B,
hardware peaks6/8B and stack4B written/256B reserved remain equal. The original
and prior-round baselines are retained in
[the R196 record](../../../AgentWorking/KNOWN_BYTE_VALUES_R196.md).


R197 retains all20 private profiles. Original nested static becomes293B/
1,930,261cy (2.170% fewer cycles), retained static XOR282B/1,492,677cy (2.841%),
addition static278B/1,242,345cy (3.336%), masked static277B/1,199,465cy (3.452%).
Each saves3B/4cy per call through a stable owned reload; the other16 profiles
are byte-identical. Default-static nested remains a separate unchanged profile.
RAM/ZP and stack metrics stay equal. See
[the R197 evidence](../../../AgentWorking/OWNED_RELOADS_R197.md).


R198 leaves all20 private calling profiles byte-identical, including both
parameter conventions. It instead saves26B/821cy over12 broader corpus programs.
The prior487,424 strong source pairs transfer only after exact PRG/assembly/
label/map checks; current calibration and traces execute separately. Working
RAM/ZP and stack metrics are unchanged. Final Debug compiler identity is bound
by all365 emission comparisons after test-only expectation updates. See
[the R198 evidence](../../../AgentWorking/DEAD_CPU_RESULTS_R198.md).


R199 refreshes the existing pinned Oscar64/Prog8 comparison without changing
compiler or examples:18 images/4,242 fresh calls pass. Both ZeroPage parameter
conventions, Oscar size/speed and Prog8 default/no_sysinit remain separate.
The nested closed-CFG inline probe is unshipped and has separate225-case
result/timing evidence; it is not added to production improvement totals.
[Comparison and memory/timing limits](../../../AgentWorking/COMPILER_COMPARISON_R199.md).


R200 implements the late closed-CFG inline candidate: original nested static is
289B/1,801,813 aggregate cycles, saving4B/6.654% and reducing lifecycle hardware
peak6→4B. Original leaf static is226B/952,825cy, peak4→2B. All three original stack
profiles remain byte-identical this round and stay in the full analysis. Static
frames, ZP and software written/reserved usage remain unchanged. Seven of20
profiles change; full source/primitive/host/VICE evidence and two broader layout
regressions are recorded in [R200](../../../AgentWorking/LATE_CLOSED_INLINE_R200.md).
The first-class source declarations in these examples remain unchanged.


R201's bounded cleanup after late inlining brings nested static to285B/
1,737,589 cycles, another4B/3.564% saving. Other19 profiles, including all stack
counterparts, retain exact images. Working RAM, ZP and software/hardware usage
stay equal. Actual source words and physical/root state pass139,264 fresh nested/
affine source pairs; both conventions remain in measurements and VICE coverage.
[Detailed evidence and next target](../../../AgentWorking/POST_INLINE_CLEANUP_R201.md).


R202 brings nested static to269B/1,566,325 protocol cycles and21B working RAM, saving another16B/9.856% cycles/4 working bytes. Masked static saves8B/1,800cycles/2 working bytes; direct XOR and addition controls do likewise. Sixteen profiles, including all stack counterparts, remain exact. All20 profiles stay in the size/performance/memory matrix; source-owned declarations remain unchanged. [Full evidence and limits](../../../AgentWorking/CLOSED_PARAMETER_ALIAS_R202.md).


Two additional byte pairs, byte_branch_static/stack.zp64 and byte_nested_static/stack.zp64, keep their calling conventions and frame arena in source. Run scripts/run_byte_call_calibration.py --output <fresh-directory> --compiler <zp64c> --library <calibration-peddle.dylib> to freeze/build/measure all four against257 independent oracle cases each. Reports include PRG/load/working RAM, timed/lifecycle ZP, written/reserved software stack and hardware peaks. R203 static branch is276B/1,168,576cy/25 workingB; static nested279B/1,327,290cy/26B. Stack controls remain299B/1,485,036cy (3/256B software stack) and387B/2,809,917cy (8/256B). Original20 profiles remain exact, bringing the matrix to24. [Evidence and scope](../../../AgentWorking/BYTE_PARAMETER_ALIAS_R203.md).


R204 keeps the24-profile matrix and brings the static addition control to258B/1,152,085 protocol cycles/22 workingB:−8B/−6.928% cycles/−2 workingB. Other23 profiles, including every stack example here, remain exact. The existing stack leaf shares this control's wrapping integer recurrence but uses a different protected root layout; the VICE oracle gate does not claim an ABI-matched timing comparison. [Full evidence](../../../AgentWorking/LATE_UNREAD_PARAMETERS_R204.md).

R205 keeps all24 profiles and their source-owned calling conventions. Expression static is228B/931,385 protocol cycles, masked static259B/1,109,205cy and byte nested static276B/1,278,190cy. Three additional static controls improve too: six affected profiles save3–6B and3.580–8.431% cycles, with all working RAM/ZP/stack metrics equal. All18 other profiles, including every stack counterpart, remain exact. [R205 evidence and coverage limits](../../../AgentWorking/COMMUTATIVE_OPERANDS_R205.md).

R206 separately reclaims the expression static parameter snapshot exposed by R205:220B/845,625 protocol cycles/19 workingB, another8B/9.208% cycles/2 workingB saved. The other23 static/stack profiles remain exact, as do all345 corpus programs. [R206 evidence and before/after attribution](../../../AgentWorking/POST_COMMUTE_PARAMETERS_R206.md).


R207 retains all24 profiles and both actual parameter conventions.21 profiles save24–32B PRG and6–8 ordinary workingB by eliminating unused const-pointer cells; per invocation saves24/32cycles independent of loop count. Primary static leaf is202B/947,425 protocol cycles/13 workingB; stack leaf253B/1,459,815cy/13B. Three default-static controls and345 corpus images stay exact; no ZP, software-arena or hardware-stack change. [Full before/after table, proof and memory scope](../../../AgentWorking/FIXED_POINTER_LOCALS_R207.md).


R208 keeps all24 profiles. Primary static leaf improves202→199B/947,425→883,105 protocol cycles (6.789%);default-static leaf197→194B/1,029,585→965,265cy (6.247%). Each iteration saves6cycles;workingRAM/ZP/stack stay equal. The other22 profiles, including all actual stack counterparts, remain exact. These are two variants of one leaf workload. [Full source/ABI proof and before/after scope](../../../AgentWorking/INLINE_WORD_TRANSFERS_R208.md).


R209 retains all24 profiles. Five profiles each save6B and eightcycles per loop iteration (5.486–10.207% protocol cycles);primary static leaf193B/797,345cy/13workingB,static nested239B/1,475,293cy/15B,expression static190B/754,465cy/13B. Direct-XOR and addition controls improve too. All working allocations/ZP/software/HW usage stay equal;19 profiles, including every actual stack counterpart, remain exact. [Full table, complete RAM argument source proof and scope](../../../AgentWorking/READONLY_ARGUMENT_LOADS_R209.md).


R210 keeps all24 profiles. The static addition control improves222→218B/975,165→889,405 protocolcycles (8.794%),workingRAM equal at16B. Each iteration saves8cycles;23 controls and345corpus images stay exact, with ZP/software/HW usage unchanged. [Complete original-word/RAM source proof, fresh/cached provenance and limits](../../../AgentWorking/EXTRA_LOW_SAVE_R210.md).

R211 retains all 24 static/stack and source-policy profiles. Five static profiles
save 4–32 PRG bytes and 7.77–16.87% protocol cycles; four also save two or four
working bytes. Default-entry nested is 255 bytes / 1,921,261 cycles / 19 working
bytes. All stack counterparts are exact controls this round, with their earlier
improvements, reserved/written software-stack counts and ZP budgets retained.
[The R211 report](../../../AgentWorking/CARRY_SCALAR_SELECTION_R211.md) separates
operand selection, complete mutable/const-local storage removal and carry fusion,
with original/prior baselines and independent source/backend verification.
