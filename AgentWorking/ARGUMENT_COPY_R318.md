# R318 • Reuse incoming word arguments in private calls

Both word workloads save six cycles per iteration over [R317](COUNTDOWN_R317.md)
at `b8c0eda`. Each row runs the same 224 seed/count inputs. Each
contains 208 faster cases and 16 zero-trip ties. The biggest saving
is 1,530 cycles at count 255. All four PRGs match the R317 trial.

| Workload | Parameters | PRG bytes | Peddle cycles | Reduction | Working RAM | Hardware peak | Software write high water |
|---|---|---:|---:|---:|---:|---:|---:|
| Sum | Static | 303 → 298 | 3,127,648 → 3,063,712 | 2.04% | 21 | 8 | 0 |
| Sum | Stack | 350 → 346 | 3,698,240 → 3,634,304 | 1.73% | 13 | 9 | 14 |
| Expression | Static | 340 → 335 | 4,917,856 → 4,853,920 | 1.30% | 23 | 10 | 0 |
| Expression | Stack | 381 → 377 | 5,424,512 → 5,360,576 | 1.18% | 13 | 10 | 16 |

Working RAM, stack peaks and zero-page usage stayed fixed. The static
builds touch two zero-page bytes during measurement, the stack builds
four. A stack build still reserves 256 bytes. Loaded RAM falls by the
same amount as PRG size. Across all 26 profiles, 832 of 17,086 cases
got faster and 16,254 tied. See the [measurements](optimization/round318-argument-copy.json)
for source and image hashes, inputs, controls and comparison data.

## What travels across the call

[Oscar64 maps caller-saved temporaries and promotes static stack parameters](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L33163-L33176)
after building data flow. [Prog8 checks the identity and lifetime of Y before dropping an index reload](https://github.com/irmen/prog8/blob/e3e7ab57a03561d92c0123267afaf3eb4fe2b941/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L472-L500).
ZeroPage uses a narrower fact at the entry of a private wrapper.
All incoming direct calls must put the second argument in A/X
and store it into the same pair of formal bytes on both carry paths.

* Static calls also leave the low byte in Y. Copy the first word
  low first using A, keep X and restore A and N/Z with TYA.
* Stack calls leave Y equal to the low byte of the frame top.
  Copy the first word with Y, restore Y with an immediate load
  and leave A/X alone. The next frame setup overwrites N/Z.

Two absolute reads disappear in exchange for one two-cycle
instruction. The wrapper writes each argument where and when it
did before. The earlier R315 trial saved more cycles by preparing
a future frame in the caller, exposing writes above the live stack.
This version leaves the call boundary intact.

The pass accepts one matching wrapper per image. It checks typed
private word formals, disjoint static slots or exact parent and child
frame bounds, incoming paths, branch references and final layout.
Exports, unknown entry points, opaque assembly, hardware stack
observers and uncertain locations prevent the rewrite. The public
ABI stays unchanged.

## Verification

* The [Peddle replay](../scripts/verify_argument_copy.py) covers
  284,544 paired executions, including 1,152 decimal inputs per
  profile. It checks the exact read sites, addresses and order,
  argument bytes, registers, flags, stack frames, writes and cycle
  savings. All 32 deliberately damaged images were rejected.
* The existing static checker covers 147,834 pairs. The two
  division builds and their Oscar64 and Prog8 comparisons remain
  at R317. The word measurements above compare ZeroPage revisions.
* All 362 host images and 853 module sidecars are unchanged.
  The 319 host sources matching R137 retain savings of 10,267 PRG
  bytes and 136,532 cycles in aggregate. All 552 production controls
  and 45 installed images remain exact. No full application gain
  is attributed to this pass.
* Verification includes 1,809 Zig tests, 46 Python tests, the report
  checks, 96 small demos, 74 section checks, both Spreadsheet builds
  and 234 normal IRQ VICE cases over 52 steps.
