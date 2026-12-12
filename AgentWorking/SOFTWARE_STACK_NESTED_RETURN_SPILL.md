# Nested software-stack return spill

Round 132 uses a balanced `PHA`/`PLA` to hold the low scalar result while
restoring the private frame link. The cleanup already preserves X, so a word
keeps its high byte in that register. The push occurs after the callee returns.
Its one-byte depth fits within the two bytes already used by the callee's JSR.
The optimized path can change N/Z for word returns. Explicit flag and register
observers keep the existing path, as do hardware-stack page observers and
public module, placement, or export paths. The compiler removes the return
cells when every remaining bridge can do without them.

The first-class machine declaration refactor required a new source baseline.
The pinned post-refactor compiler hash matches the saved compiler. All 309
host rows match the archived binaries, sources and counters, including the
imported `callconv` case. Of the 308 host cases shared with Round 131, 84
have changed source or import hashes and all 308 have identical PRGs.
Round 132 builds the same post-refactor sources with both compilers.

The software-stack nested benchmark goes from 560 to 548 PRG bytes and
39,055 to 38,623 Peddle cycles, matching the Round 131 assembly prototype.
Its hardware stack still peaks at six bytes. Software stack writes reach
byte 21 of the same 256-byte reservation. The other five calling-convention
variants match the post-refactor baseline.
Nine of 315 paired artifacts shrink, saving 216 PRG bytes and 594 Peddle
cycles across the corpus. All 103 module and placement controls and 759 DLL
sidecars and disk payloads match byte for byte.
[Same-source comparison](optimization/round132-comparison.md)

The native replay runs 198,144 paired word, byte, and void returns at three
frame bases. It verifies A/X/Y, live software SP/FP, hardware SP and peak
depth, and all flags outside N/Z. A 32-level recursive replay also verifies
the result and both stack pointers and confirms the same 66-byte hardware
peak in both compilers.
[Native replay](optimization/round132-native-nested-returns.json)

The full Peddle suite, 1,013 Zig tests, 14 report tests, and 74 assembler
section checks pass. VICE passes the two changed standard demos and a focused
word-return test crossing a stack page.
[Corpus and VICE evidence](optimization/round132-nested-stack-return.json)

The next prototype forwards word arguments one byte at a time from the
caller to the disjoint callee frame. This removes TAX/TXA pairs at two sites
in the nested benchmark, saving two bytes and 384 cycles. Before integrating
it, check callers and callees that inspect X and the effects of indexed reads
near page and reservation boundaries.
[Word forwarding prototype](optimization/round132-next-forward-word-prototype.json)
