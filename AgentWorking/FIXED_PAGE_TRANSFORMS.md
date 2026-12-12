# Fixed-page transforms

Round 58 specializes closed two-output byte transforms whose aligned
16-bit index selects two literal byte operands. The pass runs after
indexed address setup and page selector folding. For each complete page,
it keeps the low index in Y, uses fixed absolute,Y loads and stores, and
uses the appropriate immediate operands. The read, operation and store
for the first output still precede the second read. This covers a write
that feeds the second read and forward overlap across iterations.

The four fixed spans must pass typed source replay and the resident image
and dummy-address bounds. The counter, both selector cells and both
scratch words must be disjoint. The compiler preserves the original
label order and adds private labels for the new branches. It rejects
outside entry and relative branches across the replaced interval.

The cost gate compares both emitted sequences at their resolved NMOS
instruction widths. The fallback already includes the local addressing
and selector optimizations. The selected clone must fit in those bytes.
The default and remapped cost sweep takes two through six complete pages
and retains the existing lowering for seven through twelve. The cutoff
depends on actual widths and is independent of a fixed page-count limit.

The exit publishes the final values of both selector cells, the pending
stack byte, scratch words, counter and CPU state. There are no new zero-page
or static storage claims, and the stack depth is unchanged. NMOS absolute
indexed stores can move their dummy reads to a different proved ordinary
RAM address. Effective reads and ordered writes remain identical.

| Workload | R57 → R58 PRG bytes | R57 → R58 Peddle cycles |
| --- | ---: | ---: |
| Permanent five-page transform and seed loop | 1,012 → 993 | 315,741 → 70,274 |
| Standalone five-page transform, default | 247 → 224 | 291,644 → 42,333 |
| Standalone five-page transform, remapped | 312 → 291 | 286,819 → 42,626 |
| Standalone overlapping five-page transform, default | 251 → 226 | 296,764 → 42,335 |

The permanent row uses the host hook boundary. The standalone rows measure
normal entry through RTS. Both methods count stepped 6510 CPU cycles.

Independent Peddle checks cover 82 source cases, 146 paired normal entries
and 106 matching loop exits. The bus checks observe 111,104 effective
loads and 111,104 ordered writes per compiler. All load dummy addresses
match and all 35,608 moved store dummy reads stay in proved ordinary RAM.
The focused VICE plan passed all 24 steps on remapped zero page and
overlapping buffers, including the first store feeding the second read.

[Round comparison](optimization/round58-comparison.md) ·
[Verification](optimization/round58-build-verification.json)
