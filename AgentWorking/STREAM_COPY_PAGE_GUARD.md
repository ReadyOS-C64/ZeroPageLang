# Use one lower-bound branch in the stream copy

R96 compares each copy base against the first page after the
last loaded byte. BCC rejects lower pages. On the success path
CMP still supplies carry to the existing upper-bound ADC.
The expression clamps the threshold at $ff when the image
reaches the last addressable page. In that case the upper
checks still reject a base in page $ff.

| Matched page-crossing copy | R95 | R96 |
| --- | ---: | ---: |
| PRG bytes | 509 | 505 |
| Peddle cycles across 18 inputs | 48,989 | 48,941 |

The emitted calibration PRG matches the R95 prototype.
The matched multiply and reduction profiles reproduce R95.
Resident working RAM, zero-page use and peak stack match.

64tass verified 763 image-end addresses, including the $10000
end. An exhaustive binary check covers all 16,777,216
combinations of last-image page, base page and high count byte.
The banked Peddle bus oracle covers 64 paired cases and 15,572
indirect events. It checks ordinary RAM overlaps, page
boundaries, zero and one byte, and I/O and ROM fallback.
For cases that could write into the image or wrap through the
CPU ports, the probe checks the guard's fallback entry.

The fresh 13-step VICE run checks the 257-byte path and a
one-byte fallback. The initial plan checked a sentinel before
the program had completed. The passing plan waits for the
completion marker first. All 302 corpus binaries match R95,
including 103 module and placement controls. All 977 build
tests, 849 host cases, 74 section checks, 96 demos and both
sample apps pass. The 97 standard and 46 focused VICE inputs
match prior executions.

[Calibration](optimization/round96-calibration.json) ·
[Banked bus checks](optimization/round96-native-copy.json) ·
[Boundary matrix](optimization/round96-copy-boundary-matrix.json) ·
[VICE checks](optimization/round96-vice-verification.json) ·
[Build verification](optimization/round96-build-verification.json)

## Repeated immediate register loads

The dynamic copy wrapper loads the same high address byte into
X for adjacent pointer initializers. The hand-assembled candidate
removes two repeated LDX immediates. The LDA that follows each
removed load overwrites N/Z before use. Across the same 18
inputs it reduces the PRG from 505 to 501 bytes and cycles from
48,941 to 48,869. Apply the reaching-register proof to the
broader corpus and preserve any live flags. [Prototype](optimization/round96-constant-x-prototype.json)
