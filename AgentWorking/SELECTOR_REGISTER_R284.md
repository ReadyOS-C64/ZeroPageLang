# R284 · Keeping a word result across a predicate

The compiler now uses Y to copy an argument while a low address byte
remains in A. Each path saves one absolute reload, four cycles per
pixel and **324 cycles per board redraw** in both Tic-Tac-Toe programs.
The baseline is [R283](CARRY_GUARD_R283.md) at `076d391`.

| Peddle domain | Pairs per game | Original cycles before → after | Reduction | Idiomatic cycles before → after | Reduction |
|---|---:|---:|---:|---:|---:|
| Board redraw | 4,608 | 73,336,724 → 71,843,732 | 2.04% | 73,958,804 → 72,465,812 | 2.02% |
| Startup to input | 32 | 774,432 → 764,064 | 1.34% | 771,392 → 761,024 | 1.34% |
| Keyboard and gameplay | 272 | 19,133,217 → 18,887,301 | 1.29% | 19,060,012 → 18,814,096 | 1.29% |
| Direct cell | 81,920 | 161,303,888 → 158,354,768 | 1.83% | 161,631,568 → 158,682,448 | 1.82% |
| Direct helpers | 741,347 | 56,341,651 unchanged | 0% | 56,435,554 unchanged | 0% |

R279 through R284 together save **1,644 cycles per board** relative to
R278, a reduction of 9.54% and 9.46%. Each PRG is 67 bytes smaller than
at R278. Timings use deterministic keyboard events, excluding human
waiting. These are comparisons of unchanged ZeroPage programs across
compiler versions. Oscar64 and Prog8 provided design references.

R284 alone leaves all section sizes and allocations unchanged.

| Program | PRG | Loaded | Static frames | Scratch | Runtime data | Hardware peak, redraw / keyboard |
|---|---:|---:|---:|---:|---:|---:|
| Original | 7,451 | 7,449 | 243 | 18 | 1 | 6 / 16 |
| Idiomatic | 7,610 | 7,608 | 231 | 18 | 1 | 6 / 16 |

## Register choice and control flow

Oscar64 checks [successor requirements and addressing-mode legality](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L27767-L27823)
before replacing an accumulator load with LDY. Prog8 checks [intervening
instructions around repeated index loads](https://github.com/irmen/prog8/blob/e3e7ab57a03561d92c0123267afaf3eb4fe2b941/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L564-L607).
ZeroPage applies these ideas to a private recurrence with a completed
source, alias and native control-flow check.

* The result in A/X has just been stored. Change the following LDA,
  STA, STA to LDY, STY, STY for direct ordinary RAM. Keep both stores.
  Reject writes overlapping the saved word, including the two mask
  updates. LSR and ROR preserve A and X and provide the branch carry.
* Both successors originally reloaded the same low byte. Preserve
  the optional CLC and retain the ADC that replaces N/Z.
  Both paths set Y to zero before the indirect write. Keep the second
  low addition because decimal ADC with a zero operand can adjust
  invalid digits and supply carry to the high byte.
* Reject outside edges into the window, including co-located labels.
  Keep three unreachable bytes after each unconditional jump. The two
  names at the join move three bytes earlier. Both branch PCs and
  targets, section sizes and all return addresses remain fixed.

## Verification

The [record](optimization/round284-selector-register.json) and
[replay](../docs/testing.md#replaying-the-r284-selector-register-change)
bind the two complete PRGs to the previous hashes and the precise
machine-code edits. The checker compares ordered accesses and both
inlined source boundaries, permits one checked private reload on the
old path, and requires exact registers, status, stack and a four-cycle
saving before the first value load. It checks the rest of each run
instruction by instruction, including actual return bytes and IO.

All 1,656,358 application pairs passed without regression. Each game
passed 32,768 extra cases covering both arms, all 256 low bytes and
64 status combinations. All 28 corruptions were rejected. The eight
static and stack pairs matched across 14,708 inputs in cycles, PRG size,
working memory and stack peak. Only the two games changed among 41
surveyed images and 552 production artifacts. The 356 timed host fixtures
and 853 module sidecars matched. Across 319 unchanged sources from R137,
development totals remain down 7,067 bytes and 130,532 host cycles.
R274 allocation work remains provisional.

The suite passed 1,759 ReleaseSafe tests, 30 Python tests, five report
steps, 96 small demos, 74 section fixtures and both spreadsheet builds.
Host checks covered 247 language successes, 571 expected compile errors,
nine expected runtime failures and 109 smoke cases. Both games passed
all 46 interactive VICE steps. The installed compiler reproduced 45
candidate PRGs, assembly files, labels and normalized maps. A fresh
replay reproduced the native measurements and fault rejections.

## Startup compaction investigation

The [binary index scan](optimization/round284-startup-observers.json)
compares the R283 images to the 237-byte packing experiment. Within
the first 256 bytes from each game origin, 16 bytes differ. All are
operands of accesses to the relocated two-byte arithmetic scratch slot.
For each history array the low-byte offset is the field offset plus
twice the counter, modulo 256. INY wraps for the high byte. The moves
array uses the field offset plus the counter.

| Store | First counter reaching a changed byte, original / idiomatic | First counter reaching the game pointer |
|---|---:|---:|
| Moves | 170 / 172 | 55 |
| X history | 80 / 81 | 23 |
| O history | 70 / 71 | 13 |

These are hypothetical unchecked inputs. To justify moving the scratch
slot, prove that the count never exceeds occupied cells. Check the empty
cell guard and nonempty mark, resets, temporary AI edits, and all other
writers and pointer origins. Include decimal arithmetic separately.
No startup experiment is included in the compiler or measured savings.
