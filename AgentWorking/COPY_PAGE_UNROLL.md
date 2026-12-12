# Unroll the guarded full-page copy by two

Round 110 emits two ordered load/store pairs per branch in the
guarded copy's full-page loop. Y starts at zero and advances twice
per iteration. It reaches zero again after 256 bytes, when the
original page-advance and tail logic take over. Each load still
precedes its corresponding store, including overlapping spans.

| Bytes per iteration | PRG bytes | Peddle cycles across 18 inputs |
| ---: | ---: | ---: |
| 1 | 490 | 48,800 |
| 2 | 495 | 46,499 |
| 4 | 505 | 45,347 |
| 8 | 525 | 44,771 |

The compiler uses two bytes per iteration. It gives the largest
measured cycle saving per byte added. The emitted PRG matches the
prototype exactly and keeps four timed zero-page bytes, 24 resident
working bytes and six additional stack bytes. The other calibration
kernels retain their previous binaries and timings.

The main replay saves 384 cycles per full page. In the calibration
layout, the fallback BNE moves from $08fa to $08ff. Its next PC is
now on a different page from the target, which costs a cycle on each
taken fallback iteration. The 255-, 256- and 257-byte ROM fallback
runs add 255, 255 and 256 cycles respectively. The two-byte RAM tail
matches baseline timing in the main replay, while some other layouts
add one cycle. Ordered bus events and final state match across the
banked comparisons, including both overlap directions and page wraps.

The fixed-address specialization still has its single-byte full-page
body. The separate two-byte prototype saves 768 cycles and adds seven
bytes in each of three fixed-address fixtures. Its size and bus proof
remain separate from the guarded copy.

All 302 corpus binaries and all 296 recorded timings match Round 109,
including the 103 module and placement controls. Verification passed
992 compiler and runner tests, 849 host cases, 74 assembler section
checks, 484 banked Peddle pairs and 96 fresh VICE steps.

[Calibration](optimization/round110-calibration.json) ·
[Unroll comparison](optimization/round110-copy-unroll-matrix.json) ·
[Banked replay](optimization/round110-native-copy-large.json) ·
[Fixed-address prototype](optimization/round110-fixed-copy-unroll-prototype.json) ·
[Build verification](optimization/round110-build-verification.json)
