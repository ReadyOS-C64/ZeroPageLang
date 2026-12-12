# Move counted byte-loop comparisons to the latch

The late backend recognizes generated nonempty byte loops with a hidden
resident word counter. The first trip starts with A equal to zero and
falls through into the original body. The repeat path keeps the existing
INC, reloads the counter, compares it with the trip count, and branches
directly back to the body while the count permits. The body and normal
exit receive the original post-compare register and flag state on each
repeat. The body may still exit early.

The first-trip load is omitted when the preheader proves A is already
zero. The first compare remains when C, N or Z may be observed. The
liveness proof treats the latch as a kill for those flags and checks
every path that bypasses it. Other candidate headers remain closed to
the proof so one loop cannot rely on another loop's removed compare.

The preheader must initialize both counter bytes without an alternate
entry. Its subsequent stores must resolve to disjoint resident storage
or a verified compiler pointer pair in zero page. All internal labels
must be closed to external references. Retained relative branches stay
between body and latch. The new backward branch has a 118-byte body
limit, verified at the boundary with 64tass. Overlapping candidates
prefer the shorter loop. The final rewrite must shrink the image.

| Workload | PRG bytes R68 → R69 | Peddle cycles R68 → R69 |
| --- | ---: | ---: |
| Tic Tac Toe core, default | 4,013 → 4,009 | 494,286 → 486,032 |
| Tic Tac Toe core, scalars | 3,698 → 3,694 | 480,911 → 472,585 |
| Tic Tac Toe core, scratch | 4,024 → 4,020 | 493,156 → 484,905 |
| For-loop language fixture | 1,661 → 1,609 | 5,376 → 5,046 |

The 301-program comparison finds 44 transformed loops and saves 100
bytes and 25,530 stepped CPU cycles across 13 smaller, faster images.
Ten are outside the core profiles. All physical zero-page layouts and
all 103 saved module and placement PRGs match. The three calibrated
workloads retain exact images and timings across their 313 cases.

The independent Peddle matrix checks 20,480 pairs, including 10,240
with decimal mode set, and compares complete RAM, endpoint registers,
and ordered writes and stack accesses. The original sequence has one
extra read of the hidden counter on first entry. The VICE probe checks
normal completion, early return and 255 trips. The existing counted-copy
probe also passes with its 16-byte destination assertion rebound to the
relocated label. All 909 build tests and 848 host cases pass. The
core stack peaks remain 14 bytes for default and 16 bytes for
either managed profile. The emitted label sequences are identical.
When the initial header disappears, its top and body labels may
share an address and appear in reverse order in the address map.

[Corpus measurements](optimization/round69-comparison.md) ·
[Native replay](optimization/round69-native-verification.json) ·
[VICE proof](optimization/round69-vice-verification.json) ·
[Core RAM and stack](optimization/round69-core-memory.json)
