# R180: caller-proved private entry loads

R180 is enabled after the final layout passes. It removes a function's first
load only when every real incoming JSR already supplies the identical register
byte and the load's N/Z effects die on every path. All argument stores,
allocations, source labels, calls, return states and actual stack events remain.
This follows the pinned Oscar64 call-graph facts and Prog8's register/load
availability techniques described in the [prototype](PRIVATE_ENTRY_LOADS_R180_PROTOTYPE.md).

| Original profile | PRG bytes R179 → R180 | Protocol cycles R179 → R180 |
| --- | ---: | ---: |
| Static branch | 329 → 326 | 1,520,053 → 1,471,653 (3.184% fewer) |
| Static nested | 316 → 314 | 2,208,565 → 2,187,157 (0.969% fewer) |
| Default-entry static branch | 268 → 265 | 1,479,919 → 1,431,519 (3.270% fewer) |
| Default-entry static nested | 304 → 302 | 2,520,685 → 2,499,277 (0.849% fewer) |

These are the existing 257/225-case protocols, with independent integer oracles.
Every changed case saves exactly four cycles per branch-helper invocation or
two per nested-helper invocation. There is no branch-page contribution in
these protocols. Twenty-four separate instruction traces cover counts 0/1/255
for both entry profiles, both conventions, and branch/nested workloads.
The other ten original profiles and all six supplementary public static/stack
examples remain unchanged. Every paired working-RAM size, software reservation,
software/hardware peak and timed/total zero-page footprint agrees.

The broader 344-program corpus has 36 changed images, 283 fewer PRG bytes,
4,091 fewer measured cycles, and no size or cycle regression. It removes 98
entry loads after proving 196 actual caller edges. All static storage sizes
remain unchanged. The [binary-width audit](optimization/round180-load-bytes.json)
decodes 87 absolute loads and 11 immediate loads at their real old entries;
their widths account for each program's entire size reduction, with no data or
padding contribution. Gains include the ordinary tic-tac-toe fixture
(3,562 → 3,547 B, 427,117 → 425,589 cycles), its zero-page policy variant
(3,611 → 3,596 B, 426,286 → 424,845 cycles), and spreadsheet number handling
(757 → 751 B, 16,468 → 16,414 cycles). These fixed-fixture totals are separate
from the runtime-input benchmark protocols above.

Across the common 321-program R137 pre-optimization corpus, the saved cumulative
change is now 5,120 fewer bytes and 68,852 fewer cycles. All 103 module/placement
control PRGs and 818 module/disk sidecars agree. No competitor was rebuilt or
ranked in this round.

The initial proof is deliberately explicit about its scope: all-static closed
programs, owned cells in ordinary RAM below $A000, no inline assembly, no real
alternate entry/address/fallthrough, and no public/module/placement/explicit ABI
root. The caller scan stops at register changes, controls, stack operations and
unknown memory effects. Only the first actual instruction after the source
function entry can be removed. This adds no source calling-convention promise.
In particular, nested's caller ends TXA: A is zero, not the argument's low byte;
the real low-byte memory load remains.

The independent verifier uses forward byte value numbers to check production's
backward facts. It separately checks actual source roots through the complete
frontend/import loader, exact entry-only edits, visible owned RAM, unchanged
storage geometry, closed callers and removal-aware N/Z demand. Source observer
queries use both actual PRG payload extents when the declared capacity is too
broad. The direct-operands fixture legitimately accesses C700 outside its PRG
but inside its default capacity; that access must not disable the optimization.
Wrong extents or actual image/stack observers are still rejected.

Verification:

- Nine new tests; 1,253 Zig tests and 14 optimization-report tests pass. Four
  existing assembly expectations now account for the late removal. The CLI
  test separately proves default-static neutrality and explicit-root retention;
  earlier word-zero pass-only edit checks remain strict.
- Full host suite: 229 language passes, 571 expected compile failures, nine
  expected runtime failures, and 109 smoke cases. All 74 section-marker cases
  reassemble byte-identically after stripping their comments.
- 278,528 distinct fresh Peddle pairs over the four changed original profiles:
  every word seed at count one, plus edge seeds at every byte count. Results,
  raw call/return registers and flags, logical source values, RAM, source
  assignments/control events and stack ownership agree.
- The same 278,528 pairs execute again under the stronger engine, comparing
  all 256 hardware-stack bytes and the entire ordered stack bus. Only validated
  actual JSR return bytes use call-identity normalization. These repeated
  executions are not counted as additional distinct input domains.
- 7,716,864 unchanged domains transfer prior oracles. R180 now requires the
  complete current per-phase source protocol to match the saved after protocol:
  cells, values' register sources, source order, frame offsets, calls, controls,
  bridges and memory spans, as well as the image/source/planner identity.
- Twenty-five false entry certificates, six stale source-protocol transfers,
  three false actual-image observer certificates, and an extra PHP/PLP sequence
  are rejected. All eight hardware protocol categories pass.
- Actual-main, overflow, original calibration and twelve exact primary hot
  profiles pass. Focused VICE runs the real static branch source at seed FFFF,
  sample 159 and 255 iterations, checking the independent result with normal
  interrupts enabled.

The [immutable record](optimization/round180-private-entry-loads.json),
[comparison](optimization/round180-comparison.md), patch, complete twenty-source
archive and verification drivers accompany the earlier baselines. Frozen
drivers and saved evidence hashes replay successfully; unchanged native engines
are explicitly reused rather than described as new builds. Inherited older
round names in legacy proof prose are not provenance; the actual immutable
compiler/image/source/generator hashes define the pair. Host compile-time
dispersion is retained separately and is not target CPU performance.

Compiler SHA256:
`8ff1d84156f1933d40fe880e0e1296db514e23e61cba2d7cf609f49d7c71cbb8`.

Next measured target: the branch helper's three arm-local
`LDX workload_charge_total+1` sites. One executes on each helper invocation,
costing 1,020 cycles over the long 255-call profile and 320 over the canonical
80-call profile. X already carries that byte at every actual call; CMP and the
two branch paths preserve it. A full path proof is needed before reaching past
the first instruction. Keep the stores, source values, raw calls and physical
stack proof, and reject alternate internal entries, clobbers and backedges.
