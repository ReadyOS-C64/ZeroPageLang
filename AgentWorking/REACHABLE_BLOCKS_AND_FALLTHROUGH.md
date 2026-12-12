# Reachable blocks and fallthrough

Round 46 follows the control graph inside a retained source function. It roots
the declared entry and any named target reached from outside the function. It
follows both branch edges and accounts for a local call's target and return.
It removes instructions outside that graph and retains the label anchors. A
forward `JMP` also becomes fallthrough when its target is the next surviving
instruction in the same function. The pass uses the existing address-observer,
operand-mode and branch-range checks. This follows the explicit root tracking
in Oscar64 and Prog8. [Oscar64](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/Linker.cpp#L622) · [Prog8](https://github.com/irmen/prog8/blob/f5981a9817b8c855ebb82478cee968001b3aa4cd/codeOptimizers/src/prog8/optimizer/UnusedCodeRemover.kt#L86)

Of the 291 saved builds, 47 shrink by 574 bytes in total and 244 PRGs match
round 45. Of 285 timed cases, 34 get faster and 251 retain the same cycle
count. All 291 label sequences and zero-page records match. The original
239-build cohort now totals 266,972 bytes, down 29,996 bytes (10.1%).

| Tic Tac Toe core policy | PRG bytes | Peddle cycles to test pass | Loaded image plus claimed zero page |
| --- | ---: | ---: | ---: |
| Default | 4,099 → 4,058 | 538,329 → 535,769 | 4,101 → 4,060 B |
| KERNAL scalars | 3,784 → 3,743 | 521,973 → 520,357 | 3,828 → 3,787 B |
| KERNAL scratch | 4,110 → 4,069 | 536,684 → 534,719 | 4,116 → 4,075 B |

Each core executes 511 fewer absolute jumps, saving 1,533 fixed cycles. The
non-JMP opcode sequence matches in each pair. Page effects save another
1,027 cycles on default, 83 on scalars and 432 on scratch. Through normal
return, scratch also avoids three taken branch page crossings in the
zero-page restore loop. The hardware stack peaks at 14 bytes on default and
16 on both managed policies through the measured pass hook, as on round 45.
The default core is 40.0% smaller and uses 43.6% fewer Peddle cycles than the
original same-source baseline.

815 tests, 838 host cases, 74 section fixtures, 96 demo builds, two sample
app builds and eight report tests passed. Fresh assembled native tests ran
294,912 pairs with exact CPU and RAM checks. The normal-return core tests
check source objects, call parameters, endpoint registers, and restored
caller and BASIC bytes. All 103 saved module and placement PRGs and 28 files
from six focused controls match. The 97 VICE plans and binary inputs match
their earlier executed runs byte for byte.

[Prior comparison](optimization/round46-comparison.md) ·
[Original comparison](optimization/round3-before-to-round46.md) ·
[Memory measurements](optimization/round46-core-memory.json) ·
[Verification](optimization/round46-build-verification.json)
