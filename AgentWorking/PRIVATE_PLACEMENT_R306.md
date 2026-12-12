# R306 · Remove private code after inlining

Both unchanged game sources now drop an unused 201-byte routine.
All measured cycle counts and stack peaks match [R305](SCREEN_PAGE_R305.md)
at `c1d770b`. The [record](optimization/round306-private-placement.json)
includes loaded memory, image hashes, relocations, calls, comparisons
and a separate argument staging trial.

| Measurement | Original R305 → R306 | Idiomatic R305 → R306 |
|---|---:|---:|
| PRG bytes | 6,654 → 6,453 (−3.02%) | 6,819 → 6,618 (−2.95%) |
| Loaded bytes | 6,652 → 6,451 | 6,817 → 6,616 |
| Static frame span | 243 → 243 | 239 → 239 |
| Startup cycles per run | 17,024 → 17,024 | 16,930 → 16,930 |
| Keyboard cycles, 272 cases | 13,814,180 → 13,814,180 | 13,741,981 → 13,741,981 |
| Board cycles, 4,608 cases | 43,750,304 → 43,750,304 | 44,372,384 → 44,372,384 |
| Hardware stack peak, startup / play | 10 / 16 | 10 / 16 |

Both images still reserve 19 scratch bytes and one runtime byte.
Zero-page allocation and ABI are unchanged. Against the matching
[R278 images](optimization/round279-loop-calls.json), the two games
save 1,065 and 1,059 bytes, 31.39% and 31.50% of keyboard cycles,
and 44.91% and 44.56% of board cycles. This is a ZeroPage comparison.

## Why order matters

[Oscar64 marks referenced linker objects](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/Linker.cpp#L94-L102)
and [uses control successors and actual branch costs during placement](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L73253-L73486).
[Prog8 protects retained roots and assembly](https://github.com/irmen/prog8/blob/e3e7ab57a03561d92c0123267afaf3eb4fe2b941/codeOptimizers/src/prog8/optimizer/UnusedCodeRemover.kt#L89-L130)
when pruning unused subroutines. ZeroPage needs a late check because
the source still calls the predicate after its final native call has
disappeared. Its three parameter bytes remain live.

The [compiler pass](../src/codegen/tass64/private_placement.zig)
runs only on the closed application path after bounded screen rotation.
It derives the private predicate from the source loop. Exports, module
and DLL images, fixed placements, ABI policies and unknown entries
stay outside this path. Check the entire removed interval for incoming
edges, including aliases and interior labels. Keep the frame intact.
Reject stack observers and unbalanced spills. Keep the record at its
original address and recheck symbolic data access.

The compiler replays the last complete index proof across the exact
sequence of symbolic indexed operations. The selector and step tables
need extra care. Their full unsigned index windows reach into the code
being moved. Check the selector guard, exact two recurrence bodies,
their incoming edges and isolation of the old step clone separately.

Straight deletion cost 1,518 and 690 extra keyboard cycles, slowing
all 272 cases in each game. Preserving order with padding saved only
29 and zero bytes. The bounded search uses at most eight whole groups.
Each group includes its data and any split code sections. Check the page
of PC+2 for each local conditional branch and exclude new indexed read
crossings. Every ordering of a given subset ends at the same address,
so memoizing failures limits the search to 256 subsets. Rescan the
result and verify every retained label. Both images match the packed
[R305 trial](optimization/round305-size-probe.py) byte for byte.

## Verification

* [Independent reconstruction and Peddle replay](../docs/testing.md#replaying-r306-private-placement)
  checked 375 and 377 relocated operands. Across 1,545,766 pairs
  on the actual images, 252,065,537 instructions matched, including
  3,623,510 JSRs and 6,541,596 binary display pre-write reads.
  The return addresses changed where code moved. Both sides checked
  all 7,247,020 return bytes against their own physical call sites.
  All 18 deliberately damaged images failed.
* The old direct predicate grid ran separately to reconcile kernel
  totals. Exporting the predicate in temporary copies of both sources
  retained it. All 262,144 exported pairs matched the truth table,
  including decimal flags. The normal programs retained the inline
  mask, verified through the cell and board oracles. Occupancy passed
  798,072 cases and rejected 14 faults.
* All 14,708 paired controls and 900 XOR cases held steady, including
  static and stack calls. Static replay passed 147,834 pairs and
  rejected five faults. All 45 installed builds reproduced their
  PRGs, assembly, labels and normalized maps. All 550 unaffected
  production artifacts matched R305.
* Host checks covered 362 inputs, 356 timed. Only the two game images
  changed. All 853 module sidecars matched. For 319 matching sources
  against R137 the development totals are −9,600 bytes and −136,465
  cycles. The inherited R274 allocation work remains provisional.
* All 1,802 Zig tests, 46 Python checks, optimization report, 96 demos,
  74 section fixtures and both spreadsheet builds passed. Interactive
  VICE passed all 46 steps on the two installed game images.

## Separate experiments

The [assembly probe](optimization/round306-argument-probe.py) removes
successively more compiler argument stores, then a redundant X load.
The largest trial saves another 26 bytes and reduces keyboard cycles
to 13,582,688 and 13,509,771 (−1.68% and −1.69%). No keyboard case
slowed. The probe compares game state, display writes, call counts
and real returns. It does not establish scratch liveness, indexed
branch costs or decimal safety. Keep these figures separate until
the compiler can prove the transformation.

The [step clone probe](optimization/round306-step-probe.py) keeps
the nine-byte step table and removes its unused out-of-line routine.
Deleting only the routine without reordering costs 1,103 and 759
keyboard cycles. Packing restores the original timings. Reclaiming
the surrounding 10 and 24 bytes of fill saves 87 bytes total at the
same keyboard timings. This experiment moves both indexed tables.
Verify their guarded ranges, page costs and the new encoded operands
before integrating it. The two experiments use independent R306
baselines and their savings cannot be added.

The [word trial](optimization/round306-word-probe.py) tests replacing
single-level PHA/PLA arithmetic spills with TAY/TYA for static calls.
The stack trial drops two Y restores. The result oracle and native
call checks passed for all four profiles. Each had 208 faster and
16 unchanged cases. Require Y liveness across returns, exact flag
effects and physical stack observer checks before shipping this.

| Profile | R306 → trial cycles | R306 → trial bytes |
|---|---:|---:|
| Word sum, static | 3,255,520 → 3,127,648 (−3.93%) | 303 → 303 |
| Word sum, stack | 3,932,672 → 3,847,424 (−2.17%) | 366 → 362 |
| Word expression, static | 4,949,824 → 4,917,856 (−0.65%) | 340 → 340 |
| Word expression, stack | 5,658,944 → 5,573,696 (−1.51%) | 397 → 393 |
