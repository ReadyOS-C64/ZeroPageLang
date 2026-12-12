# R285 · Compact initialization and reuse the gap for call arguments

Both unmodified Tic-Tac-Toe programs use **eight fewer loaded bytes**
and reach the first keyboard read **305 cycles earlier** than
[R284](SELECTOR_REGISTER_R284.md) at `58266f4`. The initializer itself
fell from 584 to 279 cycles. The saving occurs once per launch.

| Peddle domain | Pairs per game | Original cycles before → after | Idiomatic cycles before → after |
|---|---:|---:|---:|
| Startup to first input | 32 | 764,064 → 754,304 | 761,024 → 751,264 |
| Keyboard and gameplay | 272 | 18,887,301 → 18,804,341 | 18,814,096 → 18,731,136 |
| Renderer | 4,608 | 71,843,732 unchanged | 72,465,812 unchanged |
| Direct cell | 81,920 | 158,354,768 unchanged | 158,682,448 unchanged |
| Direct helpers | 741,347 | 56,341,651 unchanged | 56,435,554 unchanged |

The first two domains save 1.28% and 0.44% respectively. Keyboard runs
include startup and deterministic GETIN events. Human waiting is excluded.

| Program | PRG before → after | Loaded before → after | Static frames | Scratch | Runtime data | Hardware peak, startup / keyboard |
|---|---:|---:|---:|---:|---:|---:|
| Original | 7,451 → 7,443 | 7,449 → 7,441 | 243 | 18 | 1 | 10 / 16 |
| Idiomatic | 7,610 → 7,602 | 7,608 → 7,600 | 231 | 18 | 1 | 10 / 16 |

R279 through R285 together save 75 bytes per game relative to R278.
Startup cycles fell 7.64% and 7.67%, keyboard cycles 6.61% and 6.63%,
and renderer cycles 9.54% and 9.46%. These figures compare the same
ZeroPage sources across versions. They do not establish parity with
other compilers.

## Mechanism

Oscar64's [native value forwarding](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L4306-L4322)
checks both register equivalence and flag demand for TXA. Prog8 recognizes
[duplicate initialization](https://github.com/irmen/prog8/blob/e3e7ab57a03561d92c0123267afaf3eb4fe2b941/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L269-L290)
by checking values and destinations. ZeroPage tracks actual immediate
bytes through register transfers and ordinary stores at the entry point.
It requires the same N/Z bits for each skipped definition. Every user
store remains in order. An identical scratch store can disappear only
after the same physical byte was already written.

The two games drop 78 loads or transfers and 38 repeated scratch byte
writes. Two more immediate loads become TXA. These changes save 252
bytes in the straight-line prefix. A JMP costing three bytes and three
cycles skips the reclaimed space. The prefix has no calls or interior
labels and stops before the first symbolic address load.

The pass follows successful constant placement in closed static images.
The source and native scans exclude public roots, explicit placements,
external observers and unknown control. A scan protects numeric data
accesses, full unsigned indexed ranges, and address-taken frames with
the source index enclosure. The X copy refinement requires an exact
zero start, INX, CPX and BNE backedge and no alternate body entry.
A zero comparison keeps the full 256-byte range.

The pass considers every operand referring to the final call scratch
section. A potentially observable operand pins its word and all earlier
words. The global source index enclosure is 1,248 bytes in these games.
It covers early operands for arguments 0 and 1. Only words 2 through 5
move, to $09d1–$09d8. The updated maps show two main code sections with
the eight-byte scratch section between them. The remaining 241 bytes
of padding count toward the PRG. All 22 relocated operands still use
absolute addressing. Game state, arithmetic scratch, other data,
branches, calls and return addresses keep their original locations.

## Verification

The [machine record](optimization/round285-startup-placement.json) and
[replay](../docs/testing.md#replaying-r285-startup-placement) bind the
complete output bytes, map sections and all relocated operands. The
checker compares 64 game stores and the first two temporary writes in
order. It verifies all repeated temporary writes, register and flag
state, timing, memory and the first live PC. It then checks the rest
of the program instruction by instruction, mapping only the four moved
words. Both real application grids and an isolated entry grid run in
Peddle. The latter covers all 64 status combinations and 256 initial
byte patterns per game, including decimal mode.

All 1,656,358 application pairs passed. All 36 damaged images were
rejected. The eight static and stack pairs tied across 14,708 inputs
on timing, PRG size, working memory and stack peak. Only the games
changed in the 41 surveyed images and 552 production images. All 356
timed host fixtures and 853 module sidecars matched. Across 319 unchanged
R137 sources, development totals are down 7,083 bytes and 130,532 cycles.
R274 allocations remain provisional.

All 1,761 ReleaseSafe tests, 30 Python tests, five report steps, 96
small demos, 74 section fixtures and both spreadsheet builds passed.
Host coverage included 247 language successes, 571 expected compile
failures, nine expected runtime failures and 109 smoke cases. Both
games passed all 46 interactive VICE steps. The installed compiler
reproduced the 45 checked PRGs, assembly files, labels and normalized
maps.

## Next experiments

The [assembly probes](optimization/round285-probes.json) include a
12-byte move with the same startup result. It requires proving tighter
bounds on the first two argument words. The earlier 237-byte layout
also moves arithmetic scratch and still needs the record invariants
in the [R284 investigation](SELECTOR_REGISTER_R284.md).

The separate binary recurrence probe uses LDY and absolute,Y to index
the stride, keeping the selector until the two STY instructions. Only
the decimal return reloads Y. The probe saves 324 cycles to first input
per game. A production pass must prove the two selector captures equal,
exclude intervening writes, check N/Z through the next LSR and preserve
the decimal helper's physical entry and return contract. This result is
excluded from R285.
