# Reuse the shifted high byte in X

R92 recognizes a word shift that leaves the high byte of `2*x`
in X. When a later product starts with the same shift, the
compiler keeps the low load and ASL and reuses the reaching X.
The register form keeps TAY if the following code reads Y.
The scratch form stores X to the original high scratch byte
and reloads the unshifted high operand only when it is live.

The matcher requires a closed straight-line interval with no X
clobber and a stable, ordinary source word. The scratch form
also proves the source and scratch are disjoint. The liveness
check accounts for removed writes in subsequent packets. The
register form preserves N/Z for the shifted low byte and proves
the original carry is dead. The scratch form proves both carry
and N/Z are dead. Address observers and opaque control flow
keep their existing lowering.

| Matched odd constant multiply | R91 PRG bytes | R92 PRG bytes | R91 Peddle cycles | R92 Peddle cycles |
| --- | ---: | ---: | ---: | ---: |
| Default | 345 | 338 | 134,668 | 131,524 |
| Managed scratch | 375 | 370 | 119,734 | 117,376 |

Both compiler-emitted binaries exactly match the earlier
hand-assembled candidates. The same 262 inputs run in each
profile. Working RAM, zero-page use and peak hardware stack
match R91. All managed cases restore the same ten borrowed
bytes. The bounded reduction and page-crossing copy
calibrations reproduce R91.

The exact emitted default, managed and VICE inputs pass 393,216
paired native runs. These cover all word inputs and both decimal
modes, comparing A/X/Y/P/SP, mapped non-code sections, external
RAM and ordered reads and writes in `$c000–$cfff`. The default
profile saves 12 cycles per run and both managed profiles save
nine. The fresh VICE plan checks the 5x word across
`$c2ff/$c300` and the other products with input `$ffff`.

All 302 corpus PRGs match R91, including all 103 module and
placement controls. All 969 build tests, 849 host cases, 74
assembler section checks, 96 demos and both sample apps pass.
VICE passes 64 fresh steps across the new plan and nine affected
prior probes. The 97 standard and 33 other focused inputs
match earlier runs.

[Calibration](optimization/round92-calibration.json) ·
[Managed calibration](optimization/round92-managed-calibration.json) ·
[Native checks](optimization/round92-native-verification.json) ·
[VICE checks](optimization/round92-vice-verification.json) ·
[Build verification](optimization/round92-build-verification.json)

## Remove the known-zero high stack lane

The first masked product already sets X to zero and leaves it
there. Its low byte can be pushed alone while the next operand
is computed. The following word add can keep the right operand's
high byte in X and add carry with `ADC #0`. This removes the
high push, high pull and a scratch transfer. A second candidate
keeps the combined low byte in Y through the high add, replacing
a scratch store and reload.

| Profile and candidate | R92 PRG bytes | Prototype bytes | R92 Peddle cycles | Prototype cycles |
| --- | ---: | ---: | ---: | ---: |
| Default, high lane only | 338 | 330 | 131,524 | 127,070 |
| Default, high lane and Y | 338 | 326 | 131,524 | 126,022 |
| Managed, high lane only | 370 | 364 | 117,376 | 113,446 |
| Managed, high lane and Y | 370 | 362 | 117,376 | 112,922 |

All four hand-assembled candidates pass 262 source-oracle cases
and 131,072 paired native runs each. The full-program checks
include the stack page, both decimal modes and ordered external
RAM accesses. Integration must prove the first high byte is
zero, verify the shorter stack interval and prove the omitted
scratch publications die before any read. Y needs its own
liveness check before replacing the low store and reload.

[Prototype evidence](optimization/round92-zero-high-prototype.json)
