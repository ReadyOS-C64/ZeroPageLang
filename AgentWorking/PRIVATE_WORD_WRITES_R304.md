# R304 · Remove unused private word writes across calls

Compared with [R303](EXPRESSION_STACK_R303.md) at `7c51730`, all
four programs reproduced the earlier assembly trials byte for byte.
Each row covers 224 inputs. The 208 nonzero counts improved in each
row and the 16 zero counts tied.

| Workload | PRG bytes | Cycles | Reduction | Working bytes | Hardware stack peak |
|---|---:|---:|---:|---:|---:|
| Word sum, static | 309 → 303 | 3,340,768 → 3,255,520 | 2.55% | 21 | 9 |
| Word sum, stack | 384 → 366 | 4,188,416 → 3,932,672 | 6.11% | 13 | 9 |
| Word expression, static | 346 → 340 | 5,035,072 → 4,949,824 | 1.69% | 23 | 10 |
| Word expression, stack | 415 → 397 | 5,914,688 → 5,658,944 | 4.32% | 13 | 10 |

The loaded images shrink by the same 6 or 18 bytes. Resident working
bytes, hardware peaks and zero-page touches are unchanged. Both stack
programs still reserve 256 bytes. Sum writes 10 distinct bytes instead
of 14. Expression writes 14 instead of 16 because scratch reuses two
local bytes. High water remains 14 and 16 respectively. See the
[measurements](optimization/round304-private-word-writes.json) for the
actual address ranges, individual timings, controls and replay hashes.

## Why the writes can go

[Oscar64 tracks required and provided bytes](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L31188-L31285)
when eliminating dead stores. In ZeroPage a later invocation can use
the same physical addresses for different purposes. The
[new pass](../src/codegen/tass64/private_word_writes.zig) follows
the bytes from an A/X return through actual instructions and calls.
The first mix result feeds the adjust argument directly. The final
adjust result overwrites the old state. Eliminating the intermediate
STA and STX saves eight cycles per iteration. Two more pairs in private
stack locals save another sixteen.

* Nominate at most 32 disjoint pairs. Require a private word producer
  and a typed local in the calling function. Keep the last resident
  publication. Reject public roots, modules, unknown observers, ambiguous
  frame addresses and unproven calls.
* Track both bytes independently. Union pending writes at control joins
  and revisit loops as facts change. A real retained write kills the
  pending byte. A read, including a read-modify-write or aliased load,
  makes it live. Check actual argument and saved link bytes on entry.
  At main return protect resident state and expire private stack bytes.
* Require both stores reached and neither observed. Recheck layout,
  ownership, branch page costs and frame bounds. Keep the original
  image on proof failure. No calling convention or public interface
  changed.

## Evidence

* The eight paired static and stack benchmarks ran 14,708 inputs.
  832 improved and 13,876 tied. Cycles fell from 104,756,895 to
  104,074,911. Total PRG bytes fell from 8,036 to 7,988. All four
  additional XOR profiles, 41 discovery images and 552 production
  artifacts matched R303. That includes the games and spreadsheet.
* [Peddle](../docs/testing.md#replaying-r304-private-word-writes)
  checked 284,544 pairs including decimal callers. 283,904 improved.
  Each side executed 11,817,088 calls with 44,707,456 parameter bytes.
  The checker caught all 39 corruptions. Installed and candidate proofs
  matched, as did all 45 installed artifact sets. The overlapping static
  suite passed 147,834 pairs and five faults. Historical controls passed
  355,173 pairs and 21 faults.
* Seven other stack bases per workload gave 2,912 improvements and 224
  ties. Both profiles saved 18 bytes at four bases, 12 at $c8f2 and
  $c8f3 and six at $c8f6. An unresolved local keeps its stores.
* All 362 host inputs and 853 module sidecars matched R303. The 319
  comparable R137 sources remain down 9,198 bytes and 136,465 cycles.
  The inherited R274 allocation experiment remains provisional.
* ReleaseSafe passed 1,802 Zig tests. All 46 Python tests, five report
  steps, 96 small demos, 74 section fixtures and both spreadsheet disk
  formats passed. The host suite covered 247 language successes, 571
  expected compile failures, nine runtime failures and 109 smoke cases.
  VICE passed 20 normal IRQ plans with 180 cases and 40 steps.

## Separate display experiment

The [assembly probe](optimization/round304-display-probe.py) keeps Y as
the pixel index, subtracts one from each stride and restores the low
byte and flags at exit. It saves 66 cycles per cell. Reusing carry
after a bounded screen page addition saves another 18. With both
changes, 272 keyboard runs per game dropped from 14,087,420 to
13,513,616 cycles and 14,015,221 to 13,441,417. Size stayed at 6,654
and 6,819 bytes. Reject this variant. Four pixel positions
per board crossed a page during indexing. Peddle observed 6,072
changed dummy reads per game despite identical display writes.

Keeping the screen page in X instead leaves Y zero for each store.
The seed adds the screen page once, INX carries the offset across
pages and the exit subtracts the page. Mask carry survives through
the screen store, so each arm can use a different immediate to
calculate the color page. This saved 40 cycles per cell and 273,240
cycles per game, with no change in size or any of the 900,174 screen
and color reads per game. This remains an assembly trial. The compiler
needs proof of bounds, incoming edges, private state and return flags,
especially V and C after the final subtraction.
