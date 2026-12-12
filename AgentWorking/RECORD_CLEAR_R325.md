# R325 · Compact a zero record at application entry

The [selector](../src/codegen/tass64/record_clear.zig) replaces 1,270
bytes of straight-line stores with 193 bytes of code in both measured
Sidetris builds. It runs on the original sources. The [R324
compiler](PACKED_DIVISION_R324.md) supplies the baseline.

| Sidetris source | PRG before | PRG after | Reduction | Resident bytes before → after | Mutable bytes | Zero-page bytes |
|---|---:|---:|---:|---:|---:|---:|
| Matched | 13,793 | 12,716 | 7.81% | 13,811 → 12,734 | 548 | 20 |
| Matched, tuned | 12,927 | 11,838 | 8.42% | 12,945 → 11,856 | 516 | 20 |
| Original with inline assembly | 16,830 | 16,830 | 0% | | | |

The tuned image recovers 12 additional bytes of alignment padding.
Resident counts include the loaded image and used zero page. Loaded
mutable storage is counted once. Hardware stack usage is excluded.
The inline assembly control stayed byte identical.

## Cost and eligibility

The original emits a load and store for each byte, including paired
low/high loads and stores for words. At entry the record is unpublished.
Only immediate pointer declarations into distinct local slots may
precede it. Require a typed record of at most 256 bytes, exact contiguous
zero stores including a word load that establishes X, and a static
frame in ordinary RAM. Recheck actual field addresses against the
storage model. Reject altered values, missing stores, labels inside
initialization, custom placement, heap and stack configurations, module
interfaces, exported helpers, application interrupt ownership, inline
assembly and conflicting loop names.

Check explicit image addresses, indexed pointer reads and compound
updates before selection. This is an entry-only rule. It leaves all
subsequent indexed video stores intact. It assumes that later dynamic
writes respect the application's memory ownership. It supplies no
general proof for moving accesses past a call or reordering published
state. Keep the other relocation and alias checks in place.

The search tries seven through sixteen stores per iteration and
two or more trips, then emits the remaining stores directly. X starts
at 256 minus the trip count and wraps to zero. Each biased absolute
indexed address targets a disjoint run. Even the preceding-page
dummy reads stay in RAM. A, X, N and Z finish as in the scalar code.
The other flags, Y and the stack are untouched. Every invocation
performs the clear, regardless of the PRG's initial contents.

The search charges six cycles for INX and a taken BNE across pages
and four on exit. It minimizes worst-case cycles within one sixth of
the original size when possible. Otherwise it chooses the smallest
variant that does not slow initialization. The 254-byte record uses
16 stores per iteration, 13 iterations and 46 direct stores. This
bounds execution at 1,304 cycles. The actual latch stays on one
page and takes 1,292 cycles for the entire clear.

## Peddle cycles in linked images

| Operation | Matched before → after | Tuned before → after |
|---|---:|---:|
| Initialize record | 1,524 → 1,292 | 1,524 → 1,292 |
| Hard drop | 38,480 → 38,451 | 31,684 → 31,655 |
| Clear four columns | 24,371 → 24,313 | 23,883 → 23,825 |
| Rotate near floor | 2,618 → 2,618 | 2,361 → 2,354 |
| Default interval | 318 → 317 | 212 → 212 |
| Layout with zero score | 314,952 → 314,898 | 277,767 → 276,763 |
| Move and flush | 6,628 → 6,628 | 6,353 → 6,341 |

Initialization saves 232 cycles (15.22%). The gameplay changes result
from placement, including branch and indexed page crossings. They
do not imply a frame-rate gain or guarantee the same outcome on
another layout. Raster-dependent seeds can change with startup timing.

The first compiler trial favored a 34-byte loop with seven stores.
It saved more PRG bytes but took 1,451 cycles and increased hard drop
and column clearing by 21 and 49 cycles respectively. Introducing
biased addresses too early also prevented pruning an unused capture,
costing two zero-page bytes and two saved BASIC bytes. Waiting until after
capture pruning resolves the scratch regression. The final pass runs after register cleanup
and zero-page allocation. The [record](optimization/round325-record-clear.json)
retains both variants and all six gameplay measurements.

## Reproduction and coverage

Run the [replay](optimization/round325-record-replay.py) with
`--before`, `--after` and a fresh `--output` directory. It uses the
sibling Sidetris comparison project for both sources and the Peddle
oracle. Reassembly with two boundary labels must reproduce each
complete image byte for byte. The isolated test substitutes RTS after
the interval and checks RAM outside the record, the zero result and
the exit registers and flags for 256 starting patterns per image.
Game assertions and gameplay profiles use the unchanged complete PRGs.

The matched and tuned images each pass 1,740 assertions before and
after. Each final VICE plan passes 110 steps with the comparison
harness's deterministic seed and clock fixture. The VICE image hashes
match the replay. The 45 installed profiles including both division
conventions, 362 host images, 853 module sidecars and 552 production
controls stay exact. The pre-R137 comparison remains 10,267 fewer
bytes and 136,532 fewer cycles across 319 matching sources. The
application improvements are separate from that corpus.

The [size sweep](optimization/round325-clear-grid.py) takes the same
arguments as the replay. It caught a regression in early selection.
For a 14-byte record, ordinary cleanup removes repeated loads and
takes 60 cycles. The proposed loop needed 83 or 84. Running selection
last retains the faster straight-line code. With an indexed screen
store present, the old compiler keeps all the loads and takes 84
cycles. In that case the loop saves 42 bytes and costs at most 84
cycles. The sweep covers sizes 3 through 256 in both contexts.
The 265 unchanged PRGs match exactly. Each of the 243 optimized PRGs
shrinks by exactly the size saved in its initializer. All selected clears
pass Peddle checks for all RAM, exit registers, flags and cycle and
size bounds on both same-page and cross-page branches. Each row
records cycles followed by code bytes.

All 1,819 Zig tests and 46 Python tests pass. Rebuilt 96 demos, checked
74 section fixtures, and built both Spreadsheet variants.

## Next target

The [replay](optimization/round325-record-replay.py) counts entries to
actual ten-byte sequences that copy a static game pointer into
`$fb/$fc`. There are 189 sites in matched and 170 in tuned. Clearing
four columns executes 416 copies in either image, costing 5,824 cycles.
Layout calls the individual display helper 457 times in each build.

The [experiment](optimization/round325-pointer-trial.py) replaces four
copies in the leaf column routine with one at entry. Pass the replay
output as `--replay`. Both experimental images save 30 bytes. Four
columns take 24,313 → 18,503 cycles in matched and 23,825 → 18,015 in
tuned. The [results](optimization/round325-pointer-trial.json) cover
six board shapes with complete record equality and 1,740 separate
game assertions per experimental image. Each experimental image also
passes the 110-step VICE plan.

The trial assumes the fixture's stable argument and nonoverlapping
record. Treat it as an opportunity. The production compiler still
emits all four sites. Extending the existing local pointer pass needs
proof that the pointer argument, temporary, and indexed writes remain
disjoint throughout the routine, including loops. A marker by itself
cannot establish that invariant.

### Why retain the dynamic argument

[Oscar64 checks loop loads against colliding stores and calls](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L22495-L22562).
Its [indexed selector](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L77427-L77442)
can choose an absolute indexed instruction when the base is a known
global or absolute address and the offset is a byte. The
[second experiment](optimization/round325-absolute-trial.json)
uses `--absolute` to test that stronger assumption. It keeps the
calculation of Y and substitutes `main_state,y` at each access.
The images shrink by 36 bytes each. The four-column case takes
18,073 cycles in matched and 17,585 in tuned. The usual 1,740
assertions per build and both 110-step VICE plans still pass.

The standard harness always passes the first record. An independent
driver passes a second 254-byte record at `$6000` with every cell
occupied. Both the production compiler and the dynamic preload
return 20 cleared columns and leave zero cells occupied. The absolute
variant returns zero and leaves all 200 cells occupied. It needs
proof of a single object identity across every incoming path.
The linked program forwards the pointer through `readKeys`, then
either `gravity` or `handleKey` and `drop`, then `lockPiece`.
A direct caller check alone cannot establish that proof. Prefer the
dynamic preload first. It retains 5,810 of the potential 6,240 cycles
saved on this input and works with either record. Neither experiment
changes generated code.
