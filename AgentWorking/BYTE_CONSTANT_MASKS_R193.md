# Round193: constant bytes and dead register producers

The late backend now folds byte constants and removes producers whose values
and flags have no physical or logical consumer. Both static and stack parameter
benchmarks improve, using the same source on the R192 and R193 compilers.

| Measured profile | PRG bytes | Aggregate Peddle cycles | Fewer cycles | Resident working RAM |
|---|---:|---:|---:|---:|
| Masked static | 301→292 | 1,767,625→1,617,545 | 8.490% | 26→26 B |
| Masked stack | 336→327 | 2,010,215→1,860,135 | 7.466% | 24→24 B |
| Primary/default nested stack | 397→389 | 3,199,183→3,113,551 | 2.677% | 19→19 B |
| Retained XOR stack | 399→393 | 2,699,637→2,634,171 | 2.425% | 26→26 B |

The two masked sources save14 cycles per workload call. Nested stack saves8;
XOR stack saves6. The original/default/expression matrix retains all14 rows,
of which two change. Four retained parameter profiles and two masked profiles
remain separate. Six public sources and the other three retained parameter
profiles are identical. Both masked conventions contribute450 sampled calls
per compiler; these samples are distinct from the exhaustive source proofs.

Across345 corpus sources,27 improve by295 code bytes and4,128 cycles total.
No changed program grows or slows in these measurements. Complete execution
traces attribute4,122 cycles to instruction changes and6 to branch-page
movement. Common321 exact-input R137–193 totals are -5,765 bytes / -76,598
cycles. The remaining24 sources have different baseline membership and are
excluded from that cumulative total.

No stores, data allocation, software frames, ZP reservations or stack peaks
are removed this round. Masked stack still writes a4-byte high-water mark
inside its256-byte configured software-stack arena. XOR stack high-water stays
9 B. Resident working RAM, written high-water and reserved capacity are
separate quantities; code savings do not imply RAM savings.

The pass replaces `AND #0` / `ORA #255` by equivalent literal A loads and
specializes an immediately adjacent literal/copy/PLA packet into a literal
destination load and the original PLA. It then rebuilds source-aware liveness,
removes dead transfers, rebuilds again and removes dead ordinary owned RAM
loads in reverse order. A candidate's own kill is removed before backedge
liveness is queried. Numeric, indirect, indexed, ZP, ROM and MMIO loads remain.

Whole-image/private-frame, hardware observer, exported-function, module and
placement gates stay in force. Every source assignment and full word parameter
snapshot remains. A folded high-byte producer must prove the actual complete
A/X snapshot, including a high byte different from its caller. Existing
full-word aliases retain their stronger equality proof. Every physical PHA/PLA,
store and allocation stays. This round changes no language or public ABI.

Verification passed:

- 1,346 Zig tests and14 optimization-report tests;169 targeted module tests.
- Full host suite:230 language passes,571 expected compile failures,9 expected
  runtime failures and109 smoke cases;74 section-marker checks.
- 962,560 fresh changed-source pairs,892,928 additional strong full-hardware
  repeats and7,450,624 separately identified exact identity transfers.
- 2,547,712 logical primitive pairs, checking all256 status bytes, raw CPU,
  all256 hardware-stack bytes and ordered stack bus events. Four rotating SP
  contexts include wrap; this does not claim the full Cartesian product.
- 30 negative constant premises and6 runtime read/source corruptions;
  27 stack-window negatives/4 positives;12 protocol mutations, hardware
  mutation coverage, and positive retained-snapshot controls.
- 60 paired benchmark traces and27 complete changed-corpus traces, matching
  actual instruction counts, cycles, hooks, widths and page effects.
- Six VICE steps across masked static, masked stack and nested stack sources,
  with normal interrupts and independent expected integer results.
- 103 module/placement PRGs and818 module/disk sidecars remain identical.

ReadPoint rows are unique-PC lookup tables. Canonicalizing row order preserves
every PC, logical source cell, byte, address and count; duplicate PCs reject.
An additional69,632 unchanged-domain full-hardware replays checks this fact.
Dynamic source/control event order is preserved. Core native source comparators
are the exact unchanged R192 binaries and sources. The new primitive runner
and independent staged constant certificate are archived separately.

Debug host compiler medians rise roughly6–10% on small calling examples; the
spreadsheet control is effectively flat (-0.46%). Alternating samples ran
alongside native proof work and are indicative local costs. Target cycles use
Peddle and exclude intercepted hooks; they do not include VIC/CIA/ROM timing.
This is an optimization tradeoff, with analysis reuse a future host-cost target.

Measured compiler hashes:

- Before R192: `526d774ac314b0498c62ec7926fb1e52b93b92cd84149cf380766bf2378a00dc`.
- Measured R193: `b68a3b410ee95944deae6a8cd1487c71bc2372d9c8677619815e64ccd84f984a`.
- Final rebuild after test assertion/helper changes:
  `5aa79d461d6123fa312761ecb36d27edaa3a73836d413d871f8fa1c36e1d3530`.

The final executable is separately checked for exact generated assembly equality
on every corpus/profile/generated-native/VICE input. Saved measurements remain
attributed to the executable that actually produced them. The first full unit
run exposed three stale expected instruction sequences; the updated assertions
retain call/link/return and live stores while accepting removal of dead loads.
The final full suite passes. No compiler behavior failure was hidden.

The constant/value-forwarding lesson comes from the cached Oscar64 optimizer;
Prog8's temporary push/pop simplifications motivate the next measured target.
The current ABI permits eliminating private temporary pushes/pops, so the next
pass should certify their lifetimes instead of treating inactive stack bytes as
permanent outputs. No new competitor ranking is claimed.

Immutable evidence:
[record](optimization/round193-byte-constant-masks.json),
[corpus comparison](optimization/round193-comparison.md),
[implementation patch](optimization/round193-implementation.patch),
[before](optimization/round193-before.jsonl),
[after](optimization/round193-after.jsonl),
[final audit](optimization/round193-final-audit.json).
