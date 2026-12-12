# R152: private leaf inlining beside explicit static entries

An explicit `callconv(.static)` remains an ABI root, but no longer disables
single-call leaf inlining for every other function. The pass accepts only a
static default and entirely static function policies. Configured software
stacks, stack/auto policies, modules, placements and additional exports retain
the existing fallback. Each candidate still passes root, exact-call, ordinary
storage, balanced-stack, alternate-entry, branch-growth and image-observer
checks. Root labels, parameter slots, static-frame sizes and return conventions
remain intact. No source policies or optimizer flags changed.

The first-class runtime-input examples from R151 expose the improvement:

| Workload | PRG bytes before → after | Aggregate cycles before → after | Cycle reduction | Lifecycle hardware peak |
| --- | ---: | ---: | ---: | ---: |
| Static branching, 257 cases | 353 → 353 | 1,587,502 → 1,587,502 | 0% | 7 → 7 |
| Static leaf, 225 cases | 314 → 310 | 1,964,185 → 1,835,545 | 6.55% | 7 → 5 |
| Static nested, 225 cases | 436 → 432 | 3,856,170 → 3,727,722 | 3.33% | 9 → 7 |
| Stack branching, 257 cases | 363 → 363 | 1,699,697 → 1,699,697 | 0% | 6 → 6 |
| Stack leaf, 225 cases | 326 → 326 | 1,974,905 → 1,974,905 | 0% | 6 → 6 |
| Stack nested, 225 cases | 561 → 561 | 5,664,921 → 5,664,921 | 0% | 8 → 8 |

Inlining removes one JSR/RTS pair per executed helper call. It saves four
loaded/code bytes per changed image, 1.27% and 0.92% respectively. Resident
working storage remains 25/35 bytes for the changed static examples; timed ZP
remains two bytes. Stack reservations, touched tails and ZP footprints match.
Both changed programs still retain their named `benchmark` entry. Their static
parameter copies remain, so this closes only part of the calling gap exposed
by R151. Default-entry controls are byte-identical to R151; their better
source-policy numbers are not counted as compiler gains.

Verification passes:

- The new positive regression fails before implementation; two new unit tests
  cover root retention, stack/auto rejection, and existing observer/entry barriers.
- 1,064 Zig tests and 14 optimization-report tests pass.
- Full host coverage passes 223 language cases, 571 compile-fail cases, nine
  runtime-fail cases and 109 smoke cases. All 74 section/assembler checks pass.
- All 1,414 primary runtime-input benchmark cases pass independent arithmetic
  oracles and native memory/stack checks.
- 139,264 additional Peddle inputs cover every word seed at count one and
  sixteen boundary seeds at every byte count, for both changed workloads.
  Baseline/current A/X/Y/P/SP and owner-relative static-frame bytes match;
  four hardware SP contexts preserve every live caller byte and port canary.
  These raw entry checks stop before the outer RTS; the primary matrix includes it.
- One combined VICE plan passes two steps, proving both actual inlining
  selections and their runtime RAM-port results before setting the border.
- All 338 older corpus PRGs, their measured timings and declared/physical ZP
  maps match. Module/placement controls and saved sidecars match. No historical
  aggregate gain is claimed for that unchanged corpus. R137–152 remains
  −2,183 bytes / −30,408 cycles over the original 321 programs; new calling
  profiles are reported separately.

The implementation patch, immutable paired snapshots, native proof and VICE
manifest hashes are in `AgentWorking/optimization/round152-*`. Build artifacts,
full logs and recording scripts are in `build/opt-after/round152/`. The exact
same source/import hashes are required across phases. R151 benchmark sources
and runner are also retained as `round151-benchmark-sources.patch`.

Next inspect fixed-word read/store eligibility with explicit static roots.
Those passes have register, physical-stack, dummy-read and observer obligations
that must be audited separately. Do not generalize this eligibility change to
stack functions, public exports or other optimizer passes without their own
proofs. Runtime byte-bound induction and masked arithmetic staging remain
larger subsequent targets.
