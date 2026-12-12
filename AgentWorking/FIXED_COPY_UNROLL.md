# Unroll fixed-address page copies

Round 111 processes two bytes before testing for Y wrap in the
fixed-address full-page copy. The 256-byte loop still uses the same
absolute indexed operands and performs each read immediately before
its matching write. The exit keeps the low and high bytes of the last
index in Y and X while publishing them to scratch. It then uses those
registers to compute the final destination pointer. The existing proof
that A, X and arithmetic flags die at the join still applies.

| Layout | R110 → R111 PRG bytes | R110 → R111 Peddle cycles |
| --- | ---: | ---: |
| Default | 761 → 766 | 487,407 → 486,639 |
| KERNAL scalar allocation | 800 → 807 | 476,642 → 475,884 |
| KERNAL scratch allocation | 800 → 807 | 476,642 → 475,884 |

The exit-only prototype saves two bytes at equal timing in the default
layout. In the managed layouts, the original scratch reloads were
already two bytes each, and the exit-only candidate adds ten cycles
through layout changes. Combined with unrolling, those layouts still
save 758 cycles each. The independent call matrix also finds some short
copies two cycles slower, while full-page copies save 382 or 384 cycles.
The guarded dynamic copy and the other calibration kernels match R110.

Native Peddle verified 308 paired calls and 52 whole-program returns,
covering both overlap directions, 255/256/257 boundaries, the RAM edge,
return state, stack, scratch and zero-page restoration. Twelve
specialization controls kept identical PRGs. The focused VICE checks
verify the endpoint and destination canaries on a managed 257-byte copy.
The 302-image corpus grows by 19 bytes and saves 2,284 cycles. The other
299 images, including all 103 module and placement controls, are
byte-identical. The corpus keeps its labels and zero-page allocations.
The compiler passed 992 compiler and runner tests, 849 host cases,
74 section checks, 96 demos, two sample apps and eight report tests.
VICE passed 18 fresh steps. The historical nine-step plan needed the
current retry allowance so its first memory read could wait for autostart.

The next prototype uses Y to publish the count low byte on the nonzero
paths. The 257-byte path increments Y after copying its extra byte.
The prototype saves one byte and eight cycles in each layout against
Round 111.

[Per-program deltas](optimization/round111-comparison.md) ·
[Native fixed-copy replay](optimization/round111-native-fixed-copy.json) ·
[Build verification](optimization/round111-build-verification.json) ·
[Count-in-Y prototype](optimization/round111-fixed-copy-y-count-prototype.json)
