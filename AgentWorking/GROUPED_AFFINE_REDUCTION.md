# Grouped affine reduction

Round 62 combines three consecutive modular affine updates into
one group sum. For coefficient F and bias B, the first group term
is 3F+3B and each following term advances by 9F. The remaining
count stays in X and the group term uses the original index word.
The original remainder loop stays in place.

The typed and machine matchers verify the offsets zero, one and
two, the common coefficient and bias, and the unsigned index+3
header. They cover the exact direct and captured multiplication
recipes, including powers of two with no capture. The capture
word can be resident or an actual allocated zero-page pair.
The cost check uses its resolved instruction width.

On group exit, the pass restores the consumed index and last
captured operand. It replays the failed header, including the
pending stack byte and the ninth bit of index+3 at count 255.
The empty-group path reconstructs A=3, X=0 and the original flags
and stack byte directly, while leaving the index and capture alone.
The first implementation cost up to three cycles on that path.
The revised path is faster for every tested count. Both versions'
evidence is retained separately.

The pass proves owned disjoint operands, closed retained memory
and isolated loop labels. All original labels stay in order, and
each new relative branch gets an encoded span check. The replacement
fits the original bytes. It uses the existing resident storage,
zero-page allocations and hardware stack.

| Workload | R61 → R62 PRG bytes | R61 → R62 Peddle cycles |
| --- | ---: | ---: |
| Host fixture, two coefficients and all remainders | 925 → 692 | 105,506 → 15,861 |
| Matched bounded reduction, 33 cases | 777 → 676 | 294,645 → 141,810 |
| Standalone default group loop | 435 → 334 | 270,786 → 45,820 |
| Standalone allocated-scratch group loop | 492 → 397 | 264,788 → 45,678 |

The remapped VICE probe shrinks from 607 to 512 bytes and passes
ten steps covering counts zero, two, 254 and 255. It uses the
actual allocated capture at $2a.

For the same saved 33-case calibration, Oscar64 takes 138,045 cycles
in a 463-byte PRG and stock Prog8 takes 396,345 cycles in 743 bytes.
ZeroPage is 2.7% above that Oscar64 cycle count on this workload.
The comparison includes each launcher in the PRG size and uses the
same benchmark entry-to-return timing and independent result checks.
[Frozen comparator measurements](../build/compiler-calibration-agent/competitor-measurements.json)

[Round comparison](optimization/round62-comparison.md) ·
[Verification](optimization/round62-build-verification.json)
