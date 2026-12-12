# Direct initialization of private stack main

Round 137 initializes a private stack-mode `main` with FP at the configured
base and SP at base plus its compile-time frame size. A fitting initial
frame needs no dynamic reservation arithmetic or capacity check. The existing
private stack and movable-image observer proofs authorize the change; module
entry points, placements, retained assembly and relevant pointer/register
observers retain the general startup sequence. Undersized regions still
compile to the same runtime overflow trap with identical state and timing.

The omitted nonempty main reservation still consumes its guard ID. Nested
calls retain their existing labels. Empty frames consume no guard ID. Local
initializers and the final pointer restoration retain their original order.
The final short-branch pass can also remove an obsolete jump once no overflow
trap remains, accounting for three extra bytes in the loop demo.

| Example | PRG bytes before → after | Peddle cycles before → after |
| --- | ---: | ---: |
| Stack main loop | 174 → 125 | 400 → 350 |
| Stack main calling static helper | 214 → 172 | 247 → 200 |
| Nested stack call | 260 → 218 | 349 → 302 |
| Recursive stack call | 345 → 303 | 1,112 → 1,061 |

Across 321 fresh matched artifacts, 11 shrink and all 11 run faster: 477 fewer
PRG bytes and 530 fewer Peddle cycles in total. These sums describe this corpus,
not one program. Both compiler pins ran the current 206 language-pass and
109 smoke cases, plus 566 compile-fail and nine runtime-fail cases. Six other
samples receive size-only measurement. All 315 prior-round sources still have
matching source/import hashes; six fixtures have joined the corpus. Fresh
before and after snapshots isolate the compiler change from concurrent work.

All six static/stack calling benchmarks match their before measurements.
Software stack reservations, measured hardware/software stack use, all
non-code section sizes, zero-page records and retained label order match.
All 103 module/placement control PRGs and 818 DLL sidecars or disk payloads
are byte-identical. This pass reduces resident code, without reducing reserved
stack RAM. [Matched results](optimization/round137-comparison.md)

Verification passes: 1,020 Zig tests, 14 report tests, 74 assembler section
checks, the complete host suite, all four changed standard VICE demos and an
exact-fit VICE program at `$C8FF`. Native Peddle replay checks 17 combinations
of base and capacity, covering page crossings, exact fits and one-byte-short
traps, initialized local bytes, hook results, balanced hardware stack and
restored SP/FP. Unit fixtures use first-class `memory` and `callconv(.stack)`
syntax and also cover empty frames and remapped zero-page pointers.
[Native replay](optimization/round137-native-main-startup.json),
[artifact hashes and VICE manifests](optimization/round137-main-startup.json).

The host SDK changed during the pause. Pinned Zig's C++ emulator build fails
with the macOS 27.2 headers (`INFINITY` undeclared). Verification succeeds with
Command Line Tools, the installed macOS 26.5 sysroot, and an explicit Zig
`--libc` configuration pointing both include directories at that SDK's
`usr/include`. No compiler source or vendored runtime changes were needed.
The exact successful summary and SDK configuration are saved under
`build/opt-after/round137/`.

The next measured candidate uses immediate byte operands directly instead of
staging them in software-frame math scratch. Assembled prototypes save 16 bytes
and 90 cycles in the loop demo, and eight bytes and 60 cycles in the recursive
demo. Retain general evaluation for calls, observable frames and unknown
operands. Verify exhaustive byte arithmetic before integration.
[Prototype evidence](optimization/round137-next-byte-math-prototype.json)
