# Bytewise forwarding for nested stack arguments

Round 133 copies earlier wide arguments one byte at a time from caller FP
to the callee parameter area. The reservation check precedes the copies,
and the destination lies beyond the caller's live frame and the saved
link. The pass requires matching typed frame arguments and the private
bridge audit for stack, register, and resident address observers.

The final wide argument keeps the prior copy sequence. Its high byte is
the value X carries into the callee, even when one or more byte arguments
follow. Keeping it costs one byte and four cycles per nested invocation
relative to the all-bytewise prototype. It makes the callee entry state
identical, including A, X, Y, flags, and both stack pointers.

The nested benchmark drops from 548 to 547 PRG bytes and from 38,623
to 38,431 Peddle cycles. The existing 256-byte reservation, 21-byte
software-stack write extent, and six-byte hardware-stack peak are
unchanged. All five other static and stack variants match Round 132.
[Matched benchmark comparison](optimization/round133-comparison.md)

The nested benchmark is the only change among 315 paired artifacts. All
103 module and placement controls and 759 DLL sidecars and disk payloads
match. The full Peddle suite, 1,014 Zig tests, 14 report tests, 74 assembler
checks, and a focused mixed-word VICE run pass. The standard demo PRGs
match Round 132.
[Corpus and VICE evidence](optimization/round133-stack-word-forwarding.json)

Native Peddle checks 4,802 before/after pairs at 14 frame bases with mixed
word and byte arguments. This includes source and destination page
crossings and an exact-fit reservation. All cases match complete callee
entry and bridge return state and save four cycles.
A separate one-byte-short case reaches the same trap with identical
registers and pointers before the bridge writes the link or arguments.
[Native differential replay](optimization/round133-native-word-forwarding.json)

The follow-up assembled prototype replaces in-range conditional branch
and jump pairs in the stack benchmarks. It saves 9 bytes and 308 cycles
on branch, 3 bytes and 66 cycles on leaf, and 3 bytes and 49 cycles on
nested. The existing branch pass rejects images with the software-stack
overflow `BRK`. A proof can recognize the exact compiler-generated
trap while preserving the guard against arbitrary control transfer.
[Short branch prototype](optimization/round133-next-short-branch-prototype.json)
