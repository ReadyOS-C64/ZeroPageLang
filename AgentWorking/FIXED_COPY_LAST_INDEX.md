# Compute the fixed copy's last index in Y

Round 113 stores Y as the completed count low byte, uses CPY #1
to establish carry, and decrements Y to form the last index low byte.
DEY, TYA, the following load and the scratch stores preserve carry
until SBC #0 consumes it for the high byte. For a 256-byte copy, Y
is zero, so the low byte wraps to $ff and the high byte borrows from
one to zero. The zero-count path still skips both scratch writes.
The proof uses the existing D-clear source arithmetic ABI. The exit
check also proves the incoming arithmetic flags dead at the join.

| Layout | R112 → R113 PRG bytes | R112 → R113 Peddle cycles |
| --- | ---: | ---: |
| Default | 765 → 764 | 486,631 → 486,621 |
| KERNAL scalar allocation | 806 → 805 | 475,876 → 475,866 |
| KERNAL scratch allocation | 806 → 805 | 475,876 → 475,866 |

All three PRGs reproduce the assembled prototype. The native matrix
checks 308 paired calls and 52 whole-program returns with D clear.
Every tested nonzero count saves two cycles, and zero count has the
same timing. The replay checks return state, ordered accesses,
scratch and zero-page restoration. All 12 specialization controls
are byte-identical. The guarded copy, multiply and reduction
calibrations reproduce Round 112.

Three of 302 corpus builds shrink by three bytes and save 30 cycles
in total. The other 299 binaries are byte-identical, including all
103 module and placement controls. All builds retain their labels and
zero-page allocations. Verification passed 992 compiler and runner
tests, 849 host cases, 74 section checks, 96 demos, two sample apps,
and eight report tests. VICE passed 36 fresh steps across four
fixed-copy runs. The 97 standard and 59 other focused inputs matched
saved executions.

[Per-program deltas](optimization/round113-comparison.md) ·
[Native fixed-copy replay](optimization/round113-native-fixed-copy.json) ·
[Build verification](optimization/round113-build-verification.json)

The next prototype reuses the fixed destination address in the
return calculation. Loading the index bytes and adding the two
destination immediates replaces the two target-slot loads and a
register transfer. It saves three bytes and 36 cycles in each layout.
Production selection needs to recognize the lowered return and
preserve the return flags and stack behavior on both exits.
[Fixed return prototype](optimization/round113-fixed-return-prototype.json)
