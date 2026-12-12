# R292 · Keep a display loop's working values in registers and its pointer

The compiler saves **252 cycles per binary cell and 2,268 cycles per
board** over [R291](INDIRECT_DISPLAY_R291.md) at `25ca790`. It uses
existing padding and reserves no new RAM. These are measurements of
the two unedited ZeroPage games on Peddle. No cross-compiler ratio
is implied.

| Measurement | Original R291 → R292 | Idiomatic R291 → R292 |
|---|---:|---:|
| PRG bytes | 6,750 unchanged | 6,943 unchanged |
| Loaded bytes | 6,748 unchanged | 6,941 unchanged |
| Frame / scratch / runtime bytes | 243 / 19 / 1 unchanged | 231 / 19 / 1 unchanged |
| Startup cycles to first input | 20,449 → 18,181 | 20,355 → 18,087 |
| Keyboard cycles, 272 cases | 16,413,642 → 14,692,230 (−10.49%) | 16,341,487 → 14,620,075 (−10.53%) |
| Full render cycles, 10,240 cases | 203,948,016 → 180,723,696 (−11.39%) | 204,042,736 → 180,818,416 (−11.38%) |
| Board cycles, 4,608 cases | 59,523,488 → 49,072,544 (−17.56%) | 60,145,568 → 49,694,624 (−17.38%) |
| Direct cell cycles, 81,920 cases | 146,113,912 → 135,791,992 | 146,441,592 → 136,119,672 |
| Hardware stack peak, startup / play | 10 / 16 unchanged | 10 / 16 unchanged |

Across the keyboard grid the binary loop itself went from 6,826,446
to 5,105,034 cycles per game. Each executed 6,831 cells. Compared with
the [R278 baseline](optimization/round279-loop-calls.json), keyboard
cycles are down 27.03% and 27.13%, board cycles 38.21% and 37.91%,
and PRGs 10.22% and 9.56%. The complete render grid starts at R290.

## Choosing the target

In the explicit nested stack benchmark, [profiling each timed PC](optimization/round292-stack-profile.py) across
225 inputs gave 147,372 cycles and 257 calls to the inner helper at
$081d. Preparing the arguments at $0855–$0866 cost 24 cycles each.
Setting and restoring FP/SP at $0867–$086e and $0872–$0879 cost 20.
That is 6,168 argument cycles and 5,140 frame cycles. The static pair
took 138,290 cycles. Some of the argument traffic is common to both
conventions. These counts are costs, not an estimate of removable work.
The renderer had a larger fraction of redundant traffic per invocation.

Oscar64's [LoopRegisterXYMap](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L27882-L28212)
tracks entries, exits, register use and both bytes of indirect pointers.
Its [RemoveSimpleLoopUnusedIndex](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L51525-L51622)
starts from the successor's live values. Prog8's
[index forwarding](https://github.com/irmen/prog8/blob/e3e7ab57a03561d92c0123267afaf3eb4fe2b941/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L467-L492)
also checks intervening effects. The ZeroPage loop must restore its
private bytes at exit. Y is busy during both display stores.

## Implementation and limits

[The pass](../src/codegen/tass64/rotate_publication.zig) runs only after
the existing private recurrence, rotation, occupancy and display placement
proofs succeed. It checks the exact producer code and continuation,
the startup gap, the two external edges, internal references, the
stride table and disjoint ordinary RAM bytes. It checks observers of
both retargeted JMP operands as well as the startup region. It keeps
every label outside that region at the same address. Failure retains
the previous placement. No additional public roots, modules, DLLs,
custom placements or software stack conventions are admitted.

* X holds the high offset. The low byte survives at $fb through both
  stores. Only $fc changes between them. The next ADC uses $fb and
  takes carry clear from the successful unsigned comparison.
* The inlined glyph helper still receives its real pixel parameter
  each iteration. Reloading it into Y after the second store allows
  INY and CPY to replace the counter update, reload and compare.
* At exit, store the final count, decrement Y and restore the capture,
  offset helper parameter and argument scratch. Restore both result
  words from X and $fb. The comparison set carry, the final loads
  restore A, Y and N/Z, and V survives from the last address calculation.
  Mask operations, display order and decimal continuation are unchanged.
* The exit occupies 31 former alignment bytes at $08e1. The 100-byte
  loop becomes 78 bytes plus 22 bytes of fill. Net instruction size
  increases nine bytes inside an unchanged loaded extent. Game state
  remains at $0ab3 and $0acc.

## Evidence

The [measurement record](optimization/round292-rotate-publication.json)
and [replay](../docs/testing.md#replaying-r292-loop-publication) cover
1,656,358 paired runs plus 20,480 direct render calls. Peddle checks
each glyph cut, ordered display and mask operations, CPU state and
the eight deferred RAM bytes on exit. All real call counts, formal
bytes, stack returns and hardware peaks matched. No case slowed.
All 16 corrupted candidates failed. Per game the independent occupancy
suite checked 399,036 binary cases, 512 snapshot probes and seven
damaged images. Whole-game tests require binary arithmetic. Decimal
cell and helper probes remain separate. The existing decimal count
failure at seven remains outside the whole-game ABI.

The 14,708 timed inputs in eight static/stack pairs retained all cycle,
size and memory measurements. Among 362 host images only the two games
changed. All 356 timed host fixtures and 853 module artifacts matched.
The 319 matched R137 sources still save 8,923 bytes and 133,845 host
cycles cumulatively. R274 remains provisional. The game timings above
are measured separately from the host fixture totals.

ReleaseSafe passed 1,776 tests. Host checks passed 247 language cases,
571 expected compile failures, nine expected runtime failures and 109
smoke cases. The 96 demos, 74 section fixtures, 46 Python tests, five
report steps and spreadsheet disk builds with fixtures passed. Only
two of 552 production artifacts changed. The installed compiler
reproduced all 45 checked PRGs, assembly files, label files and
normalized maps, and the entire native proof. VICE passed all 23
interactive steps per changed game with normal ROM and IRQ handling.

## Separate size experiment

The [assembly probe](optimization/round292-layout-probe.py) lifts
five identical display pairs across a comparison. The original game
saves 45 bytes with identical keyboard timing. In the idiomatic game
removing the old padding as well saves 79 bytes but adds 667 cycles
across 272 cases. The branches to the last outcome and the message
alternative cross pages. Exchanging the message and outcome sections
and spending five bytes of padding recovers 74 bytes with 44 fewer
cycles and zero keyboard regressions. This experiment has only the
keyboard oracle. It is excluded from compiler results and requires
proof of relocated reads, control, table placement and full replay.
