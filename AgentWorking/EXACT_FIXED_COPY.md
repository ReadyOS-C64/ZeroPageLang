# Specialize fixed copies with exact page counts

Round 115 records both count bounds in the existing fixed-address caller
proof. When every retained call passes 257, the copy runs one complete
page and an unconditional final byte. It omits count dispatch, the short
loop, the optional tail check and the zero-count exit. Four copies per
iteration preserve ascending read/write order for overlapping spans.
The existing finish still publishes the final index and scratch values.

The earlier two-way prototype saved 39 bytes but regressed 111 cycles
when the remapped loop landed at $08ff. The four-way body spends 14 of
those bytes to remove 64 taken branches. At three cycles each, that
saves 192 cycles before page penalties. The new back edge can add at
most 63 page-crossing cycles, so the loop still wins if every taken
branch crosses a page. This bound applies to the copy itself.

| Focused case | R114 → R115 PRG bytes | R114 → R115 Peddle cycles per copy |
| --- | ---: | ---: |
| Implicit | 382 → 357 | 3,557 → 3,349 |
| Remapped | 443 → 418 | 3,555 → 3,410 |
| Forward overlap | 460 → 435 | 3,555 → 3,347 |
| Aligned | 456 → 431 | 3,302 → 3,094 |
| RAM edge | 382 → 357 | 3,558 → 3,350 |

Peddle compared 336 paired calls and 72 whole-program returns across
four initial status values. Copy accesses, return state, scratch and
restored zero page match. The five changed images use the same static
storage and zero-page allocations. Mixed-count and rejection controls
are byte-identical. The standard corpus of 302 builds, including 103
module and placement controls, is byte-identical. All 296 recorded
timings match. The matched copy, reduction and multiply kernels and all
three tic-tac-toe layouts retain their previous size and timing.

Verification passed 993 compiler and runner tests, 849 host cases, 74
section checks, 96 demos, two sample apps and eight report tests. VICE
passed 45 fresh steps across five changed focused inputs. Another 59
focused inputs and 97 standard plans matched saved executions.

An assembled R115 prototype publishes the known index, last index and
last destination directly at the loop exit. It saves a further 11 bytes
and 18 cycles per call in the same five images. Integration needs to
preserve the scratch stores and prove the changed accumulator and flags
are dead at the loop exit. The next step uses the frozen R116 baseline.

[Build verification](optimization/round115-build-verification.json) ·
[Native fixed-copy replay](optimization/round115-native-fixed-copy.json) ·
[Corpus comparison](optimization/round115-comparison.md) ·
[Original baseline comparison](optimization/round3-before-to-round115.md) ·
[Constant exit prototype](optimization/round115-constant-exit-prototype.json)

## Round 116 publishes the proved exit values

After the 257th byte, the final index is $0101, the last index is $0100,
and the last destination is the proved base plus $0100. Immediate
operands and register stores replace the count load and arithmetic. The
stores retain their original order and Y reaches the return as zero.
The existing exit liveness check covers A, X, N, Z, C and V.

| Focused case | R115 → R116 PRG bytes | R115 → R116 Peddle cycles per copy |
| --- | ---: | ---: |
| Implicit | 357 → 346 | 3,349 → 3,331 |
| Remapped | 418 → 407 | 3,410 → 3,392 |
| Forward overlap | 435 → 424 | 3,347 → 3,329 |
| Aligned | 431 → 420 | 3,094 → 3,076 |
| RAM edge | 357 → 346 | 3,350 → 3,332 |

All five PRGs reproduce the assembled prototype. Peddle checked 336
paired calls, 72 whole-program returns and 12 rejection controls.
The five images keep their static and zero-page allocations. All 302
standard PRGs and 296 timings match R115. Verification passed 993
compiler and runner tests, 849 host cases, 74 section checks, 96 demos,
two sample apps and eight report tests. VICE passed 45 fresh steps
across five changed inputs. The remaining 59 focused and 97 standard
inputs matched saved runs.

The exact 256-byte prototype applies four-way unrolling, removes count
dispatch, and publishes $0100 and $00ff as the final and last indices.
Its six images save 31 bytes each and 157–220 cycles per call. Peddle
checked both overlap directions, page-aligned and page-crossing data,
remapped scratch, and a source at the RAM boundary. Use the frozen
R117 baseline to integrate it.

[Round 116 build verification](optimization/round116-build-verification.json) ·
[Round 116 native replay](optimization/round116-native-fixed-copy.json) ·
[Exact 256-byte prototype](optimization/round116-exact-page-prototype.json)

## Round 117 specializes the exact 256-byte copy

When every retained call passes 256, the four-way loop wraps Y to zero
and falls straight into the exit. It publishes $0100 as the final index,
$00ff as the last index, and destination + 255 as the last destination.
The existing 257-byte path and mixed-count copies retain their bytes.

| Focused case | R116 → R117 PRG bytes | R116 → R117 Peddle cycles per copy |
| --- | ---: | ---: |
| Implicit | 370 → 339 | 3,541 → 3,321 |
| Remapped | 431 → 400 | 3,539 → 3,382 |
| Forward overlap | 448 → 417 | 3,539 → 3,319 |
| Backward overlap | 448 → 417 | 3,540 → 3,320 |
| Aligned | 444 → 413 | 3,286 → 3,066 |
| RAM edge | 370 → 339 | 3,543 → 3,323 |

All six images match the prototype and keep their static storage and
zero-page allocations. The Peddle matrix checked 372 paired calls and
96 whole-program returns, with 12 rejection controls. The 302 standard
PRGs and 296 timed rows match the saved baseline. Verification passed
994 compiler and runner tests, 849 host cases, 74 section checks, 96
demos, two sample apps and eight report tests. A fresh nine-step VICE
plan checked the first and last copied bytes, adjacent sentinels and
the return address. The 97 standard and 64 other focused inputs match
saved executions.

[Round 117 build verification](optimization/round117-build-verification.json) ·
[Round 117 native replay](optimization/round117-native-fixed-copy.json) ·
[Exact-page VICE run](optimization/round117-vice-exact-page.json)
