# Two-phase register-held word multiplication

R87 processes the right operand in two eight-bit phases. Each phase
uses a sentinel in A to mark its last shift. The helper skips the high
phase when the high byte is zero. X temporarily holds the remainder
during addition. The consumed right low slot holds the original left
low byte until the exit shift recovers carry. The helper clears both
input words and returns the result in A and X with the original flags.
It uses the same scratch words and hardware stack as the counter helper.

The word helper is selected for multiple direct transfers, a direct
transfer inside a backedge, or a wrapper with those repeat-use cues.
A single direct word call without either cue keeps the compact counter.
The existing byte-only specialization still requires proof at every
incoming transfer. Modules, placement constraints, opaque assembly and
code-address observers keep their previous guards.

The two padding conditions and fill use the counter helper's virtual
PC. A 64tass matrix covers all 256 page offsets and eight combinations
of resident and zero-page scratch. All 2,048 layouts retain the
original padding width, including 288 padded layouts. Code growth is
20–26 bytes per image. The cycle bound includes the actual page
crossings of the new branches and guarantees savings of at least 33
cycles per full-word factor or 241 per byte-sized factor against the
word counter.

| Fixture | R86 PRG bytes | R87 PRG bytes | R86 Peddle cycles | R87 Peddle cycles |
| --- | ---: | ---: | ---: | ---: |
| Typed scalar calls | 816 | 836 | 18,241 | 16,545 |
| Far REU struct view | 1,899 | 1,925 | 3,464 | 2,858 |
| Recent arrays and switch | 2,316 | 2,342 | 5,993 | 5,241 |
| Struct arrays | 1,137 | 1,163 | 3,732 | 2,492 |
| Scalar multiplication | 1,447 | 1,473 | 11,897 | 6,658 |
| Constant word multiplication | 1,299 | 1,325 | 68,390 | 44,326 |
| General multiplication | 3,664 | 3,690 | 96,588 | 82,040 |

The seven changes save 48,145 stepped cycles for 176 loaded bytes.
Assembly outside the helper matches in all seven. The other 295 PRGs
are identical, including all 103 saved module and placement controls.
All 302 physical zero-page layouts and non-code section shapes match.
The 575 default and managed calibration cases reproduce R86 exactly.

The exact resident and managed routines pass 1,310,720 paired native
calls across all left operands, five factor sweeps, both decimal
modes and all stack-pointer values. A/X/Y/P/SP, memory outside the
loaded image and all named non-code sections match at return.
A fresh managed VICE probe passes five steps covering word, byte and
zero factors, preservation of input and a page-crossing result.
The 97 standard and 37 focused VICE binaries match previously
executed inputs. All 955 build tests, 849 host cases, 74 assembler
section fixtures, 96 demos and both sample apps pass.

[Corpus comparison](optimization/round87-comparison.md) ·
[Native verification](optimization/round87-native-verification.json) ·
[Padding matrix](optimization/round87-padding-matrix.json) ·
[VICE verification](optimization/round87-vice-verification.json) ·
[Build verification](optimization/round87-build-verification.json)

## Cumulative size and memory

The 239 matching R3 and R87 inputs total 296,968 → 266,156 PRG bytes
(−30,812, −10.4%). There are 122 smaller, 110 same-size and seven
larger outputs. The 233 timed inputs total 2,584,151 → 1,943,528
stepped cycles (−640,623, −24.8%), with 124 faster and 109 tied.

| Frozen workload | Loaded RAM, R3 → R87 | Resident working RAM, R3 → R87 | Timed zero-page bytes, R3 → R87 | Hardware-stack addresses touched, R3 → R87 |
| --- | ---: | ---: | ---: | ---: |
| Odd constant multiply | 931 → 372 | 40 → 8 | 2 → 2 | 11 → 6 |
| Bounded reduction | 1,472 → 654 | 48 → 28 | 2 → 2 | 9 → 7 |
| Page-crossing copy | 486 → 507 | 32 → 24 | 2 → 4 | 8 → 8 |

Loaded RAM excludes the PRG's two-byte load address. Resident working
RAM counts mapped data, frames and scratch in the image. Stack counts
cover distinct addresses touched by the calibration lifecycle, including
the harness return. The aggregate PRG number measures file size across
builds. The table measures RAM per workload.

[Matched corpus](optimization/round3-before-to-round87.md) ·
[Frozen R3 memory measurements](../build/compiler-calibration-agent/zeropage-measurements.json) ·
[R87 memory measurements](../build/opt-after/round87/calibration/measurements.json)

## Bounded reduction prototype

Keeping the low term in Y across the generated affine kernels reduces
the matched reduction from 656 to 645 PRG bytes and from 140,724 to
129,120 cycles across 33 cases. The rolled-only and grouped-only
variants save 8,910 and 2,694 cycles respectively. Working storage,
timed zero-page use and the measured stack span match. The candidate
adds one temporary push only along entered kernel paths and restores
Y on their exits. Integration needs proof that the low term cell
is private throughout the kernel, that every entered path restores
Y, and that new branches and adjacent code remain valid after
relocation. The prototype is hand-assembled.

[Reduction prototype replay](optimization/round87-reduction-register-prototype.json)
