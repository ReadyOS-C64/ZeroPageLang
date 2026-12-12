# R311 • Unread links for a shared software-stack helper

Both stack word benchmarks save **10 PRG bytes and 12 cycles per
iteration** over [R310](RECURRENCE_SEED_R310.md) at `853885e`. Their
images match the R310 experiment exactly. Each row covers the same
224 seed/count cases. The only source differences between each pair
are the calling convention and the stack arena.

| Profile | PRG bytes | Cycles | Reduction | Resident working bytes | Hardware peak | Software write high water |
|---|---:|---:|---:|---:|---:|---:|
| Sum static | 303 | 3,127,648 | 0% | 21 | 8 | — |
| Sum stack | 360 → 350 | 3,826,112 → 3,698,240 | 3.34% | 13 | 9 | 14 |
| Expression static | 340 | 4,917,856 | 0% | 23 | 10 | — |
| Expression stack | 391 → 381 | 5,552,384 → 5,424,512 | 2.30% | 13 | 10 | 16 |

There are 208 faster inputs and 16 zero-trip ties per stack profile.
The stack images still reserve 256 bytes. Two fewer distinct bytes
are written, with unchanged high water, zero-page use and hardware
stack peaks. The [record](optimization/round311-shared-links.json)
includes per-case timings for changed profiles, before/after
footprints, native replay, adverse tests and relocation measurements.

## Mechanism

[Oscar64 examines every possible callee](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L18916-L18994)
before specializing stack allocation. ZeroPage keeps the explicit
stack ABI. For a helper called with two different frame pointers,
an instruction reading offset zero can access arena bytes 0 and 10.
The old interval included bytes 8 and 9, falsely keeping a saved
frame pointer alive. The pointer analysis now distinguishes an exact
pair of addresses from a conservative interval. Repeated visits have
no effect. A third address permanently widens the fact to an interval,
including when the third address lies between the endpoints.

After frame indexing, the new pass binds a typed source caller and
its complete frame to a straight-line native call. Both stores must
match the caller FP and SP. The actual outgoing JSR must have the
expected child FP and full child SP. The immediate loads can go
because the very next instruction overwrites A, N and Z. The two
bytes must be unread throughout the closed image, including indirect
and indexed reads, numeric aliases and read-modify-write operations.
An unresolved read retains both stores. Rebuild the shortened layout
and recheck access bounds, pointer states, instruction widths and
branch costs before accepting. Public, module, DLL, placement and
arena observers keep the original path.

## Verification

* The [Peddle replay](../scripts/verify_shared_links.py) passed
  284,544 pairs, including 4,608 decimal-mode pairs. It observed
  11,817,088 real calls and 44,707,456 physical parameter bytes per
  side. All 141,952 nonempty stack cases improved. Zero cases slowed.
  At each call and return the baseline must have its actual saved
  link once written. The new code must leave the two initial bytes
  intact. The oracle rejects any read of either byte, validates the
  two old producers in order, and compares every other frame byte,
  register, flag, return, stack payload and port event. All 16
  deliberate corruptions were caught.
* Seven additional bases per stack source passed 3,136 comparisons.
  Each saved the same 10 bytes and 127,872 cycles per input grid,
  including the page-straddling variants. The separate static suite
  passed 147,834 pairs, overlapping the word suite.
* Across 26 profiles and 17,086 timed cases, 416 improved and none
  slowed. The 41 other CLI images, 552 production images and 362
  host corpus images were unchanged. All 356 host timings, 853
  module sidecars and 45 installed comparisons matched. The 319
  matching R137 sources retain the cumulative −9,924 PRG bytes and
  −136,465 host cycles.
* All 1,807 ReleaseSafe tests passed. Host emulation passed 247 language cases, 571 expected compilation
  failures, nine expected runtime failures and 109 smoke cases.
  Both spreadsheets, 96 demos, 74 section checks, 46 Python tests
  and report tests passed. VICE ran nine input cases per program
  across 24 programs under normal interrupts, checking output and
  restored stack pointers. The external launcher redirects BASIC SYS
  and retains the compiled machine code and data.

## Measured next opportunity

The [guard probe](optimization/round311-guard-probe.py) removes a
jump over padding and an unused overflow stub after a proven
constant success. No comparison or status setup changes. The most
compact trials include a second edit that removes loop alignment
padding. These results are experimental and excluded from R311.

| Stack profile | Inputs | PRG bytes | Cycles |
|---|---:|---:|---:|
| XOR | 225 | 358 → 333 | 2,009,128 → 1,976,395 |
| Nested byte calls | 257 | 337 → 317 | 2,214,549 → 2,177,724 |
| Division | 5,687 | 553 → 535 | 41,062,943 → 41,028,821 |

A real pass needs to prove the old overflow entry has no users and
all page and range constraints survive. Keep the trap and every
possibly failing check. The division program has a separate jump
over five bytes inside its shift helper that this trial leaves alone.
