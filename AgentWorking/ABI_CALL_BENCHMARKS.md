# Static and software-stack call benchmarks

The six Peddle fixtures under
`tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/` share a
workload module and checksum within each pair. Both variants run the same
static harness and loop driver. The stack configuration changes the
parameterized workers to software-stack frames and gives them 256 bytes
of RAM at `$c800`. The measurements include the startup and caller bridges.
The nested workload also includes a stack-to-stack call.

| Workload | Timed worker calls | Result |
| --- | ---: | ---: |
| Leaf accumulator | 64 leaf calls with two word arguments | 51,617 |
| Nested update | 48 updates and 48 nested mixes with two word arguments per call | 64,322 |
| Branching accumulator | 80 calls with a word total and a byte sample across three branches | 22,335 |

## First baseline

| Workload | PRG bytes static → stack | Peddle cycles static → stack | Static frame bytes static → stack | 6502 stack peak static → stack | Software stack bytes written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: |
| Leaf | 168 → 329 | 10,045 → 26,383 | 10 → 4 | 3 → 5 | 8 / 256 |
| Nested | 290 → 809 | 16,046 → 61,279 | 20 → 4 | 5 → 7 | 26 / 256 |
| Branch | 170 → 392 | 9,412 → 25,159 | 7 → 4 | 5 → 5 | 5 / 256 |

Resident static frames are already included in the PRG. The stack reservation
uses additional RAM, and the software-stack pointer and frame pointer occupy
four zero-page bytes. The software-stack measurement is the highest address
the CPU wrote in the reserved area, expressed in bytes from its base. It is
a lower bound on the peak space reserved by live frames.

The saved and current compilers produce byte-identical PRGs and identical
measurements for all six variants. Use the paired report to compare the two
conventions within one compiler and to compare each convention across
compiler rounds. All six are included by the standard host measurement and
size-report paths. The full comparison covers 308 identical PRGs, including
302 timed cases. The full Peddle suite, 999 Zig tests and 12 report tests
passed. [Round 122 corpus comparison](optimization/round122-comparison-with-abi.md)

## Verified Round 126 results

| Workload | Static PRG bytes | Stack PRG bytes | Static Peddle cycles | Stack Peddle cycles | Stack change from Round 122 |
| --- | ---: | ---: | ---: | ---: | --- |
| Leaf | 168 | 309 | 10,045 | 24,655 | −20 bytes, −1,728 cycles (6.5%) |
| Nested | 290 | 658 | 16,046 | 49,567 | −151 bytes, −11,712 cycles (19.1%) |
| Branch | 170 | 371 | 9,412 | 24,439 | −21 bytes, −720 cycles (2.9%) |

All six variants passed fresh Peddle runs using the pinned Round 122 and
Round 126 compilers. Their PRG hashes and counters matched the archived runs.
The static variants matched their Round 122 PRGs and counters. All three
stack variants use one fewer byte of hardware stack at peak. The standalone
size summary shows both variants, their size difference and each variant's
delta from the selected baseline when available. Full and targeted timing
snapshots require all six variants.
[Round 122 to Round 126 comparison](optimization/abi-round122-to-round126.md)

## Stack code generation findings

A trial with mixed-width arithmetic in a stack worker exposed a pre-existing
bug in the saved compiler. When evaluating a byte parameter as a word,
the compiler reads the following frame byte as its high byte. The minimized
fixture at `build/opt-after/round122/abi-repros/byte_widen_stack.zp64` returns
`$8105` for `5 + $0100` with a neighboring local of `$80`. The emitted
`widen` body shows the read at frame offset one. The shipped benchmarks use
word operands for word arithmetic. The branch benchmark still passes a byte
argument and uses it for unsigned byte comparisons.

A trial stack loop with a large call bridge also exceeded the signed branch
span of the software-stack loop condition. Keeping the drivers static lets
the pairs measure the calling conventions with the same loop code at source
level. The mixed-width repro is saved above. The loop trial reported a 64tass
branch-range error at `beq while_4_end`.
