# Unreachable instruction removal

Round 43 removes instruction runs after an unconditional jump or return and
before the next named entry. It preserves each label, section, and data
definition. The pass runs after zero-page allocation and before branch
shortening. The existing module, loader, and fixed-placement paths retain
their layout contracts. This applies the explicit successor traversal in
Oscar64 and the post-return cleanup in Prog8. [Oscar64](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/NativeCodeGenerator.cpp#L57827) · [Prog8](https://github.com/irmen/prog8/blob/f5981a9817b8c855ebb82478cee968001b3aa4cd/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L776)

The initial candidate moved bytes observed by a fixed memory operand and could
turn a live out-of-range operand into an accepted address. The integrated pass
checks the original and possible moved address bounds, operand modes, named
control targets, and fixed memory observations. The retained source walk also
checks raw pointer conversions lowered to immediate bytes, external pointer
inputs, and explicit memory transfers. An actual ZeroPage probe read `$2c`
through a fixed pointer on round 42, `$2b` on the rejected candidate, and `$2c`
on the guarded build. A separate pinned-assembler probe retains its original
range diagnostic. The guard reduced savings on the 284 timed artifacts from
881 bytes on the intermediate candidate to 743 bytes on the integrated pass.

## Results

Across 290 same-source builds, 61 shrink by 743 bytes combined and 229 PRGs
match round 42. Of 284 timed cases, six get faster, six get slower, and 272
keep their cycle count. All 284 execute the same number of instructions.
Four of the slower cases add one cycle each. The two remaining slowdowns
occur in the default and scratch core layouts.

| Tic Tac Toe core policy | PRG bytes | Peddle cycles | Image plus claimed zero page |
| --- | ---: | ---: | ---: |
| Default | 4,157 → 4,099 | 537,218 → 538,329 | 4,159 → 4,101 B |
| KERNAL scalars | 3,842 → 3,784 | 523,408 → 521,973 | 3,886 → 3,828 B |
| KERNAL scratch | 4,168 → 4,110 | 536,347 → 536,684 | 4,174 → 4,116 B |

The three core traces have the same executed opcodes and fixed cycle costs.
The default's 1,111 extra cycles comprise 1,089 branch and 22 indexed-read
page penalties. Scalars save 1,417 branch and 18 indexed-read penalties.
Scratch adds 486 branch penalties and saves 149 indexed-read penalties.
The next layout work will use those counts to target the affected branches.

Against the original same-source baseline, the default core is 39.4% smaller
and uses 43.3% fewer Peddle cycles. Its image and four claimed zero-page bytes
total 4,101 bytes, down from 6,769. Its observed hardware stack peak fell from
15 to 14 bytes over the same test path. Both managed policies peak at 16 bytes
in this test. These runs end at the pass hook and use the host timing model.
The core fixtures declare neither a software stack nor a heap.

The original 239-build corpus totals 296,968 → 268,077 PRG bytes, a saving of
28,891 bytes (9.7%). Of the 233 timed original cases, 124 are faster and 109
retain their baseline cycles. The newer core policy variants account for
additional measurements outside that cohort.

## Verification

798 tests, 837 host cases, 74 assembler section fixtures, 96 demo builds, two
sample app builds, and eight report tests passed. All 290 label sequences and
zero-page records match round 42. The 103 saved module and placement controls
keep identical PRGs. Five focused controls keep all 24 emitted files identical,
including module payloads and sidecars. The 15 native graph rewrites match the
artifacts used in 262,144 paired executions, including an alternate named entry.
The guarded pass also passed 24 prior pinned-assembler adversaries and the two
new layout probes.

All 97 VICE runs at round 42 passed. Round 43 regenerated identical YAML plans
and reproduced the PRGs, disk images, and module payloads for that batch.

[Prior comparison](optimization/round43-comparison.md) ·
[Original comparison](optimization/round3-before-to-round43.md) ·
[Core memory](optimization/round43-core-memory.json) ·
[Verification](optimization/round43-build-verification.json)
