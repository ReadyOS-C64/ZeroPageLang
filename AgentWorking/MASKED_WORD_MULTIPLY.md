# Range narrowing for masked word products

R65 recognizes a literal low-byte AND, zero high-byte AND, and a captured
shift/add or shift/subtract word product. It runs after private-leaf and
literal-store rewrites so their existing patterns remain available. Both
input-byte loads stay in the original order. The high mask bridge uses
PHA, LDX #0 and PLA, preserving the low result, its flags and the pending
stack byte. The capture writes still publish both bytes. The high addend
or subtrahend can then use immediate zero throughout the matched product.

Before the first arithmetic operation, a low-byte shift can omit the
high-byte bridge when the shifted upper bound fits in one byte. X and
carry stay zero and the low shift sets the same N/Z. A subsequent full
shift or arithmetic packet rewrites the pending stack byte at the same
depth. A low ADC can also replace the carry clear and high ADC when its
binary sum is at most 121. The largest possible NMOS decimal correction
before overflow is six, keeping the result below $80 and matching the
old high ADC's clear C and V. The final PHA/PLA preserves the last pending
byte and recomputes N/Z. Mask 41 times three retains its high ADC because
decimal overflow can differ at that boundary.

The matcher requires contiguous canonical instructions and physical
compiler-owned capture storage. The closed-image check excludes opaque
assembly, unresolved effects and layout observers. Configured placements,
loader and module images, exported helpers and stack or ABI overrides
retain their existing output. No storage claims or call convention change.

| Same-source workload | PRG bytes R64 → R65 | Peddle cycles R64 → R65 |
| --- | ---: | ---: |
| Masked ranges regression | 571 → 513 | 2,840 → 2,372 |
| Private leaf coalescing regression | 298 → 272 | 5,191 → 5,132 |
| Matched odd constant multiplication | 534 → 500 | 250,210 → 229,774 |

The matched binary is byte-identical to the retained-width reassembly.
Bounded reduction and page-crossing copy keep their exact binaries and
timings. The managed VICE probe shrinks from 573 to 521 bytes, using
the existing multiply capture at $2A/$2B. It passes eight steps checking
the cross-page input and both word results. The earlier managed private
leaf probe also passes its eight steps on the changed image.

The full run passes 895 build tests, 846 host cases, 74 section
fixtures, 96 demos, two sample apps and eight report tests. Two
of the 299 measured corpus builds shrink by 84 bytes combined and
run faster. The other 297 PRGs match the baseline, including the
103 saved module and placement controls. All 299 label sequences
and zero-page layouts match.

The exact matched prototype runs 524 paired entries with 3,144 internal
checkpoints covering registers, capture, scratch and pending/live stack.
A separate NMOS matrix compares 1,343,488 resident and zero-page cases,
half with D set. It checks the complete CPU and RAM state and both input
callbacks, and reproduces the mask-41 overflow difference if the guard is
removed. See [retained-width checkpoints](../build/r64-masked-multiply-review-agent/retain-width-checkpoints-proof.json)
and [decimal proof](../build/r65-decimal-review-agent/README.md).
