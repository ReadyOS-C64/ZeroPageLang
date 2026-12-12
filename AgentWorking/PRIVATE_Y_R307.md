# R307 • Y across private calls

The compiler now removes dead Y loads from software-stack code and uses
Y for a saved low byte at private word returns. The baseline is R306
(`17f2d8c`). The [measurements](optimization/round307-private-y.json)
record compiler, source and PRG hashes, per-case cycles, footprints,
native traces and controls. All results below use unchanged ZeroPage
inputs. No new language syntax, ABI setting or compiler option is needed.

## What changed

[Oscar64 checks Y reads](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L1440-L1452)
including indexed addresses and calls. It also
[distinguishes call preservation](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L1778-L1785).
[Prog8 checks flag and IO dependencies](https://github.com/irmen/prog8/blob/e3e7ab57a03561d92c0123267afaf3eb4fe2b941/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L654-L695).
ZeroPage has the emitted bodies in the final assembly pass. We can
follow each real JSR into its callee and union the continuations of
every private RTS. This also handles nested calls and multiple callers.
One path using Y, even as an index, is enough to keep the old value.

* A frame selection keeps its function reachable. For a closed, called
  private function, Y alone can be dead on return despite explicit
  frame selection. Exports, entry points, modules, DLLs, placement,
  unrecognized control and raw stack observation stay protected.
  The ordinary return-demand query retains its previous policy.
* At a contiguous word tail, TAY saves the low byte and TYA returns
  it. TXA replaces N/Z before the direct high-byte ADC or SBC.
  The final TYA sets N/Z exactly as PLA did. Carry, overflow, decimal
  mode and the A/X result survive. The pair saves three cycles and
  one transient hardware-stack byte at unchanged code size.
* A literal LDY in a private word routine in a stack image can disappear
  only when Y, N and Z are all dead. Recompute demand after removing
  each definition. Retain all pointer stores and recheck access bounds,
  storage, instruction widths, branches and page crossings after layout.
  The new proof also drops the restore on the loop back edge, saving
  two bytes and 21,312 cycles per stack image beyond the R306 trial.

## Paired performance

Cycles are summed over each profile's original inputs. Sizes include
the two-byte PRG header. Hardware peak counts additional stack bytes
during the timed workload.

| Workload and ABI | PRG bytes | Cycles before | Cycles after | Reduction | Hardware peak |
|---|---:|---:|---:|---:|---:|
| Word sum, static | 303 → 303 | 3,255,520 | 3,127,648 | 3.93% | 9 → 8 |
| Word sum, stack | 366 → 360 | 3,932,672 | 3,826,112 | 2.71% | 9 → 9 |
| Word expression, static | 340 → 340 | 4,949,824 | 4,917,856 | 0.65% | 10 → 10 |
| Word expression, stack | 397 → 391 | 5,658,944 | 5,552,384 | 1.88% | 10 → 10 |
| Branch, stack | 301 → 297 | 1,278,742 | 1,236,500 | 3.30% | 6 → 6 |
| Masked parameter, stack | 291 → 289 | 1,438,905 | 1,417,465 | 1.49% | 8 → 8 |
| Byte branch, stack | 267 → 265 | 1,356,632 | 1,332,082 | 1.81% | 6 → 6 |
| XOR, static | 247 → 247 | 1,311,385 | 1,278,652 | 2.50% | 9 → 9 |

The 18 other profiles were unchanged, including the opposite ABI for
each of the last four rows. Three stack branch configurations produced
identical binaries before and after and count once. Across 17,086 cases,
1,726 improved, none regressed and the sum fell by 493,925 cycles.
Weights vary widely by workload. These figures describe the test mix.
No working RAM, software-stack write high water or zero-page footprint
changed. The two games and spreadsheet stayed byte-identical.

## Verification

* The [native word replay](../scripts/verify_private_y.py) compared
  284,544 pairs, including 4,608 decimal-mode pairs. It observed
  11,817,088 calls per side and rejected 23 faults. Each machine
  checks physical Y on each instruction. Only bound changes may
  diverge, with common Y required at consumers and on exit. The
  checker compares saved bytes, N/Z, actual A/X and status at call
  boundaries, physical parameters, pointer traffic, scratch and frames.
  Decimal cases compare the two machines directly. Separate binary
  oracles check normal results. Static replay includes overlapping
  word cases and is counted separately at 147,834 pairs.
* Seven additional stack bases per word program passed 3,136 cases.
  Three page-straddling expression builds saved four bytes instead
  of six. All 45 installed CLI outputs reproduced their PRG, assembly,
  labels and normalized map. The installed word proof also matched.
* The original host set retained 362 images, 356 timings and 853
  module sidecars. All 552 production controls matched R306. Against
  the saved R137 pre-optimization data, 319 comparable sources retain
  the cumulative development delta of −9,600 PRG bytes and −136,465
  host cycles. The earlier R274 allocation work remains provisional.
* The old loop test expected a dead LDY at final output. It now checks
  the loop pass before Y optimization and the exact final program.
  All 1,805 Zig tests, 46 Python tests, the optimization report, 96
  small demos, 74 section fixtures and both spreadsheet builds passed.
  A fresh R304 replay matched all its rows and fault results.
  VICE passed 216 checks of complete calls across 24 programs with
  normal interrupts. A launcher changed only the BASIC SYS digits in
  the original PRG and checked outputs and stack restoration.

## Next game experiment

The [assembly probe](optimization/round307-scratch-probe.py) checks
all six two-byte argument slots by label on both sides at every
GETIN stop. Both previous 24 and 26-byte deletion variants changed
the high byte of slot 1 and the low bytes of slots 3 and 4 at
1,251, 1,251 and 1,202 stops respectively in each game. The keyboard
and display traces alone missed this.

Keep the slot 3 index update. Move the slot 1 high byte and slot 4
cursor stores to loop setup when those registers already hold the
right values. After eliminating five overwritten stores, two X loads
and one A load, the experimental images save 22 bytes each. Cycles
fall from 13,814,180 to 13,574,364 and 13,741,981 to 13,502,181.
No case regressed and all scratch bytes matched at all 1,251 stops
per game. The probe also checks registers and game state at GETIN,
ordered display writes, stack peak and return targets. This remains
a trial. It does not establish the required A/X and flag proof at
the internal call, or check every intermediate scratch read.
