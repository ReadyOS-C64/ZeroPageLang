# Use the proved destination in fixed-copy returns

Round 114 recognizes the lowered `destination + index` return in the
already-proved fixed-address copy. All admitted calls pass the same
destination, and the copy span cannot write the parameter slot. The
new sequence loads the two index bytes and adds the destination with
immediate operands. Under the D-clear ABI, exchanging the ADC operands
preserves the sum, carry and overflow. The sequence still pushes and
pulls the same low byte and reaches the same RTS on both the zero and
nonzero paths. Other return shapes retain their emitted code.

| Layout | R113 → R114 PRG bytes | R113 → R114 Peddle cycles |
| --- | ---: | ---: |
| Default | 764 → 761 | 486,621 → 486,585 |
| KERNAL scalar allocation | 805 → 802 | 475,866 → 475,830 |
| KERNAL scratch allocation | 805 → 802 | 475,866 → 475,830 |

The three outputs reproduce the assembled prototype. The native matrix
checks 308 paired calls, 52 whole-program returns and 12 byte-identical
specialization controls. Every checked call saves six cycles, including
zero-count calls. Return state, ordered copy accesses, scratch, stack
balance and restored zero page match. The guarded copy, multiply and
reduction calibration kernels reproduce Round 113.

Three of 302 corpus builds shrink by nine bytes and save 108 cycles.
The other 299 binaries match, including all 103 module and placement
controls. All builds retain their labels and zero-page allocations.
Verification passed 992 compiler and runner tests, 849 host cases,
74 section checks, 96 demos, two sample apps, eight report tests, and
45 fresh VICE steps. The 97 standard and 59 other focused VICE inputs
matched saved executions.

An exact-257-count prototype removes dispatch, the short loop and the
zero-count stores when the caller proof makes them unreachable. It saves
39 bytes in two images. The implicit layout saves 16 cycles per call.
The remapped layout adds 111 cycles per call because its loop moves to
$08ff and the taken branch crosses the page 127 times. Selection needs
to account for that layout effect before replacing the general fixed
copy. The native oracle checks both prototype images against their
baseline return state and copy behavior.

[Per-program deltas](optimization/round114-comparison.md) ·
[Native fixed-copy replay](optimization/round114-native-fixed-copy.json) ·
[Build verification](optimization/round114-build-verification.json) ·
[Exact-count prototype](optimization/round114-exact-count-prototype.json)
