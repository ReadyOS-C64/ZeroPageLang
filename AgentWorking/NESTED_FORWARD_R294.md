# R294 · Reuse a private child argument after a nested call

Compared with [R293](DISPLAY_LAYOUT_R293.md) at `a38bba8`, the
explicit nested stack benchmark uses **1.74% fewer cycles and 2.83%
fewer PRG bytes**. The [results](optimization/round294-nested-forward.json)
include the per-input cycle pairs, memory ranges, compiler and artifact
hashes, adverse tests and VICE cases.

| Workload | PRG bytes R293 → R294 | Peddle cycles R293 → R294 |
|---|---:|---:|
| Nested stack, 225 inputs | 494 → 480 | 147,372 → 144,802 |
| Nested static, same inputs | 447 unchanged | 138,290 unchanged |
| Stack host fixture, 48 iterations | 238 → 224 | 10,879 → 10,399 |
| Additional binary grid, stack | 494 → 480 | 31,798,528 → 31,101,888 |
| Decimal-mode grid, stack | 494 → 480 | 12,583,936 → 12,042,496 |

The measured gap to the static version fell from 9,082 to 6,512 cycles
and from 47 to 33 bytes. Of 225 original inputs, 209 improved, 16 were
unchanged and none regressed. The explicit, default and original stack
source variants generated the same changed image. Count this gain once.
The other 38 discovery images, including both games and Spreadsheet,
were exact. This is a within-compiler comparison.

## Decision and proof

[Oscar64 register forwarding](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L19532-L19570)
retains an address fact only when incoming paths agree.
[Its local store elimination](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L38239-L38261)
checks aliasing and later uses before erasing a store. ZeroPage applies
these ideas to a caller word duplicated in a child parameter. The
R292 profile measured 257 such calls. An assembly trial removing only
the transfer to A saved 514 cycles. Forwarding both bytes saved 2,570.

The pass requires a typed two-byte local, a distinct first word formal,
an actual source call, exact native frame pointers and stack tops,
and a straight path from the two duplicate stores through one JSR to
the two ADC reads. It excludes additional local accesses and other
child argument writes across the whole image, including indirect
aliases. The two guard labels must be unreferenced. A and N/Z must die
before a consumer can observe the removed TXA. The caller keeps the
source assignment markers. The existing stack proof reruns after
placement and checks each retained PC, access and pointer bound.

Two absolute stores and a TXA cost ten cycles and seven bytes per
site. Rechecking branch reach and page costs recovered a further
seven bytes of unused fill. Update and mix still run with their
original frames, parameter writes and JSR/RTS. The program touches
eight distinct software stack bytes instead of ten. The reservation
is 256 bytes and the written high-water mark is 16 bytes. Resident
working storage stays at 13 bytes, distinct zero-page use at six,
and hardware stack depth at eight additional bytes. Loaded RAM fell
from 492 to 478 bytes. No ABI or public entry changed.

## Verification

The [native replay](../docs/testing.md) compares 71,009 pairs, including
every seed at count one, every count for 16 seeds and 1,152 decimal
runs. The binary oracle checks the arithmetic independently. Decimal
calls compare real machine results, including port writes, against R293.
Every return checks CPU state and the real hardware stack payload.
The old private word must agree with the argument and the new slot
must retain its initial contents. Eight damaged images were rejected.
The installed compiler reproduced the result. The shared checker also
passed 147,834 static and 139,968 stack word control pairs with unchanged
cycles and five adverse checks each.

All eight static and stack pairs ran on 14,708 named cases. All 552
production images and 853 module sidecars were exact. One of 362 host
inputs changed. Across the 319 matching R137 sources the development
delta is −9,057 PRG bytes and −134,325 host cycles, with the inherited
R274 allocation caveat. ReleaseSafe passed 1,781 tests. Host coverage
was 247 successes, 571 compile rejections, nine runtime failures and
109 smoke cases. All 96 demos, 74 section fixtures, 30 Python tests,
16 application tests, optimization reports and D64/D81 builds passed.
The installed compiler reproduced 45 outputs. VICE passed 144 cases
in 32 steps across all 16 programs using an external launcher that
changes only the BASIC SYS destination and checks results and stack
pointer restoration under normal IRQs.
