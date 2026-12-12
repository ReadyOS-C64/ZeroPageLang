# Forward scalar arguments from the caller frame

Round 126 forwards arguments in standalone stack-to-stack calls when
every argument names a parameter or local of the matching scalar type
and width. The caller FP still addresses the original slots while the
bridge checks the reservation, pushes the link, and writes each callee
parameter above the old SP. The selected stack range and indexed bus
reads stay in ordinary RAM. Computed arguments use the original staging
path. This pass retains the frame layout, reservation size, and parameter
offsets, including the space allocated for argument scratch.

| Workload | PRG bytes before → after | Peddle cycles before → after |
| --- | ---: | ---: |
| Nested ABI benchmark | 692 → 658 | 52,783 → 49,567 |
| Exact-fit nested stack | 391 → 374 | 547 → 513 |

Two of 310 matched PRGs save 51 bytes and 3,250 Peddle cycles. The
nested benchmark saves 6.1% of its cycles and reproduces the assembled
prototype byte for byte. Peak hardware-stack usage is six bytes and
the software stack still writes through byte 26 of its 256-byte
reservation. The other ABI benchmarks and the 103 module and placement
controls match the baseline binaries. [Round 126 comparison](optimization/round126-comparison.md)

Twelve successful paired Peddle cases with mixed byte and word
arguments match the result, flags, registers, restored pointers, and
stack bytes outside private argument scratch. Six one-byte-short
reservations reach the same overflow trap and match the stack
pointers. The compiler omits the scratch writes on both paths.
The full host suite, 1,003 Zig tests, 12 report tests, 74 section
checks, 96 demos, and two sample apps pass. A VICE program exercises
mixed-width forwarding with a successful border assertion. All 97
standard PRGs and plans match saved inputs.
[Boundary replay](optimization/round126-native-forwarding.json) ·
[Corpus and VICE evidence](optimization/round126-stack-argument-forwarding.json)

A separate assembled frame compaction prototype takes the nested
benchmark's software-stack peak from 26 to 22 bytes at the same PRG
size and cycle count. The driver and nested call sites must agree on
the smaller frame layout before integrating that change.
[Frame compaction prototype](optimization/round126-next-frame-prototype.json)
