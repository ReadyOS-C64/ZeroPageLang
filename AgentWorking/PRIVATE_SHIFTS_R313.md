# R313 • Shift consecutive private words in memory

The compiler now produces both [R312 trial](FALLTHROUGH_R312.md)
images byte for byte. Relative to `14b0526`, each of two division
benchmarks loses 14 PRG bytes and 576 cycles per input. Both call a
static division engine twice. The wrapper passes full words using the
indicated convention. See the [measurements](optimization/round313-word-shifts.json)
for hashes, per-input cycles, resource usage, controls and the next trial.

| Parameters | PRG bytes | Cycles over 5,687 inputs | Cycle reduction | Working RAM | Hardware stack peak | Software write high water |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Stack | 522 → 508 | 40,388,264 → 37,112,552 | 8.11% | 23 | 8 | 4 |
| Static | 453 → 439 | 39,552,275 → 36,276,563 | 8.28% | 25 | 8 | 0 |

All 11,374 division cases improved. The other 5,712 cases in the
26-profile comparison stayed unchanged. Since R311, stack division
uses 9.62% fewer cycles and 8.14% fewer bytes. Static division uses
9.53% fewer cycles and 4.77% fewer bytes. The RAM columns and
zero-page use did not change. These are same-source ZeroPage measures.

## Why the second shift matters

[Oscar64 rejects shift movement across a live carry](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L46659-L46677).
[Prog8 treats shifts and rotates as memory writers](https://github.com/irmen/prog8/blob/e3e7ab57a03561d92c0123267afaf3eb4fe2b941/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L418-L466).
The ZeroPage pass requires two adjacent private word shifts with
no intervening label, jump or comment. It binds the two source words
to separate storage in the same static function and proves both words
disjoint from compiler scratch. The program can also have private stack
callers. Public functions, module roots, explicit placements and unsafe
or unproved storage retain the prior code.

ASL shifts the low byte and ROL shifts the high byte using carry.
The second ASL overwrites the first carry. Both shifts still publish
the high byte to scratch. Only the second needs to reload the low
byte into A and Y. X already holds the high byte. The final carry
comes from the original top bit of the second word, and N and Z
describe its result low byte. Other flags and SP remain unchanged.
The pair takes 46 cycles in place of 64, with ten instructions in
place of 22. Each benchmark executes the pair 32 times. The compiler
rechecks ownership, control, image observers, exact encoded size and
branch page costs after shortening.

## Verification

* The [native replay](../scripts/verify_private_shifts.py) reassembles
  both images to bind instruction boundaries and checks all surrounding
  instructions. Peddle runs 11,886 pairs across both parameter conventions,
  including 512 additional status and stack configurations. Decimal cases
  check equivalence only. It checks 377,280 shift pairs, 18,900,273 other
  paired steps, 59,430 paired calls and 118,860 own-return bytes per side.
  Each shift pair has an independent register, flag, timing, memory and
  write-order oracle. Every ASL and ROL must write the old value before
  the new value. All eight deliberate faults are detected.
* The independent static replay passes 147,834 pairs. The host corpus
  retains all 362 images, 356 timings and 853 module sidecars. Across the
  319 matching R137 inputs, savings remain 10,267 bytes and 136,532
  cycles. All 552 production controls and 45 installed builds match.
  Spreadsheet and both Tic-tac-toe images are unchanged.
* The full checks cover 1,808 Zig tests, 46 Python tests, optimization
  report checks, 96 demos, 74 sections and both Spreadsheet builds.
  Normal IRQ VICE passed 26 plans, 52 steps and 234 cases. The
  [test guide](../docs/testing.md) includes replay commands.

## Next opportunity in the application

The [Spreadsheet experiment](optimization/round313-sheet-probe.py)
runs the real math_divide entry in the complete standalone image.
This variant saves the low byte with PHA and PLA. The trial preserves
those stack operations, uses in-memory shifts, jumps over padding,
and leaves all 2,148 original labels fixed. All bytes outside the
48-byte edit remain exact. Peddle checks independent division results,
CPU, SP and every final RAM byte outside that span across 5,687 calls
including zero divisors. Cycles fell from 24,333,525 to 23,150,629,
a 4.86% reduction in the routine. Both PRGs are 35,058 bytes. This
trial does not time the UI or change compiler output. Before applying
it generally, account for possible code or storage observers across
inline assembly, pointer arithmetic, interrupts and banking.

The original standalone assembly has two JSRs to math_divide.
Outside the routine and its frame the only symbolic references are
the two sets of parameter stores and calls. The image contains 70
inline assembly blocks and 264 lines with indirect Y addressing.
A label search alone cannot exclude indirect references. The next
proof must address the exact code interval [$0e14,$0e44), bits at
$0e99, quotient at $0e9b and high shift scratch at $8f2e. Check
each placement afresh for every build.
