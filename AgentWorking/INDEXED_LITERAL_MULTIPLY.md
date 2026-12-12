# Indexed literal multiplication

Round 45 reuses the existing byte and word constant multiply plans for indexed
`*=`. The emitter loads the old value at the prepared address, runs a plan
that preserves Y and the pointer pair, and writes to that address. Byte plans
use bounded shift/add sequences. Word plans use the existing economical powers
of two and handle zero and one. The load and store retain the indexed machine
modes, including for a volatile multiplication by zero.

Under managed scratch and scalar policies, indexed byte plans that require
arithmetic scratch retain the general multiply path. The scratch-free plans
can release the multiply workspace when the rest of the program does not use
it. The existing module path and explicit inline assembly references to the
multiply helper or its storage retain the original lowering. The first
candidate exposed a real missing-symbol diagnostic for a program that called
the helper from inline assembly. The integrated build emits the same PRG,
assembly and labels as round 44 for that case.

Both multiply paths now spell accumulator shifts without an operand. Pinned
64tass can interpret `asl a` as a memory operation when `a` names a source
symbol. A real compiled `value * 3` probe with an exported function `a` now
returns 21 for input 7. The prior compiler returned 14.

## Results

| Workload | PRG bytes before → after | Peddle cycles before → after |
| --- | ---: | ---: |
| Array lookup demo | 990 → 909 | 11,807 → 11,194 |
| Array operations | 1,096 → 974 | 2,281 → 1,091 |
| Many-item pointers | 2,235 → 2,133 | 3,806 → 3,140 |

These three builds save 305 bytes combined. The other 288 PRGs and timings
match, including all three Tic Tac Toe core policies. All 291 physical
zero-page layouts and the 103 module and placement controls match. The
original 239-build cohort now totals 267,278 bytes, down 29,690 (10.0%).

In an isolated KERNAL-policy program whose only multiply is an array update
by four, the PRG fell from 164 to 32 bytes and a normal entry fell from 891 to
20 cycles under both managed policies. Removing the helper also released
six borrowed zero-page bytes. The image plus claimed zero page fell from
172 to 34 bytes, including the old restore snapshot in the loaded image.
Caller bytes match after return. The otherwise equivalent multiply-by-three
control retains its 164-byte PRG, 910 cycles, and existing claims.

## Verification

807 tests, all 838 host cases, 74 section fixtures, 96 demo builds, two sample
apps, and eight report tests passed. 49 actual source pairs supplied 11,280
direct Peddle comparisons with independent arithmetic, target, canary, and
stack checks. Four volatile traces retain exact target events. Four managed
normal-entry pairs check the result and restored caller memory. The changed
array demo passed VICE. The other 96 VICE plans and inputs match earlier runs.

[Prior comparison](optimization/round45-comparison.md) ·
[Original comparison](optimization/round3-before-to-round45.md) ·
[Verification](optimization/round45-build-verification.json)
