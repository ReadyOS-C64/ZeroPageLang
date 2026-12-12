# Size and memory results through R40

Same-source baseline: R3-before, 2026-11-09. Accepted R40 compiler
`efe4fcad17c309eff3bbbd2731202541fdf9b8ae71ff0219524c57c505a0197b`.

| Workload | PRG before → R40 | Smaller |
| --- | ---: | ---: |
| Core game logic | 6,767 → 4,157 | 38.6% |
| Full Tic Tac Toe | 9,866 → 7,518 | 23.8% |
| Idiomatic Tic Tac Toe | 9,890 → 7,677 | 22.4% |
| High-level buffered greeting | 2,247 → 1,906 | 15.2% |

Original239-artifact total296,968→268,600B:28,368fewer /9.6%;122smaller/110same/
7larger. Corpus totals are not one application's RAM consumption. Earlier
source/ABI changes remain excluded. These contiguous PRGs have a two-byte file
header that is not loaded; ordinary loaded image is PRG−2.

| Current core source policy | PRG | Loaded image | Claimed ZP | Snapshot inside image | Image + ZP |
| --- | ---: | ---: | ---: | ---: | ---: |
| Default | 4,157 | 4,155 | 4 | 0 | 4,159 |
| KERNAL / scratch | 4,168 | 4,166 | 8 | 4 | 4,174 |
| KERNAL / scalars | 3,842 | 3,840 | 46 | 42 | 3,886 |

R40 removes147code bytes per core configuration without changing storage claims.
Scalar policy saves315PRG /273combined bytes relative to current default. Its
46ZP bytes are38parameters+4scratch+4fixed pointers;42borrowed bytes are restored
on normal exit using the42B snapshot already in the image. Scratch-only still
costs11PRG /15combined bytes relative to default. These are source policy
comparisons, not further same-source cumulative savings.

Default frames237B+resident scratch4B sum241resident bytes; scalar frames199B+
snapshot42B also sum241. Those bytes already belong to the image. Moving
parameters into ZP is not deleting their storage; smaller instructions provide
the net image benefit after lifecycle overhead. No new local claims are counted.

Greeting's unchanged3024buffer bytes plus6fixed ZP bytes yield total owned
RAM5275→4934B, a341B/6.5% saving. Balanced greeting owns7ZP bytes and yields
4865→4658B, a207B/4.3% saving. Buffers sit outside these PRGs; neither has a heap.
Separate color RAM, shared system workspace and hardware stack are excluded.

No cumulative peak hardware/software-stack or heap high-water reduction has been
established. Arena/stack/heap capacity is not measured use. Other apps' module
windows, staging, heaps and REU reservations need separate accounting. R39's
dynamic pointer-field stores can add2resident bytes per emitted store site; that
correctness cost is documented, not an optimization saving. Local allocation
still has a private prototype with hot gains/cold regressions and a new cost gate
under development; overlay/packing savings remain unclaimed.

Evidence: R40 before/after/cumulative/invariant reports and frozen PRGs/maps,
`scripts/compare_repeated_hello.py`, `docs/memory-model.md` and the historical
`overall-memory-through-round38.md`. Timing/behavior scope is in
`overall-through-round40.md`; latest real VICE/ROM checkpoint remainsR30.
