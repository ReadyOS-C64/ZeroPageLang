# R326 · Reuse the record pointer across field accesses

Against [R325](RECORD_CLEAR_R325.md), the two unmodified Sidetris
sources produce **660 and 550 fewer PRG bytes**. Clearing four columns
takes 5,810 fewer CPU cycles in either build. This measures the native
routines in the linked games with Peddle. It excludes the driver,
interrupts, VIC stalls and ROM activity. No frame rate is inferred.

| Build | PRG bytes | Reduction | Resident bytes | Mutable bytes | Zero-page bytes |
|---|---:|---:|---:|---:|---:|
| Matched | 12,716 → 12,056 | 5.19% | 12,734 → 12,074 | 548 | 20 |
| Matched, tuned | 11,838 → 11,288 | 4.65% | 11,856 → 11,306 | 516 | 20 |
| Inline assembly control | 16,830 → 16,830 | 0% | | | |

Resident size counts loaded RAM and the addresses actually used in
zero page. All ordinary mutable bytes were already loaded. Both use
the same 20 zero-page addresses as before. These figures exclude
the hardware stack. Neither game reserves a software stack.

| Linked operation | Matched cycles | Fewer | Tuned cycles | Fewer |
|---|---:|---:|---:|---:|
| Hard drop | 38,451 → 37,009 | 3.75% | 31,655 → 31,221 | 1.37% |
| Clear four columns | 24,313 → 18,503 | 23.90% | 23,825 → 18,015 | 24.39% |
| Rotate near floor | 2,618 → 2,576 | 1.60% | 2,354 → 2,312 | 1.78% |
| Default interval | 317 → 303 | 4.42% | 212 → 199 | 6.13% |
| Layout with zero score | 314,898 → 314,831 | 0.02% | 276,763 → 276,662 | 0.04% |
| Move and flush | 6,628 → 6,404 | 3.38% | 6,341 → 6,183 | 2.49% |

## Why this works

The [Oscar64 loop analysis](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L22495-L22562)
checks whether stores or calls can change a load. The corresponding
ZeroPage opportunity is the repeated copy from a two-byte argument
in ordinary RAM to the compiler's indirect addressing pair. Two
absolute loads and two zero-page stores cost ten bytes and fourteen
cycles. The four-column case executed that sequence 416 times. It now
executes once. The index calculation and each access through Y remain
in place. The linked images have 189 → 123 and 170 → 115 static
sites for these copies. Hard drop executes 309 → 206 and 161 → 130.
The [previous fixed-address trial](RECORD_CLEAR_R325.md#why-retain-the-dynamic-argument)
failed when the caller supplied a different board.

The [pass](../src/codegen/tass64/record_pointer.zig) runs after
register, storage and initialization cleanup. It applies two checks.

1. Locally, keep the first pair and discard a repeated setup only
   while the two values agree. Labels, control transfers, indirect
   writes, parameter accesses and unproven memory effects end reuse.
   Allow ordinary indexed reads and disjoint local or scratch traffic.
   Require the removed high-byte load's A, N and Z to die before use.
2. For private static leaves, trace each incoming argument through
   typed [call packets](../src/codegen/tass64/record_call_packets.zig)
   to a main-frame record. A const alias needs an exact reaching
   definition. Check both bytes of every setup, branches, alternative
   entries, the entry accumulator and flags, and all paths before
   the original first copy. Protect the procedure entry and pointer
   parameter from the complete 0–255 range of Y. The routine can then
   copy its actual parameter once on entry. Caller-clobbered scratch
   may be initialized even on a path that returns without using it.

The application must respect object bounds and compiler-owned storage,
including dynamic screen writes. An arbitrary out-of-bounds store could
corrupt a pointer. The checks exclude explicit observations of the image
or pointer pair, unknown indexed reads, application interrupt ownership,
inline assembly, modules, additional exports, custom memory layouts,
heaps and stack configurations. The pass requires the system interrupt
contract and the existing $FB/$FC pair. It changes no public ABI.

## Selection history

The [measurements](optimization/round326-record-pointer.json) retain the
five candidate layouts and final release replay. The first leaf pass
saved 270 bytes per build. Extending table reads saved another ten.
Broader straight-line reuse saved 530 and 440 bytes against R325.
The most aggressive trial saved 700 and 580, but a taken branch in a
1,000-iteration loop crossed the $2900 boundary. Matched layout slowed
by 894 cycles. Ending reuse at direct accesses to the parameter left
40 and 30 more bytes in the two PRGs and removed this regression.
Future changes can move the branch again. Measure the full images.

## Calling conventions

Both compilers produced the following identical measurements. Cycle
counts sum the timed calls over each input set. The last two columns
show the highest software-stack write extent and additional hardware
stack peak. Stack variants reserve 256 bytes. Static variants reserve
none. The paired measurements cover 2,310 cases per compiler.

| Benchmark | Cases each | PRG bytes static / stack | Cycles static / stack | Software bytes static / stack | Hardware bytes static / stack |
|---|---:|---:|---:|---:|---:|
| Branch | 257 | 285 / 297 | 1,413,189 / 1,236,500 | 0 / 3 | 7 / 6 |
| Leaf | 225 | 358 / 382 | 122,953 / 130,861 | 0 / 4 | 6 / 6 |
| Nested | 225 | 447 / 475 | 138,290 / 143,260 | 0 / 16 | 9 / 8 |
| Word sum | 224 | 292 / 343 | 2,807,968 / 3,506,432 | 0 / 14 | 8 / 9 |
| Word expression | 224 | 326 / 371 | 4,470,304 / 5,104,832 | 0 / 16 | 10 / 10 |

The supplemental stack replay initially failed on the saved link in
both identical binaries. The current helpers restore FP directly.
The [driver](../scripts/verify_static_calls.py) recognizes this entry
sequence on both sides. The [Peddle check](../tests/perf/static_call_peddle.cpp)
now rejects any read or write of the unused link bytes in this mode.
Historical comparisons retain their link checks. Run the driver with
`--before`, `--after`, `--oracle` and `--output`, then repeat with
`--word-stack`. The rebuilt oracle accepted 147,834 static and 139,968
stack pairs. All five static and twelve stack mutations failed as
expected, including wrong registers, link reads and writes, an altered
callee, an incorrect frame pointer and a changed decimal flag.

## Regression evidence

Run the [replay](optimization/round326-pointer-replay.py) with
`--before`, `--after` and a fresh `--output` directory. The sibling
Sidetris comparison project supplies the sources and Peddle library.
A standalone three-field sum returns 50 in both builds, shrinking
from 168 to 158 bytes and from 218 to 204 cycles. Each matched game
passes 1,740 assertions per compiler. The separate driver exercises
every low-byte alignment at $6000–$60FF across five procedures in
both builds. All 4,608 comparisons agree on the second record, the
untouched main record, canaries, registers, flags, zero page and
sampled RAM. The driver checks column compaction independently in
binary mode. Four other procedures also run in decimal mode.

All 1,821 Zig tests, 46 Python tests, 96 demo builds and 74 section
checks passed. The host suite covered 247 passing programs, 571 expected
compile failures, nine expected runtime failures and 109 smoke cases.
The byte-value grid exercised 207,308,800 Peddle cases. The 508-case
initializer sweep matched R325 exactly. The 45 installed profiles,
362 host images including 356 timings, 853 module sidecars and 552
production artifacts stayed unchanged. Across the 319 matching
pre-R137 sources the cumulative delta remains 10,267 fewer bytes and
136,532 fewer cycles. The Sidetris gains are outside that corpus.

VICE passed **1,632 steps across 128 distinct plans** with zero
degraded checks. Coverage includes all 96 small demos, both Tic-Tac-Toe
variants, standalone and ReadyOS Spreadsheet (376 and 469 steps),
two 110-step Sidetris runs with the deterministic clock fixture, and
26 normal-interrupt calling convention plans covering 234 cases.
Both saved workbook disk images passed independent verification.
The harness names its output directories to the second. Sixteen
successful demo runs shared a directory with a later run. Those
plans passed again with distinct manifests. Each plan counts once.
The record includes the hashes of all 128 verified manifests.
