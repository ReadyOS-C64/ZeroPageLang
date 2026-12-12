# Reuse the count in guarded byte copy

Round 101 uses the high count byte already in X to select the first full
page. The bounds checks and pointer setup preserve X. TXA supplies the
zero test after Y is initialized. At the fast exit, loading Y with zero
sets N/Z as an equal compare would, and SEC restores the compare's carry.
The existing late liveness pass removes SEC when the exit overwrites C.

| Matched page-crossing copy | Round 100 | Round 101 |
| --- | ---: | ---: |
| PRG bytes | 505 | 500 |
| Peddle cycles across 18 inputs | 48,941 | 48,869 |

All 302 standard corpus PRGs and all 296 recorded timings match. The
matched multiply and reduction also match. The copy's touched zero-page
bytes and working storage match the baseline. The banked Peddle checks
cover 456 paired cases, including exact CPU state, restored scratch,
overlap, page boundaries, ROM and I/O fallback, and nine zero-page
configurations. Eight cases stop at the guard before an aliasing write.
The fresh 13-step VICE copy plan passes with the PRG reduced from 936 to
931 bytes. The changed prior VICE input also passes all 13 steps.

[Matched calibration](optimization/round101-calibration.json) ·
[Banked Peddle checks](optimization/round101-native-copy.json) ·
[Zero-page configurations](optimization/round101-copy-profiles.json) ·
[Build verification](optimization/round101-build-verification.json)

The copy fallback still publishes the same word index to scratch before
and after its source read. Deleting the second pair in an isolated
prototype saves six more bytes and 24 cycles across the matched inputs.
The guarded fallback can reach I/O and addresses that alias scratch, so
this prototype needs a domain proof before the writes can be omitted.
The separate wrapper prototype removes two repeated high-byte loads and
saves four bytes and 72 cycles. Its image proof must account for
unrestricted pointer inputs and the guard's dependence on image size.

[Fallback prototype](optimization/round101-copy-fallback-prototype.json) ·
[Wrapper prototype](optimization/round101-copy-wrapper-prototype.json)
