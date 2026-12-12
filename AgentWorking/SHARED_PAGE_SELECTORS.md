# Shared page range selectors

Round 59 combines adjacent byte selectors that read the same resident
index word and use the same aligned bounds. The first predicate selects
both literals. Both paths store the first byte and then load the second.
The second store and final carry set share a join. Final A, X, Y, status
and stack match the original pair.

The three resolved cells must be owned, visible RAM. The two byte cells
are disjoint from each other and both bytes of the index. The matched
sequences are adjacent and their labels have no external entry or
address observer. The pass preserves the original labels and store order.
It handles one-page, two-bound and zero-based ranges. Cloning selects its
loops first, so the six-page transform keeps its measured speed benefit.

| Wide-read fixture | R58 → R59 PRG bytes | R58 → R59 Peddle cycles |
| --- | ---: | ---: |
| Default | 887 → 879 | 302,853 → 288,261 |
| KERNAL scratch | 908 → 900 | 296,743 → 282,151 |
| KERNAL scalars | 908 → 900 | 296,743 → 282,151 |

The savings come from the removed index load, predicate and first carry
set, after paying for a copy of the first store in both paths. The pass
uses the existing resident cells and zero-page layout. A two-bound
remapped VICE probe shrank from 418 to 406 bytes and passed all 22 steps,
including both destination values across page boundaries and four canaries.

Independent Peddle verification covers 49 sources and 125 paired normal
entries. Twenty-five sources share a selector pair, 23 keep exact output,
and one retains its compile-time diagnostic. Direct bus callbacks cover
1,699,840 paired executions of the matched windows, including all word
values and entry-status sweeps at range boundaries. The callback trace
records the same two ordered stores and one fewer index-high read.

[Round comparison](optimization/round59-comparison.md) ·
[Verification](optimization/round59-build-verification.json)
