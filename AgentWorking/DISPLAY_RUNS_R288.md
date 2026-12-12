# R288 · Compact literal stores and share return paths

On seven unchanged programs, the installed compiler removes 332 bytes
from 4,359 (7.62%) and 259 cycles from 51,055 (0.51%). The starting
point is [R287](ROTATED_LOOP_R287.md) at af2316d. Each program uses
one extra byte of private RAM, included in the new PRG size. Hardware
stack peaks tie at two bytes below main entry. No zero page is added.

| Program | PRG bytes | Host cycles | Static and scratch bytes |
|---|---:|---:|---:|
| Flow | 488 → 453 | 7,104 → 7,088 | 3 → 4 |
| Functions | 660 → 613 | 7,088 → 7,062 | 10 → 11 |
| Types | 1,064 → 1,005 | 8,232 → 8,180 | 11 → 12 |
| Struct fields | 470 → 439 | 7,053 → 7,025 | 7 → 8 |
| Source module import | 544 → 494 | 7,079 → 7,044 | 7 → 8 |
| Loop control | 632 → 573 | 7,454 → 7,400 | 4 → 5 |
| Assignment math | 501 → 450 | 7,045 → 6,997 | 7 → 8 |

A [separate fixture](../tests/fixtures/optimization/display_shared_tails.zp64)
executes both sides of a message with a common ending. Its two real
calls remain. The PRG falls from 405 to 205 bytes and execution saves
61 cycles. This deliberately favorable case is excluded from the totals.

## Design

Oscar64 [joins matching instructions on incoming paths](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L32182-L32276)
after checking register requirements. Prog8 [checks index reloads](https://github.com/irmen/prog8/blob/e3e7ab57a03561d92c0123267afaf3eb4fe2b941/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L467-L492)
against intervening writes, calls and labels. ZeroPage matches straight
runs of paired literal stores. It loads the repeating value once in X,
keeps other values in A and preserves every visible store in order.
The original X is saved across the run. Reloading it before the final
immediate LDA restores the incoming register and the final A/N/Z result.
The two absolute scratch accesses and one immediate load cost ten cycles.
A candidate must eliminate at least five immediate loads.

Two private paths with identical suffixes may share one ending. Both
must save X and load the same constant. The join starts on an immediate
LDA. Each path keeps its own incoming carry and overflow. Only a plain
return or one jump to a plain return qualifies, including an optional
identical final call sequence. Charge any extra JMP against the saving
on its own edge. Reject a new conditional branch page crossing or
a newly executed screen-clear alignment jump. The final image must
be smaller after allocating the scratch byte.

The first placement policy admits direct, static programs with ordinary
symbolic data accesses and fixed display stores. It excludes indirect
memory, unknown devices, code and hardware stack observers, configured
programs, public helpers and dynamic modules. The source import in the
table resolves to private static functions. All 853 module sidecars
match R287. No ABI or language change is involved.

## Evidence

The [round record](optimization/round288-display-runs.json) includes
source and image hashes, per-program results, baseline identity and
VICE manifests. [Replay](../docs/testing.md#replaying-r288-literal-display-stores)
runs all 64 combinations of six status bits at five stack pointers,
including wraparound. Across 2,560 pairs it checked 2,543,360 ordered
writes and 19,200 calls per side, with 6,720 private saves and restores
in the optimized executions. All nine corrupted images were rejected.
The seven changed demos passed 27 steps in VICE. The harness initially
reused second-resolution log paths. A spaced replay produced seven
distinct verified manifests.

All 1,768 ReleaseSafe tests passed with the macOS 26.5 sysroot and
the explicit Zig libc configuration described in the R137 notes.
The default SDK path failed to build libc++ for Peddle. The 30 Python
tests, five report steps, 96 demo builds, 74 section checks and both
spreadsheet disk builds passed. The installed compiler reproduced
53 images, assembly files, label sets and normalized maps. Its replay
matched the candidate results.

Of 362 host images, only the seven demos changed. The 356 timed inputs
have zero regressions. The broader 552-image audit includes six changed
duplicate builds of two demos. The separate 41-image survey stayed
byte-identical, including both games and the spreadsheet. All eight
static and stack pairs tie on all 14,708 cases for cycles, size,
working RAM and peak stack. Relative to 319 unchanged R137 sources,
the development totals are down 7,415 bytes and 130,791 cycles.
R274 remains provisional. These figures compare ZeroPage revisions.

## Extending the proof to indirect programs

The same Zig planner independently found 17 runs and five joins in
each R287 game. In an assembly experiment using the startup gap for
the save byte, both PRGs match the R287 prototypes exactly. Keep this
experiment separate from the direct compiler results above.

* The 693-byte idiomatic reduction introduces five new page crossings.
  A 34-byte fill after the first changed function avoids every new
  branch penalty. The resulting 6,943-byte program saves 659 bytes and
  uses 16,849,258 cycles across 272 keyboard trials, down from 16,940,739.
  The original keeps the full 693-byte gain with no added crossing.
* Relocating arithmetic scratch changes 16 operand bytes in reach of
  an unconstrained byte index from each game record. The nearest is
  offset 179 or 181. A smaller index can already overwrite the caller
  pointer. The actual move count, all aliases and temporary simulation
  writes still need proof. Ordinary runtime indices are unchecked.
* A prior cleanup can leave adjacent STA instructions without the
  matching LDA. The current planner stops there. Recovering the actual
  live A value can expose much longer common suffixes.
