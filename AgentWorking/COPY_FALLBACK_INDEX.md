# Reuse the fallback copy index

Round 107 keeps the fallback loop's unsigned index in A and X
through CPX, CMP and the branch to the loop exit. The fallthrough
also guarantees clear carry. The two scratch stores leave A, X and
C intact, and ADC overwrites N/Z before any consumer. The pass
matches the complete compare-to-address sequence and rejects alternate
entries to the body or to the middle of the comparison. Both index
loads read ordinary resident RAM. The destination-side index reloads
stay after the indirect source read.

The matched copy shrinks from 498 to 491 PRG bytes and runs in 48,812
Peddle cycles, down from 48,839 across 18 inputs. The banked Peddle
matrix measures nine cycles saved per fallback iteration and identical
fast-path timing. Separate ROM-fallback runs at 255, 256 and 257 bytes
save 2,295, 2,305 and 2,314 cycles respectively, including one cycle
from branch placement at the two longer lengths. Timed zero-page bytes, resident working RAM and
peak stack depth match Round 106. Multiply and bounded reduction also
reproduce Round 106.

The final layout check rejects PC-dependent padding and images beyond
the ordinary RAM window. The final compiler reproduces the measured
PRG, assembly, labels and memory map across the corpus. Banked replay
covers 484 paired cases, including nine zero-page configurations,
overlap, ROM, I/O and page boundaries. VICE ran 54 fresh steps across
the new and three prior copy inputs.

The 302 standard corpus PRGs, including all 103 module and placement
controls, and 296 recorded timings match Round 106. Verification also
passed 991 compiler and runner tests, 849 host cases, 74 section
checks, 96 demos, two sample apps and eight report tests.

[Calibration](optimization/round107-calibration.json) ·
[Native bus replay](optimization/round107-native-copy.json) ·
[Long fallback replay](optimization/round107-native-copy-large.json) ·
[Build verification](optimization/round107-build-verification.json)

The next prototype branches directly from the low-byte increment to
the compare when the increment does not wrap. It keeps the high-byte
increment and JMP on the wrap path. The PRG stays at 491 bytes, and
the timing goes from 48,812 to 48,800 cycles across the same inputs.
The production rewrite needs a proved backward branch span.
The prototype also passes 92 banked pairs and saves four cycles on
each non-wrapping fallback iteration in that matrix.
[Backedge prototype](optimization/round107-copy-backedge-prototype.json) ·
[Banked backedge replay](optimization/round107-native-backedge-prototype.json)
