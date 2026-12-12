# Size and memory results through R38

Controlled baseline: R3-before, 2026-11-09. Last accepted compiler:
`ab822c696bcfa4dac1295d51afca4c92531150a734a4f91087cf8de1ca883932`.
R39 and private local-placement/branch candidates are not included. Counts are
bytes. These contiguous PRGs have a two-byte file header that is not loaded.

| Same-source workload | PRG before | PRG R38 | Smaller | Loaded image before → R38 |
| --- | ---: | ---: | ---: | ---: |
| Core game logic | 6,767 | 4,304 | 36.4% | 6,765 → 4,302 |
| Full Tic Tac Toe | 9,866 | 7,518 | 23.8% | 9,864 → 7,516 |
| Idiomatic Tic Tac Toe | 9,890 | 7,677 | 22.4% | 9,888 → 7,675 |
| Mostly high-level buffered greeting | 2,247 | 1,906 | 15.2% | 2,245 → 1,904 |
| Balanced buffered greeting | 1,836 | 1,629 | 11.3% | 1,834 → 1,627 |

The original 239-artifact cohort totals **296,968 → 269,608 PRG bytes**:
27,360 fewer / 9.2%. There are 122 smaller, 110 unchanged and seven larger
artifacts. This corpus sum is not one application's RAM use. Earlier source/ABI
changes are excluded from these controlled percentages.

## Total owned RAM and fixed buffers

The mostly high-level greeting retains 3,024 buffer bytes (two 1,000-byte screen
matrices and one 1,024-byte text ring) plus six fixed ZP bytes. Loaded image plus
these reservations is **5,275 → 4,934 bytes**, saving341 / **6.5%**. Balanced
greeting retains the same buffers and seven ZP bytes: **4,865 → 4,658**, saving207 /
**4.3%**. Neither has a heap. These totals exclude separate color RAM, shared
system memory and hardware-stack use; the buffers are not inside those PRGs.

## Current core zero-page configurations

These are different source-declared policies, not additional cumulative wins
over the same source. R38 frozen PRGs/maps were inspected directly.

| Policy | PRG | Loaded image | ZP claimed | Restore snapshot inside image | Image + ZP |
| --- | ---: | ---: | ---: | ---: | ---: |
| Default | 4,304 | 4,302 | 4 | 0 | 4,306 |
| KERNAL / scratch | 4,315 | 4,313 | 8 | 4 | 4,321 |
| KERNAL / scalars | 3,989 | 3,987 | 46 | 42 | 4,033 |

The scalar configuration saves315 PRG bytes and **273 combined image-plus-ZP
bytes (6.3%)** relative to the current default. Its46 claimed bytes comprise38
parameter, four scratch and four fixed pointer bytes. The42 borrowed bytes are
saved/restored on normal exit; their snapshot already occupies42 image bytes,
so do not count it twice. Scratch-only policy costs11 PRG /15 combined bytes;
that regression remains visible.

Default core has237 static-frame bytes and four resident scratch bytes. Scalar
core has199 static-frame bytes and a42-byte restore snapshot: both sum to241
resident data bytes in these categories. The parameter storage moved into ZP;
it was not deleted. Smaller instructions provide the net image saving after
lifecycle overhead. These frame/scratch/snapshot bytes already belong to the
loaded image and must not be added again.

## Unmeasured and pending

No cumulative peak hardware-stack, software-stack or heap high-water reduction
has been established. Configured stack/heap/arena capacity is not measured use.
Other images can reserve module windows, staging, REU or heap memory outside
their PRG; those reservations need separate accounting. The local-ZP candidate
has isolated gains and cold lifecycle regressions under review; none is included
above. No accepted frame overlay or local packing saving is claimed.

Evidence: `round3-before.jsonl`, `round38-after.jsonl`,
`round38-cumulative-summary.json`, frozen `build/opt-after/round38/{artifacts,comparison}`
PRGs/maps, `scripts/compare_repeated_hello.py`, and `docs/memory-model.md`.
Behavior verification and CPU-cycle limits are in `overall-through-round38.md`;
the latest real VICE/ROM checkpoint remains R30.
