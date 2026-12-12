# Affine word reduction

Round 61 specializes a closed private reduction whose u16 index
starts at zero and runs to a u8 count. The original body adds
`index * factor + bias` to an owned u16 accumulator. The new body
keeps the remaining count in X and carries the modular term in the
existing index word, advancing it by the literal factor between
iterations.

The pass matches the typed function and its exact emitted loop.
It accepts inline word multiplication recipes and matched powers
of two, with a full u16 bias. It checks the resident memory domain,
the four disjoint owned cells and the loop's entry and labels. It
keeps the existing lowering when the replacement would grow the
encoded loop. The new branches use a private label namespace.

A zero trip preserves the incoming overflow flag and stack bytes.
After a nonempty loop, the epilogue publishes the original counter,
final registers and flags, and the last pending stack byte. The
ADC increment path clears overflow as before. The INC path preserves
overflow from the last high accumulator addition. The source ABI
uses binary mode. The recurrence reuses the existing resident
storage, zero page and hardware stack space.

| Workload | R60 → R61 PRG bytes | R60 → R61 Peddle cycles |
| --- | ---: | ---: |
| Host reduction fixture with two coefficients | 413 → 387 | 73,599 → 25,261 |
| Matched bounded reduction, 33 cases | 791 → 777 | 418,203 → 294,645 |
| Rolled routine within the matched calls | — | 194,793 → 71,235 |

The host fixture includes zero and 255 counts, accumulator wrap,
a wide bias, and the INC continuation. The matched calibration
binary is byte-identical to the independently checked exact-exit
prototype. The remapped VICE probe shrinks from 487 to 461 bytes and
passes eight steps, including zero-trip, maximum-count and wide-bias
outputs. The original word assertions hit a harness normalization
that stripped a leading zero from the expectation. The recorded
passing plan checks both bytes separately.

Independent Peddle checks cover 68 source cases, 803 paired
normal returns and 469,568 direct native comparisons. They cover
all byte counts, all word seeds at counts one and two, both
zero-trip overflow states, and 236 nonempty INC exits with
overflow set. Thirty-nine source images shrink, two speed up at
the same size, 25 retain exact output, and two retain diagnostics.
The other 294 builds in the main corpus are byte-identical,
including all 103 module and placement controls.

[Round comparison](optimization/round61-comparison.md) ·
[Verification](optimization/round61-build-verification.json)
