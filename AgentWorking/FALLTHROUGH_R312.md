# R312 • Fallthrough after proven checks and shifts

Against [R311](SHARED_LINKS_R311.md) at `f0bf7fb`, 11,821 of 17,086
timed benchmark cases improved across 26 profiles. The other 5,265
were unchanged. The [record](optimization/round312-fallthrough.json)
includes hashes, per-input changes, memory, negative controls, the
separate host corpus and the next experiment. Duplicate discovery
images do not add to the counts.

| Parameter benchmark | PRG bytes | Peddle benchmark cycles | Reduction | Faster / total |
| --- | ---: | ---: | ---: | ---: |
| XOR stack | 358 → 329 | 2,009,128 → 1,976,395 | 1.63% | 209 / 225 |
| Nested byte stack | 337 → 311 | 2,214,549 → 2,159,163 | 2.50% | 238 / 257 |
| Divide stack | 553 → 522 | 41,062,943 → 40,388,264 | 1.64% | 5,687 / 5,687 |
| Divide static | 461 → 453 | 40,098,227 → 39,552,275 | 1.36% | 5,687 / 5,687 |

The XOR and nested byte static controls did not change. The two divide
wrappers call the same static arithmetic implementation with different
parameter conventions. Working RAM for the four rows stays at 20,
15, 23 and 25 bytes respectively. Hardware stack peaks remain 10, 8,
8 and 8. Software stack write high water and distinct zero-page bytes
are unchanged throughout. PRG byte deltas measure the resident image.

## Why this works

[Oscar64 redirects edges through empty blocks](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L17035-L17069)
and maintains the predecessor sets of both successors.
[Prog8 guards neighboring transfers](https://github.com/irmen/prog8/blob/e3e7ab57a03561d92c0123267afaf3eb4fe2b941/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L782-L798)
because adjacent jumps can be a table. ZeroPage has a particularly
useful case where two earlier optimizers generated fixed-size regions.
Each leaves one unconditional jump over known padding. For proven
constant guards there is also a now unreachable overflow stub.

Keep the actual output of the proven selectors until the last layout.
Require exact equality and a private image. A changed later pass
invalidates the snapshot. Validate the sole outgoing transfer, section,
labels and incoming references. Keep the compare and original flag
effects, live guards, trap and calls. Remove adjacent unlabeled duplicate
returns and jumps whose target already follows them where possible.
If needed retry with those extra edits or the alignment edits disabled.
Reject a new taken-branch page penalty. Check both images for physical
address, hardware-stack and code observers. Modules, extra exports,
explicit zero-page declarations and placements are excluded.

R311's best guard-only experiments saved 25, 20 and 18 bytes in the
three stack rows. Removing the additional transfers and returns saves
another 4, 6 and 13 bytes. Removing a jump inside the arithmetic loop
also benefits the static wrapper. The fixed-size stage remains available
for images where the final relocation cannot be justified.

## Verification

* The [paired replay](../scripts/verify_compact_fallthrough.py)
  reassembles old and new images with independent instruction labels.
  Each reassembly must reproduce the corresponding PRG. The checker
  allows an explicit set of deletions and pairs the other instructions
  including cold paths. Peddle checks 12,880 pairs, 35,628,518 matched
  steps, 623,258 removed jumps, 369,391 paired calls and 738,782
  return-address bytes per side. The comparison covers CPU, effective
  reads, writes, hardware-stack traffic, restored FP/SP, relocated
  objects and independent binary results. The extra decimal-mode tests
  check equivalence only. All 16 deliberate faults failed as expected.
* The separate static check passed 147,834 pairs. The 362 host inputs
  include 356 timed inputs. Nine changed, saving 580 bytes and 4,031
  cycles with no regressions. Two stack recurrence fixtures account
  for 3,939 cycles. Against the 319 matching R137 sources the cumulative
  savings are 10,267 bytes and 136,532 cycles. The newer fixtures
  explain the different populations.
* All 853 module sidecars and 552 prior production images match.
  Spreadsheet and both complete Tic-tac-toe images are unchanged.
  The 45 installed compiler checks, 96 demos, 74 section checks, both
  Spreadsheet builds, 1,808 Zig tests, 46 Python tests and optimization report tests passed.
  Normal IRQ VICE passed 26 plans, 52 steps and 234 cases, including
  all four changed rows and their static or stack controls.
  [Replay instructions](../docs/testing.md) cover the native checks.

## Next experiment

A [separate Peddle trial](optimization/round312-shift-probe.py)
replaced two adjacent shifts of private words in each divide loop.
Absolute ASL and ROL can shift each word in place. The second shift
overwrites the first one's register results. Both scratch stores remain.
Restore A, X, Y and flags at the end. Across 5,687 inputs per ABI this
saved 576 cycles on every input and 14 bytes per image. Stack used
37,112,552 cycles and 508 bytes. Static used 36,276,563 and 439.
This measures a candidate only. Native read-modify-write instructions
add bus writes. Require owned ordinary RAM, disjoint objects, no
interior entry or address observer and full state checks before adoption.
