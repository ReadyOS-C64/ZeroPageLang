# Indexed compound updates

Round 44 prepares one destination for the eight indexed compound operators.
It reads the original value before the right-hand expression and writes back
to the captured destination. This also fixes the order for effectful shift
counts and nested multiplication. The original reproducer now returns `$0104`,
matching the pinned Zig result. Round 43 returned `$0204` because it evaluated
the index twice.

Oscar64 reuses the translated lvalue in compound operations. Prog8 keeps the
index in Y when the intervening instructions preserve it. ZeroPage uses the
same ideas with Zig's evaluation order and the existing machine addressing
modes. [Oscar64](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/InterCodeGenerator.cpp#L2685) · [Prog8](https://github.com/irmen/prog8/blob/f5981a9817b8c855ebb82478cee968001b3aa4cd/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L503)

The emitter keeps Y and the pointer pair live for simple ALU operations and
constant shifts. An effectful RHS can require up to three address bytes and
two value bytes on the hardware stack per active update. The generated reads
and writes retain the old byte order and indexed address modes. The volatile
tests observe the same physical target events, including the NMOS store's
dummy read, with one index effect.

## Results

Twelve of the 290 prior images shrink by 633 bytes in total. All twelve use
fewer Peddle cycles and the other 272 timed images retain their cycle count.
The new normal-entry regression fixture passes at 694 PRG bytes and 1,579
cycles. Its round 43 assertion fails, so it is excluded from the delta.

| Workload | PRG bytes before → after | Peddle cycles before → after |
| --- | ---: | ---: |
| Many-item pointers | 2,563 → 2,235 | 4,301 → 3,806 |
| Array operations | 1,167 → 1,096 | 2,343 → 2,281 |
| Shift fixture | 3,230 → 3,147 | 11,930 → 11,814 |
| Oscar64-inspired struct-of-arrays workload | 1,475 → 1,451 | 11,627 → 11,178 |

The 290 prior label sequences and physical zero-page layouts match. Two
managed struct-of-arrays maps record lower use counts for `math_tmp`, from
336 to 272, with the same claim. All three Tic Tac Toe core PRGs match round
43. The original 239 same-source builds now total 267,583 bytes, down 29,385
bytes (9.9%).

## Verification

803 tests, all 838 host cases, 74 section fixtures, 96 demo builds, two sample
apps, and eight report tests passed. A fresh matrix on the pinned round 43 and
44 compilers ran 12,320 Peddle pairs, two instrumented volatile traces, and
three normal-entry policy pairs. The new compiler matches the source oracle
in each case. Six explicit rejections preserve their diagnostics. All 103
module and placement controls keep identical PRGs. A DLL control with a
compound update in resident main preserves its public export contract and
relocated payload.

VICE passed both changed demo binaries. The other 95 VICE plans and binary
inputs bind to the executed round 42 batch by exact identity.

[Prior comparison](optimization/round44-comparison.md) ·
[Original comparison](optimization/round3-before-to-round44.md) ·
[Verification](optimization/round44-build-verification.json)
