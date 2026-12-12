# R276: relative word-result transport and full-width calling benchmarks

Development remains exclusively in the canonical GitHub checkout,
`/Users/karlprosserpp/dev/c64projects/ZeroPageLang`. R275 `6774760` is the frozen
before compiler. This is a measured incremental optimization; inherited R274
allocation work remains provisional and receives no new allocation claim.

## Technique and implementation

Oscar64 separates temporary lifetime/placement from source object allocation,
then repeatedly optimizes the native instruction stream. Its intermediate
temporary mapping and native register/bit-field forwarding are useful models
for choosing a cheaper transport without changing source parameter types.
The reference pins and architecture study remain in
[the R275 study](OSCAR64_OPTIMIZER_ARCHITECTURE_2026-12-11.md). This implementation
is independent; it copies no reference compiler code.

ZeroPage's known-address word path already keeps the low result in Y. With a
relative software frame, Y is needed to address the high operand. The old path
stored/reloaded the low result through compiler scratch using indirect indexed
accesses. The new path uses one balanced PHA/PLA temporary, under the existing
`canElideLiteralMathScratch` private arena/image/hardware-observer proof.

Direct relative word arithmetic saves four encoded bytes and six base cycles;
general staged word arithmetic saves two bytes and four base cycles. Removed
page-crossing reads or later existing cleanup can save additional cycles/bytes.
The staged RHS remains fully published. Frame sizes, parameter/local slots,
scratch reservations, types, overflow checks and calling conventions stay
unchanged. The emitter retains AX/Y/status/SP exactly. Existing liveness cleanup
can subsequently omit a dead Y definition; native proof compares full CPU state
at the actual following LDY that kills it, without masking or repairing state.

The cost is a possible extra hardware-stack byte. Physical hardware/software
stack observers, code-address observers, public exports, module/DLL and foreign
contexts keep their existing fallback through the unchanged admission checks.
No compiler option selects this behavior.

## Unchanged-source measurements

Four additive first-class examples declare explicit static/stack helper ABIs
and memory arenas in source. `workload_mix` is called both directly and through
`workload_adjust`; stack versions execute the leaf at C800 and C80A. Full u16
parameters remain physical words. All four profiles execute three leaf calls
and one adjustment call per iteration in the strict native audit.

| Profile | PRG bytes before → after | Cycles before → after | Reduction | HW peak |
| --- | ---: | ---: | ---: | ---: |
| Word sum, static | 393 → 393 | 4,482,752 → 4,482,752 | 0% | 9 → 9 |
| Word sum, stack | 440 → 436 | 5,159,680 → 4,967,872 | 3.7174% | 8 → 9 |
| Word expression, static | 437 → 437 | 6,816,416 → 6,816,416 | 0% | 11 → 11 |
| Word expression, stack | 487 → 479 | 8,324,288 → 7,940,672 | 4.6084% | 10 → 10 |

Each row uses the same 224 full-width seed/count cases before and after, with
independent closed-recurrence output oracles. Zero-trip, wrapping, carry, sign
boundaries and counts through 255 remain. All per-case regressions are retained;
there are none. Sixteen additional native traces check 320 actual helper
entries, complete typed parameter RAM, real JSR/RTS payloads/SP and AX results.
Every original source call is present in these new profiles.

Resident working RAM stays 21/13/23/13 bytes respectively. Stack arenas remain
256 bytes, allocated software high-water stays 15/16 bytes, and lifecycle ZP
use remains six bytes for stack versions (two for static). Reduced loaded PRG
bytes are code savings, not released software frames or ZP allocations.
The sum profile's timed software write high-water falls 15→14; the reservation
remains 15. The expression profile's written high-water stays 16.

The frozen 361-image / 355-timing corpus changes three existing additive
fixtures: affine recurrence −20B/−1,526 cycles, linear recurrence −4B/−1,006,
literal allocation −6B/−8. Total **−30B / −2,540 cycles**, no regressions.
All 853 module sidecars remain exact. The new recursive transport fixture is
reported separately, rather than inserted into the old corpus totals.
It improves 1,449→1,423 bytes and 8,138→7,911 cycles on fresh before/after full
host runs. The expanded current corpus is 362 images / 356 timings.

All 41 existing profile images are exact, including both complete games and
Spreadsheet. This round supplies no new complete-application performance gain
or competitor ranking. Earlier application improvements remain unchanged.

## Verification

- 1,728 compiler tests and 15 runner tests pass. Two new substantive tests cover
  relative recursive/direct/staged selection, retained layouts and hardware,
  arena, code and ZP-observer fallbacks. Two older recipe expectations now assert
  the new transport; module fallback checks remain.
- Complete host runs pass 247 language assertions, 571 compile failures, nine
  runtime failures and 109 smoke cases, including the additive recursive word
  fixture. The unchanged original corpus comparison remains 361/355 above.
- Actual normal-CLI tails for addition, subtraction and staged expressions pass
  **11,206,656 independent Peddle pairs / 612,630,528 native instructions**.
  This covers every low-byte operand pair against 25 high-byte combinations,
  all 256 status bytes, all 256 SP values and eight legal frame bases, including
  page crossings. Binary cases also use an independent integer result oracle;
  ambient decimal cases compare original native behavior without extending the
  source ABI's binary arithmetic contract.
- The source inventory comes from the real Zig parser/frame planner. Exact
  original compiler-scratch store/load PCs are the only retired RAM effects.
  Each phase reconstructs all owned RAM and all 256 hardware cells from its own
  actual writes; parameter bytes remain read-only. Retained meaningful reads,
  writes, CPU cuts and dummy-read addresses agree. An overwritten compiler
  scratch byte can have a different old value on a later STA dummy read; each
  phase's own value is retained in RAM replay. Peddle's existing PLA dummy-read
  callback limitation still applies; no exact VIC/bus proof is claimed.
- Five real opcode/operand faults (missing push/pop, wrong high arithmetic,
  wrong return Y and wrong word byte) and a forged parameter-as-scratch claim
  are rejected by the native execution oracle.
- 28 Python tooling tests, the benchmark/report build targets, 96 demo builds
  and 74 section-marker checks pass. All 552 preserved production PRGs are
  byte-identical after the fresh builds.
- One settled VICE batch passes six plans / 12 steps / 42 actual word-result
  checks with normal interrupts. Generated source wrappers retain complete
  helper bodies and original scalar types. They seed benchmark RAM inputs or
  replace host-only word assertion hooks with real source comparisons and a
  completion byte. Host hit-count hooks retain their independent Peddle check;
  the VICE wrapper does not claim to assert those counters.

## Measurement fixes and history integrity

The original explicit-call auditor assumed every pure source helper call must
execute. It failed on the *byte-identical before image*: a pre-existing prefix
summary keeps the final parameter call instead of all 17 source iterations.
Strict audit remains the default API and still rejects that mismatch. The
report for the original frozen pure profiles now explicitly matches each actual
call against its ordered source event, records eliminated calls and checks full
typed parameters/results and real return state. Extra, reordered and wrong-word
calls remain rejected. New profiles keep strict complete-call coverage.

Fresh before/after old-profile runs pass all 1,414 timings and 24 native traces
with exact images, measurements and actual calls. Their 160 source events map
to 64 retained native entries in those traces; 96 eliminated pure events are
reported explicitly. This is a reporting correction, zero target saving.

The original pre-optimization snapshot has 321 inputs. Two memory/DLL examples
were subsequently migrated to first-class source artifacts, so current exact
longitudinal source coverage is 319. Those 319 retain cumulative −6,933B /
−130,532 host cycles; this round changes none of them. The two changed-source
profiles are listed separately with both fingerprints. The new −30B/−2,540
belongs to additive current fixtures. Do not silently compare changed source
profiles or combine different benchmark families' percentages.

Durable measurements and fingerprints are under `AgentWorking/optimization/`
with the `round276-` prefix. Reproduction programs/logs, complete emitted images,
native plans and VICE manifests remain in `build/opt-after/round276/`. The final
manifest binds compiler, source, proof tools and saved evidence hashes.

## Next work

Keep the goal active, main thread only. Select substantial broader loop,
call/effect/formal-domain or application-admission work from the existing cost
reports. The mask/branch census found too little remaining work in the 41
profiles to justify a new isolated pass. Do not plan this shipped result
transport again. Preserve the reference pins, public roots, original comparison
domains and first-class source artifacts. R274 allocation qualification remains
separate; this round does not promote its predicted allocation savings.
