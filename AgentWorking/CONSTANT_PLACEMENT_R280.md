# R280 · Page-aware placement of private tables

Against [R279](LOOP_CALL_SCHEDULING_R279.md) at `54beba8`, both complete
Tic-Tac-Toe applications save **67 PRG bytes and 67 loaded bytes**. Every
measured cycle count tied, retaining R279's 333-cycle saving per redraw.
The applications and their memory settings are unchanged.

| Application | PRG bytes | Reduction | Loaded bytes | Static frames | Scratch |
|---|---:|---:|---:|---:|---:|
| Original | 7,518 → 7,451 | 0.89% | 7,516 → 7,449 | 243 | 18 |
| Idiomatic | 7,677 → 7,610 | 0.87% | 7,675 → 7,608 | 231 | 18 |

The maps charge alignment and reserved fill to the preceding code extent.
The 67 bytes saved came from filling gaps. Instruction count, 95 bytes of
read-only data, one runtime data byte, writable storage, zero-page use and
measured hardware stack peaks are unchanged.

## Placement decision

Oscar64's [LinkerRegion::Allocate](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/Linker.cpp#L713)
searches free chunks and considers alignment, object size and page-crossing
constraints. ZeroPage can apply the same idea after all scheduling passes.
It reuses unlabelled zero fill between a terminating RTS and its static
frame. Place whole contiguous tail sections from right to left. Keep any
unused fill first so the map ends each relocated section at the right label.

| Application | 33 bytes of source arrays | 34 bytes of lookup tables |
|---|---|---|
| Original | $251a → $155e | $253b → $157f |
| Idiomatic | $25b9 → $2106 | $25da → $161a |

The original uses 67 of 81 free bytes after moveCursor. The idiomatic
application uses separate gaps after renderOutcome and moveCursor. The
[earlier combined placement](optimization/round279-tail-probes.json) at
$17f9 cost 24 extra cycles across eight keyboard cases, up to five in
one case. Check the encoded base plus the actual maximum index, including
negative addends, even when the data itself fits in one page.

This is limited to default static applications. Modules, exported helpers,
custom placement and zero-page policies are excluded. Source pointer
bounds and whole-program native control checks must hold. Prove each
reader with the byte range solver and the actual object's extent. Reject
escaping, direct and writable references, and protect both old and new
spans against unrelated indexed accesses over their complete reach.
Rescan the result, check all branches, labels and exact image size, and
retain the original assembly if any proof fails.

## Verification

[Machine history](optimization/round280-constant-placement.json) records
hashes, placements, memory, Peddle results, static/stack data and VICE
manifests. The [replay](../docs/testing.md#replaying-the-r280-table-placement-differential)
reconstructed each entire PRG from its predecessor, moving eight labels
and patching 11 indexed operands per application. It compared execution
in lockstep, including real return bytes, reads, writes and screen/color
effects. A second fresh build of the application images reproduced the
same results. All 20 corrupted table and stale operand cases failed.

| Peddle domain | Pairs per program | Original cycles, both builds | Idiomatic cycles, both builds |
|---|---:|---:|---:|
| Startup | 32 | 806,016 | 802,976 |
| Keyboard and gameplay | 272 | 19,882,350 | 19,809,145 |
| Renderer | 4,608 | 77,884,820 | 78,506,900 |
| Direct cell | 81,920 | 167,244,048 | 167,571,728 |
| Direct helpers | 741,347 | 56,341,651 | 56,435,554 |

All 1,656,358 pairs tied. The eight static/stack benchmark pairs retained
their PRGs, all 14,708 named case timings, working RAM and stack peaks.
Only these two games changed among 41 survey programs and 552 production
images. Across 362 host inputs the same two untimed games shrank, all
356 timed inputs tied and 853 module sidecars matched. For 319 unchanged
sources against R137 the development totals now show 7,067 fewer PRG
bytes and 130,532 fewer cycles, including provisional R274 work.

ReleaseSafe passed 1,754 Zig tests. Host checks covered 247 language
successes, 571 expected compile failures, nine expected runtime failures
and 109 smoke cases. Other checks passed for 96 demos, 74 section fixtures,
both spreadsheet builds, 30 Python tests and five report steps. Both
changed games passed 23 interactive VICE steps each without degradation.
The installed compiler reproduced all 45 selected PRGs, assembly files,
labels and normalized maps. This round measures ZeroPage against its own
saved baselines. Competitor timings were not rerun.
