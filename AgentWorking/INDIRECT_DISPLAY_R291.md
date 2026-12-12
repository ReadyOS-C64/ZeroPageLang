# R291 · Compact display code in two complete applications

The [R290](GAP_CLEAR_R290.md) compiler at `a69ec93` is the immediate
baseline. The two unedited programs save **693 and 659 loaded bytes**.
This is primarily a size improvement. Each game spends about 0.56%
fewer CPU cycles in the deterministic Peddle keyboard replay.

| Metric per game | Original before → after | Idiomatic before → after |
|---|---:|---:|
| PRG bytes | 7,443 → 6,750 (−9.31%) | 7,602 → 6,943 (−8.67%) |
| Loaded bytes | 7,441 → 6,748 | 7,600 → 6,941 |
| Static frames / scratch / runtime bytes | 243 / 18 / 1 → 243 / 19 / 1 | 231 / 18 / 1 → 231 / 19 / 1 |
| Startup cycles to first input, one run | 20,572 → 20,449 | 20,477 → 20,355 |
| Keyboard cycles, 272 scenarios | 16,506,173 → 16,413,642 | 16,432,968 → 16,341,487 |
| Full render cycles, 10,240 trials | 205,129,712 → 203,948,016 | 205,200,880 → 204,042,736 |
| Board alone, 4,608 trials | 59,523,488 unchanged | 60,145,568 unchanged |
| Hardware stack peak at startup / in play | 10 / 16 unchanged | 10 / 16 unchanged |

The save byte at $09d0 consumes one byte of existing private fill.
One fill byte remains after the unrolled clear. No additional zero
page, stack or arena is reserved. Both programs use 17 runs of
literal stores and five shared suffixes. The idiomatic version pays
34 bytes after a return to avoid introducing branch page crossings.
Its 33-byte set of immutable tables moves from $2106 to $1edf.
The game records stay at $0ab3 and $0acc respectively.

Compared with the same sources in [R278](optimization/round279-loop-calls.json),
PRG size is down 10.22% and 9.56%, startup cycles 19.87% and 19.94%,
keyboard cycles 18.48% and 18.54%, board cycles 25.05% and 24.86%.
The new full render domain has an R290 baseline only. These measurements
compare ZeroPage versions. They establish no performance ratio to another
compiler.

## How the compiler establishes safety

Oscar64's [common sequence analysis](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L29373-L29420)
checks incoming edges, operands and register requirements. Prog8's
[index forwarding](https://github.com/irmen/prog8/blob/e3e7ab57a03561d92c0123267afaf3eb4fe2b941/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L470-L492)
guards against intervening writes, volatile memory and control entries.
R291 reuses the [R288 store planner](DISPLAY_RUNS_R288.md) with a
separate admission check for indirect memory. Keeping X in private
RAM for a run allows common color stores and identical return paths
to share code. The last immediate load restores A and N/Z.

The hard part is moving the scratch operands near the beginning of
the program. A corrupted count can write through the adjacent pointer.
An unbounded board subscript could read changed instructions. The new
[source analysis](../src/codegen/tass64/occupancy.zig) accepts a narrow
record layout with a prefix array, a byte log, two word histories, a
counter and a nonempty tag. It derives field and function roles from
the parsed program. It requires a single initialized owner and tracks
immutable aliases and matching formal roles through retained functions.

* At stable points, count ≤ occupied slots ≤ capacity. Reset clears
  the slots and counter without intervening calls or exits.
* An insertion must guard the same immutable index against capacity
  and test that its slot is empty. A nonzero tag fills the slot. The
  previous count indexes the log and the next count indexes history.
  With nine slots the last legal history byte is at offset 57.
* A temporary mark can only replace an empty slot. The intervening
  call receives the prefix alone. Its reachable operations have no
  owner pointer through which to append or reset. Restoration must
  precede the next control decision.
* The checker propagates bounds through range captures, constant
  tables and immutable copies. It refuses unsupported effects,
  unchecked reads, escaping addresses and additional public roots.
  The binary arithmetic contract in [the ABI](../docs/abi.md) applies.
  The separate decimal probes continue to demonstrate count corruption
  at seven. Decimal mode is outside the whole-game contract.

The native checks reuse closed-image control validation, actual copy
widths and per-function register ranges. For compiler tables reached by
nonlocal control, all 256 potentially indexed bytes must remain
unchanged, including operand references. The pass checks every existing
label, requires all loaded record addresses to remain fixed and checks
branch pages after reassembly planning. Only a strictly smaller image
qualifies. Unsupported shapes keep the previous output. No game source,
public module, DLL or stack convention changed.

## Verification

The [measurement record](optimization/round291-indirect-display.json)
and [replay instructions](../docs/testing.md#replaying-r291-indirect-display-placement)
cover 1,656,358 existing native comparisons and 20,480 extra calls to
the complete renderer. The new grid spans modes, outcomes, turns,
messages, two cursors, four stack positions and 32 D-clear status
inputs. It executes 9,216 shared jumps per game. There are no slower
cases. Direct cell and helper tests retain their existing decimal
inputs. An exploratory D-set full-render call failed the binary board
oracle on both compilers. The additional grid uses the same D-clear
contract as the existing keyboard and board tests.

The differential compares mapped data, CPU state, ordered writes,
IO and actual stack return bytes on each image. It matches by owning
function inside the four rewritten functions and by instruction
elsewhere. The checker accounts separately for each save and reload.
A jump to a shared suffix is included in measured cycles. All 16
damaged display images were rejected. The independent occupancy run
covered 399,036 binary cases per game, 512 address probes per game
and 14 damaged images. Installed replay reproduced both results.
The source tests include renamed programs and 28 adverse mutations.

ReleaseSafe passed 1,776 tests. The host suite passed 247 language
cases, 571 expected compile failures, nine expected runtime failures
and 109 smoke cases. All 356 timed host programs and 853 module
sidecars matched. Only the games changed among 362 corpus images,
41 benchmark images and 552 production artifacts. The eight static
and stack pairs retained all 14,708 per-input timings, sizes and
memory footprints. The 319 matched R137 sources now save 8,923 bytes
and 133,845 host cycles cumulatively. R274 remains provisional.

All 96 demos, 74 section fixtures, 46 Python tests, five report steps
and spreadsheet D64/D81 builds with fixtures passed. The installed
compiler reproduced 45 PRGs, assemblies, label files and normalized
maps. VICE completed 23 interactive steps per changed game with
normal ROM and IRQ behavior and no degraded steps.
