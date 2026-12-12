# R281 · Keeping the low byte in A during a word recurrence

Against [R280](CONSTANT_PLACEMENT_R280.md) at `c5eedcc`, the renderer
saves **357 CPU cycles per board** in each Tic-Tac-Toe application. The
original remains at 7,451 PRG bytes and 7,449 loaded bytes. The idiomatic
application remains at 7,610 and 7,608. All previous labels, writable
storage and stack peaks are unchanged. Each renderer still peaks at six
hardware stack bytes, including the test caller.

| Peddle domain | Pairs per program | Original before → after | Fewer cycles | Idiomatic before → after | Fewer cycles |
|---|---:|---:|---:|---:|---:|
| Board redraw | 4,608 | 77,884,820 → 76,239,764 | 2.11% | 78,506,900 → 76,861,844 | 2.10% |
| Startup to first input | 32 | 806,016 → 794,592 | 1.42% | 802,976 → 791,552 | 1.42% |
| Keyboard and gameplay | 272 | 19,882,350 → 19,611,387 | 1.36% | 19,809,145 → 19,538,182 | 1.37% |
| Direct cell | 81,920 | 167,244,048 → 165,645,648 | 0.96% | 167,571,728 → 165,973,328 | 0.95% |
| Direct helpers | 741,347 | 56,341,651 unchanged | 0% | 56,435,554 unchanged | 0% |

Relative to R278, the combined R279–281 changes save 690 cycles per
redraw, 4.00% and 3.97% respectively, plus 67 loaded bytes each. These
are the same application sources. Keyboard cycles use deterministic GETIN
input and exclude human waiting. Competitor comparisons remain separate.

## Why this works

Oscar64 distinguishes [carry consumers and flag definitions](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L2034)
and [uses liveness when rewriting arithmetic](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L3410).
This ZeroPage change reuses the existing certificate for the guarded
word recurrence and checks the actual caller continuation for every
potentially changed status bit, including source consumers.

After the low-byte addition and store, A holds the result and carry
records overflow. Load the high byte into X, branch over INX on clear
carry, and always store X. This avoids the original high-byte ADC,
transfer and low-byte reload. The binary update through the jump costs
14 cycles without carry and 15 with carry, down from 19. The measured
branches stay within a page. Nine cells each need eight updates after
the seed. Of these 72 updates, three carry. That gives 69 × 5 + 3 × 4
cycles saved. Three unreachable bytes after the jump preserve the original
seed, decimal JSR, return address and continuation, trading the possible
three-byte saving for stable layout.

The decimal path still calls the original helper. Unchanged public roots,
address and alias proofs, control checks and exact producer replay still
apply. If N/Z/C/V can be observed after the original call, the previous
sequence remains. The new private branch label uses the reserved inline
prefix. Tests include a renamed helper and a label collision.

## Evidence and scope

The [machine record](optimization/round281-binary-stride.json) includes
both PRG hashes and exact instructions for each application. The
[replay](../docs/testing.md#replaying-the-r281-binary-word-update) checks
all 65,536 cached words under 32 binary flag combinations at both real
instruction addresses, including $ffff wraparound. Every case preserves
the low byte and publishes the expected high byte once. All 14 damaged
instruction sequences failed the comparison.

Across 1,656,358 application pairs, the oracle checks the real reads,
writes, CPU state, source cuts and hardware return payloads. Only the
verified low reload disappears. It tracks differences in N/Z, C and V
until the LDA, LSR and ADC that overwrite them. Any intervening reader
of an unverified flag fails. The original program and idiomatic program
each produced exactly 716,408 binary updates across the five domains.
Every measured case tied or improved. A second build of both application
pairs reproduced the same measurements.

Only the games changed among 41 survey cases and 552 production images.
All 14,708 cases across eight static/stack pairs matched for cycles, PRG,
working RAM and hardware peak. For the 362 host inputs, all 356 timed
fixtures tied. Both changed games are outside the host timing subset.
All 853 module sidecars matched. For the 319 unchanged R137 sources the
development totals remain down 7,067 PRG bytes and 130,532 host cycles,
including provisional R274 work.

ReleaseSafe passed all 1,755 Zig tests. Host verification covered 247
language passes, 571 expected compile failures, nine expected runtime
failures and 109 smoke cases. All 96 demos, 74 section fixtures, both
spreadsheet builds, 30 Python tests and five report steps passed.
Both changed applications passed their 23 interactive VICE steps with
no degraded steps. The installed compiler reproduced all 45 selected
images, assembly files, labels and normalized maps.

## Further measurement

A [separate assembly experiment](optimization/round281-capture-probe.json)
removed the capture reload before argument setup in temporary copies.
Both games saved a further 324 startup cycles for 32 binary entry states
at equal image size. This is a lead for the next pass. It is excluded
from all compiler results above.
