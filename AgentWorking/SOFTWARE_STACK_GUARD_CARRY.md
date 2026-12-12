# Omit the impossible carry in bounded stack reservations

Round 136 removes the carry-out branch from eligible private software-stack
reservations. The live pointer starts at the configured base, advances only
after a checked reservation, and returns to an earlier valid frame boundary.
When the exclusive stack end plus the requested reservation fits in 16 bits,
the addition cannot carry out. The configured capacity comparison still checks
both bytes where needed. Module bridges, externally visible stacks, and
programs with relevant address or register observers keep the general guard.
The proof uses the existing binary-mode source ABI.

| Matched workload | Stack PRG bytes | Stack Peddle cycles |
| --- | ---: | ---: |
| Branching accumulator | 271 → 269 | 16,485 → 16,325 |
| Leaf accumulator | 258 → 256 | 18,829 → 18,701 |
| Nested update | 544 → 540 | 38,382 → 38,190 |

All three static variants and the stack usage measurements match Round 135.
Across 315 artifacts, 21 shrink and run faster, saving 156 PRG bytes and
667 Peddle cycles. All 103 module and placement control binaries and 759
DLL sidecars and disk payloads match.
[Round comparison](optimization/round136-comparison.md)

The native replay checks 18 reservations at six addresses, including
one-byte-short, exact-fit, and spare-capacity cases. It verifies parameter
bytes, returned values, restored pointers, and registers and flags at the
overflow trap. Both success and failure reach their outcome two cycles
sooner. The backend unit test covers a 255-byte frame plus its two-byte
link, a zero-page observer, and a region with an end at `$10000`.
[Boundary replay](optimization/round136-native-overflow.json)

The fallback catches real 16-bit carry with SP at `$FFFF` and matches
the prior trap state and timing. The full Peddle suite, 1,017 Zig tests,
14 report tests, and 74 assembler section checks pass. The five changed
standard demos and a focused exact-fit program pass VICE.
[Corpus and VICE evidence](optimization/round136-stack-guard-carry.json)

The next startup prototype initializes FP and SP directly for a private
stack-mode main whose frame fits a known reservation. Three assembled
demos save 42–46 PRG bytes and 47–51 cycles. Integration must preserve
runtime overflow for undersized main frames, initializer order,
and stable guard labels used by nested calls.
[Main startup prototype](optimization/round136-next-main-startup-prototype.json)
