# Testing

## Replaying R318 private argument copies

Use BEFORE at `b8c0eda` and AFTER at R318. Use the pinned assembler
and Peddle sources as for R317. The first command after compilation
checks both calling conventions and rejects damaged images. The
second replays the existing static call suite.

```sh
out=$(mktemp -d)
lib=third_party/peddle
"${CXX:-c++}" -std=c++20 -O2 -I"$lib" -I"$lib/Peddle" \
  tests/perf/static_call_peddle.cpp "$lib"/Peddle/*.cpp -o "$out/check"
python3 -B scripts/verify_argument_copy.py --oracle "$out/check" \
  --before "$BEFORE" --after "$AFTER" --output "$out/words"
python3 -B scripts/verify_static_calls.py --oracle "$out/check" \
  --before "$BEFORE" --after "$AFTER" --output "$out/static"
```

## Replaying R317 countdown and the private argument trial

Use BEFORE at `dbc07ec`, AFTER at R317 and the tools described under
R314. Build the same static call checker as R316 below. Both images
use the high remainder in X so the ordinary static checker applies.

```sh
out=$(mktemp -d)
lib=third_party/peddle
"${CXX:-c++}" -std=c++20 -O2 -I"$lib" -I"$lib/Peddle" \
  tests/perf/static_call_peddle.cpp "$lib"/Peddle/*.cpp -o "$out/check"
python3 -B scripts/verify_static_calls.py --oracle "$out/check" \
  --before "$BEFORE" --after "$AFTER" --output "$out/static"
python3 -B scripts/verify_restoring_step.py --before "$BEFORE" --after "$AFTER" --output "$out/native"
python3 -B scripts/compare_division.py --compiler "$AFTER" --library "$LIBRARY" --output "$out/compare"
python3 -B AgentWorking/optimization/round317-argument-probe.py --compiler "$AFTER" --library "$LIBRARY" --output "$out/trial"
```

## Replaying R316 high remainder and stack checks

Use BEFORE at `2d5052b`, AFTER at R316, and LIBRARY and the
comparison tools as in R314 below. Use the R316 revision for the
separate countdown experiment, which reuses this revision's native
checker. The static verifier's division mode binds the original two
PHA sites and requires the depth decrease on every input.

```sh
out=$(mktemp -d)
lib=third_party/peddle
"${CXX:-c++}" -std=c++20 -O2 -I"$lib" -I"$lib/Peddle" \
  tests/perf/static_call_peddle.cpp "$lib"/Peddle/*.cpp -o "$out/check"
python3 -B scripts/verify_static_calls.py --division-x --oracle "$out/check" \
  --before "$BEFORE" --after "$AFTER" --output "$out/static"
python3 -B scripts/verify_restoring_step.py --before "$BEFORE" --after "$AFTER" --output "$out/native"
python3 -B scripts/compare_division.py --compiler "$AFTER" --library "$LIBRARY" --output "$out/compare"
python3 -B AgentWorking/optimization/round316-count-probe.py --compiler "$AFTER" --library "$LIBRARY" --output "$out/trial"
```

## Replaying R315 division and the word-call trial

Use BEFORE at `0ea15df` and AFTER at R315. The Peddle library and
comparison tool paths follow R314 below. The last command edits
temporary assembly for a separate experiment.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_restoring_step.py --before "$BEFORE" --after "$AFTER" --output "$out/native"
python3 -B scripts/compare_division.py --compiler "$AFTER" --library "$LIBRARY" --output "$out/compare"
python3 -B AgentWorking/optimization/round315-frame-probe.py --compiler "$AFTER" --library "$LIBRARY" --output "$out/trial"
```

## Replaying R314 division and the compiler comparison

Set BEFORE to R313 at `e9708e9`, AFTER to the R314 executable and
LIBRARY to the calibration Peddle library. The cross-compiler run
uses the pinned Oscar64 and Prog8 tools from the sibling
`sidetris-compiler-comparison` directory. Pass `--tools` to override
its location. Set ZEROPAGE_JAVA to a Java 21 executable if necessary.
Run with Python assertions enabled. The final command measures the
separate loop-exit experiment.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_restoring_step.py --before "$BEFORE" --after "$AFTER" --output "$out/native"
python3 -B scripts/compare_division.py --compiler "$AFTER" --library "$LIBRARY" --output "$out/compare"
python3 -B AgentWorking/optimization/round314-exit-probe.py --compiler "$AFTER" --library "$LIBRARY" --output "$out/trial"
```

## Replaying R313 private word shifts

Set BEFORE to the compiler at `14b0526` and AFTER to R313.
The first command checks native code and timing for both ABIs.
The second tests a separate experimental change in the complete
standalone Spreadsheet image at the division entry.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_private_shifts.py --before "$BEFORE" --after "$AFTER" --output "$out/native"
python3 -B AgentWorking/optimization/round313-sheet-probe.py --compiler "$AFTER" --output "$out/sheet"
```

## Replaying R312 fallthrough checks

Set BEFORE to the R311 compiler at `f0bf7fb`, AFTER to the R312
compiler and LIBRARY to the Peddle calibration library. Run from the
repository root with Python assertions enabled. The final command
measures the next shift experiment separately.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_compact_fallthrough.py --before "$BEFORE" --after "$AFTER" --output "$out/native"
python3 -B AgentWorking/optimization/round312-shift-probe.py --compiler "$AFTER" --library "$LIBRARY" --output "$out/shift"
```

## Replaying R311 shared frame links

Set BEFORE to R310 at `853885e` and AFTER to R311.

```sh
out=$(mktemp -d)
lib=third_party/peddle
"${CXX:-c++}" -std=c++20 -O2 -I"$lib" -I"$lib/Peddle" \
  tests/perf/static_call_peddle.cpp "$lib"/Peddle/*.cpp -o "$out/check"
python3 -B scripts/verify_shared_links.py --output "$out/words" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B scripts/verify_static_calls.py --output "$out/static" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
```

The separate [R311 experiment](../AgentWorking/SHARED_LINKS_R311.md)
requires LIBRARY to point to the Peddle calibration library.

```sh
python3 -B scripts/run_parameter_alias_calibration.py --compiler "$AFTER" \
  --output "$out/xor" --library "$LIBRARY"
python3 -B scripts/run_byte_call_calibration.py --compiler "$AFTER" \
  --output "$out/byte" --library "$LIBRARY"
python3 -B AgentWorking/optimization/round311-guard-probe.py \
  --compiler "$AFTER" --library "$LIBRARY" --output "$out/guard" \
  --xor "$out/xor/xor-measurements.json" --byte "$out/byte/byte-measurements.json"
```

## Replaying R310 first-iteration specialization

Set BEFORE to R309 at `e18958d` and AFTER to R310. Set LIBRARY to
the Peddle calibration library for the optional stack experiment.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_recurrence_seed.py --output "$out" \
  --before "$BEFORE" --after "$AFTER"
python3 -B scripts/verify_game_occupancy.py --output "$out"
python3 -B scripts/run_word_context_calibration.py --compiler "$AFTER" \
  --output "$out/words" --library "$LIBRARY"
python3 -B AgentWorking/optimization/round310-link-probe.py \
  "$out/words/measurements.json" "$out/trial" --library "$LIBRARY"
```

The [R310 record](../AgentWorking/RECURRENCE_SEED_R310.md) separates
production game results from the last command's assembly experiment.
The game replay reconstructs both PRGs, checks both sides of moved
stores and runs 18 negative controls against real machine code.

## Replaying R309 recurrence compaction

Set BEFORE to R308 at `24aeb0c` and AFTER to R309.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_recurrence_clone.py --output "$out" \
  --before "$BEFORE" --after "$AFTER"
python3 -B scripts/verify_game_occupancy.py --output "$out"
python3 -B AgentWorking/optimization/round309-seed-probe.py "$out"
```

The [native replay](../AgentWorking/RECURRENCE_CLONE_R309.md)
reconstructs the full PRGs and runs the R306 lockstep checker. The
last command measures separate experimental edits to the emitted
assembly. Only the first two commands check the shipped images.

## Replaying R308 display argument optimization

Use the R307 compiler at `abe67f1` for BEFORE and R308 for AFTER.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_display_arguments.py --output "$out" \
  --before "$BEFORE" --after "$AFTER"
python3 -B scripts/verify_game_occupancy.py --output "$out"
```

The [native results](../AgentWorking/PRIVATE_ARGUMENTS_R308.md)
include the entry and exit register checks, corruption tests and
separate exported predicate controls. The layout inputs require the
exact baseline PRGs. Verify compiler paths and 64tass if binding fails.

## Replaying R307 private Y optimization

Use the R306 compiler at `17f2d8c` for BEFORE and R307 for AFTER.

```sh
out=$(mktemp -d)
lib=third_party/peddle
"${CXX:-c++}" -std=c++20 -O2 -I"$lib" -I"$lib/Peddle" \
  tests/perf/static_call_peddle.cpp "$lib"/Peddle/*.cpp -o "$out/check"
python3 -B scripts/verify_private_y.py --output "$out/words" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B scripts/verify_static_calls.py --private-y --output "$out/static" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B AgentWorking/optimization/round307-scratch-probe.py "$out/game" --compiler "$AFTER"
```

The native replay checks the physical Y and the saved low byte at
bound sites. A divergent Y is allowed only while the instruction
sequence is known to ignore it, or when restoring that low byte.
The game probe is a separate assembly experiment. Compare the
scratch differences and cycles against [R307](../AgentWorking/PRIVATE_Y_R307.md).

## Replaying R306 private placement

Set BEFORE to the R305 compiler at `c1d770b` and AFTER to R306.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_private_placement.py --output "$out" \
  --before "$BEFORE" --after "$AFTER"
python3 -B scripts/verify_game_occupancy.py --output "$out"
python3 -B AgentWorking/optimization/round306-argument-probe.py "$out/args" --compiler "$AFTER"
python3 -B AgentWorking/optimization/round306-step-probe.py "$out"
python3 -B AgentWorking/optimization/round306-word-probe.py "$out/word" \
  --library "$CALIBRATION_PEDDLE" --compiler "$AFTER"
```

The first command reconstructs both images from the R305 layout,
checks 1,545,766 ordinary application pairs across seven domains and
rejects 18 corruptions. It also tests the predicate on separate
temporary sources that explicitly export it. Count those 262,144
pairs separately. The old predicate runs on R305 alone to reconcile
the original kernel totals. Use the occupancy checker on the normal
candidate images. The last three commands measure separate assembly trials. Set
CALIBRATION_PEDDLE to the native library used by the word calibration.
See the [R306 record](../AgentWorking/PRIVATE_PLACEMENT_R306.md).

## Replaying R305 screen page carry

Use R304 at `1323bd5` for BEFORE and R305 for AFTER.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_screen_page.py --output "$out" \
  --before "$BEFORE" --after "$AFTER"
python3 -B scripts/verify_game_occupancy.py --output "$out"
python3 -B AgentWorking/optimization/round305-size-probe.py "$out/size" --compiler "$AFTER"
```

The replay binds both games to the previous image hashes and the
screen-page trial. It checks the loaded mask parameters, screen and
color pre-write reads, display writes, page carry, exit registers and
real calls. The seven domains include the original binary and decimal
cell grid. Each binary cell must save exactly 40 cycles. The last
command prices a separate experiment removing an unused routine.

## Replaying R304 private word writes

Use the R303 compiler at `7c51730` for BEFORE and R304 for AFTER.

```sh
out=$(mktemp -d)
lib=third_party/peddle
"${CXX:-c++}" -std=c++20 -O2 -I"$lib" -I"$lib/Peddle" \
  tests/perf/static_call_peddle.cpp "$lib"/Peddle/*.cpp -o "$out/check"
python3 -B scripts/verify_private_writes.py --output "$out/words" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B scripts/verify_static_calls.py --private-writes --output "$out/static" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B AgentWorking/optimization/round304-display-probe.py "$out/game" --compiler "$AFTER"
```

Each of the four word profiles covers 224 original cases, 69,760
supplemental cases and 1,152 decimal callers. The checker identifies
each omitted pair by PC and payload, tracks later scratch reuse and
checks the indexed store dummy read. It verifies retained calls,
parameters, links, stack bounds and final state. The last command
prices a separate assembly trial on both games.

## Replaying R303 expression stack

Set BEFORE to the R302 compiler at `3f8ba97` and AFTER to R303.

```sh
out=$(mktemp -d)
lib=third_party/peddle
"${CXX:-c++}" -std=c++20 -O2 -I"$lib" -I"$lib/Peddle" \
  tests/perf/static_call_peddle.cpp "$lib"/Peddle/*.cpp -o "$out/check"
python3 -B scripts/verify_expression_stack.py --output "$out/expressions" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B scripts/verify_static_calls.py --expression-static --output "$out/static" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B AgentWorking/optimization/round303-word-writes-probe.py "$out/probe" \
  --compiler "$AFTER" --library "$CALIBRATION_LIBRARY"
```

The expression replay checks both ABIs, all 65,536 seeds at count one,
the count sweep, status and SP combinations and 1,152 decimal callers
per ABI. It checks the old temporary writes separately, compares CPU
and live stack state at the first LDX and restoring TAX, and checks
each scratch write against its actual frame. The expected cycle saving
is 60 times count for static and 66 times count for stack. The last
command prices a separate experimental change to private writes.

## Replaying R302 word loops

Use the R301 compiler at `17bd816` for BEFORE and R302 for AFTER.

```sh
out=$(mktemp -d)
lib=third_party/peddle
"${CXX:-c++}" -std=c++20 -O2 -I"$lib" -I"$lib/Peddle" \
  tests/perf/static_call_peddle.cpp "$lib"/Peddle/*.cpp -o "$out/check"
python3 -B scripts/verify_word_loops.py --output "$out/loops" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B scripts/verify_static_calls.py --output "$out/static" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B AgentWorking/optimization/round302-expression-probe.py "$out/probe" \
  --compiler "$AFTER" --library "$CALIBRATION_LIBRARY"
```

The first replay checks both word pairs and static XOR. It binds each
removed load by PC, checks X and the iteration count at body and exit,
and compares typed calls, return state, stack, frames and I/O. Binary
cases use a source oracle. Decimal cases require identical behavior to
BEFORE. The final command runs separate assembly experiments.

## Replaying R301 indexed frames

Set BEFORE to R300 at `8d306f6` and AFTER to R301. The last command
runs a separate assembly experiment against AFTER.

```sh
out=$(mktemp -d)
lib=third_party/peddle
"${CXX:-c++}" -std=c++20 -O2 -I"$lib" -I"$lib/Peddle" \
  tests/perf/static_call_peddle.cpp "$lib"/Peddle/*.cpp -o "$out/check"
python3 -B scripts/verify_static_calls.py --indexed-frames --output "$out/word" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B scripts/verify_static_calls.py --output "$out/static" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B AgentWorking/optimization/round301-loop-order-probe.py "$out/probe" \
  --compiler "$AFTER" --library "$CALIBRATION_LIBRARY"
```

The two stack workloads reuse the R300 binary and decimal grids. Each
leaf access must reach the expected slot at its actual incoming FP.
The old sum and expression helpers read 8 and 20 pointer bytes per
call, respectively. The new helpers read 1 and 2. Both sides retain
the full frame read and write journal. The replay checks the exact
cycle saving per iteration, 33 for sum and 84 for expression, and
rejects 20 corrupted images. The R300 replay keeps its separate
baseline reload checks.

## Replaying R300 word returns

Set BEFORE to the R299 compiler at `3b69dc0` and AFTER to R300.
Use the calibration library for the separate assembly experiment.

```sh
out=$(mktemp -d)
lib=third_party/peddle
"${CXX:-c++}" -std=c++20 -O2 -I"$lib" -I"$lib/Peddle" \
  tests/perf/static_call_peddle.cpp "$lib"/Peddle/*.cpp -o "$out/check"
python3 -B scripts/verify_static_calls.py --word-returns --output "$out/word" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B scripts/verify_static_calls.py --output "$out/static" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B AgentWorking/optimization/round300-index-probe.py "$out/index" \
  --compiler "$AFTER" --library "$CALIBRATION_LIBRARY"
```

The word replay checks 71,136 pairs per workload. Each has 224 original
cases, 65,536 seeds at count one, 16 seeds at every byte count, 128
status and hardware stack variations and 1,152 decimal-mode cases.
Decimal mode uses R299 output and CPU behavior as the reference. The
binary cases also check the independent formula. The expected cycle
saving is exactly 14 times the input count. The replay binds three old
reloads and rejects 11 intentional faults. Use the older `--word-stack`
mode for historical pairs without this particular rewrite.

## Replaying R299 loop-carried registers

Use R298 at `3b73682` as BEFORE and R299 as AFTER. The last command
uses the calibration library for a separate word-call experiment.

```sh
out=$(mktemp -d)
lib=third_party/peddle
"${CXX:-c++}" -std=c++20 -O2 -I"$lib" -I"$lib/Peddle" \
  tests/perf/static_call_peddle.cpp "$lib"/Peddle/*.cpp -o "$out/check"
python3 -B scripts/verify_loop_carry.py --output "$out/carry" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B scripts/verify_static_calls.py --output "$out/static" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B scripts/verify_static_calls.py --output "$out/word" --word-stack \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B AgentWorking/optimization/round299-word-probe.py "$out/probe" \
  --compiler "$AFTER" --library "$CALIBRATION_LIBRARY"
```

The first script checks 355,173 paired Peddle runs across four branch
variants and nested stack. It compares A and X with the backing bytes
at every loop test, checks full CPU state after CMP and at calls and
returns, and compares ordered frame writes by logical byte. Static
and stack branch variants must save exactly eight cycles per test,
less four for the stack path's initial load. Decimal cases use the old
trace and terminating input counts. The other two checkers cover
the eight static profiles and both word stack profiles.

## Replaying R298 stack entries

Use R297 at `a92593f` as BEFORE and R298 as AFTER. The final command
uses the real-call calibration Peddle library for a separate experiment.

```sh
out=$(mktemp -d)
lib=third_party/peddle
"${CXX:-c++}" -std=c++20 -O2 -I"$lib" -I"$lib/Peddle" \
  tests/perf/static_call_peddle.cpp "$lib"/Peddle/*.cpp -o "$out/check"
python3 -B scripts/verify_stack_entries.py --output "$out/entries" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B scripts/verify_static_calls.py --output "$out/static" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B scripts/verify_static_calls.py --output "$out/word" --word-stack \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B AgentWorking/optimization/round298-loop-probe.py "$out/loop" \
  --compiler "$AFTER" --library "$CALIBRATION_LIBRARY"
```

The entry checker compares 142,050 Peddle executions per compiler.
It checks every physical argument, pointer and return, incoming A and
NZ, high X for the widened input, and the exact reduction in cycles
per dynamic call. It excludes just the matching old entry read from
the bus comparison. Binary results use an independent formula. D-set
cases compare against the older CPU trace and use counts through
`$99` for the decimal byte counter. This leaves the language ABI unchanged.

## Replaying R297 runtime placement

Use R296 at `f410fad` as BEFORE and R297 as AFTER.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_display_slots.py --output "$out" --before "$BEFORE" --after "$AFTER"
python3 -B scripts/verify_game_occupancy.py --output "$out"
python3 -B AgentWorking/optimization/round297-entry-probe.py "$out/probe" --compiler "$AFTER" --library "$CALIBRATION_LIBRARY"
```

The first command checks 1,807,910 Peddle pairs, all relocated
storage, return words at GETIN and 16 adverse images. The last
command measures a separate stack assembly experiment using the
Peddle library from the real-call calibration. Its results are
excluded from compiler gains.

## Replaying R296 display calls

Use R295 at `7ab46b0` as BEFORE and R296 as AFTER.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_display_calls.py --output "$out" --before "$BEFORE" --after "$AFTER"
python3 -B scripts/verify_game_occupancy.py --output "$out"
python3 -B AgentWorking/optimization/round296-layout-probe.py "$out/probe" --compiler "$AFTER"
```

The first command checks the exact R295 and R296 images, all native
joins, 16 negative controls and 1,807,910 Peddle pairs. The occupancy
check is independent. The last command measures a separate assembly
experiment and is excluded from compiler comparisons.

## Replaying R295 mask narrowing

Use the R294 compiler at `b1e7376` as BEFORE and R295 as AFTER.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_mask_shift.py --output "$out" \
  --before "$BEFORE" --after "$AFTER"
python3 -B scripts/verify_game_occupancy.py --output "$out"
python3 -B AgentWorking/optimization/round295-call-probe.py \
  "$out/probe" --compiler "$AFTER"
```

The first check covers 1,807,910 Peddle pairs including the prefix
and render grids. Each binary cell must save exactly 45 cycles.
The final command is a separate assembly experiment for later work.

## Replaying R294 nested stack forwarding

Use the R293 compiler at `a38bba8` as BEFORE and R294 as AFTER.

```sh
out=$(mktemp -d)
lib=third_party/peddle
"${CXX:-c++}" -std=c++20 -O2 -I"$lib" -I"$lib/Peddle" \
  tests/perf/static_call_peddle.cpp "$lib"/Peddle/*.cpp -o "$out/check"
python3 -B scripts/verify_nested_forward.py --output "$out/nested" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B scripts/verify_static_calls.py --output "$out/static" \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
python3 -B scripts/verify_static_calls.py --output "$out/word" --word-stack \
  --before "$BEFORE" --after "$AFTER" --oracle "$out/check"
```

The nested checker expects 225 original inputs, 69,632 additional
binary cases, 1,152 decimal cases and eight rejected corruptions.
The other commands guard the shared Peddle checker and both ABIs.

## Replaying R293 display layout

Set BEFORE to the R292 compiler at `5565bdf` and AFTER to R293.
Use the pinned assembler, Peddle and unedited game sources.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_display_layout.py --output "$out" \
  --before "$BEFORE" --after "$AFTER"
python3 -B scripts/verify_game_occupancy.py --output "$out"
```

The first check binds moved instructions and data to their original
owners and verifies actual return addresses on the hardware stack.
Expect 1,807,910 paired executions across the core, display and prefix
grids, 16 rejected corruptions and zero slower cases. The occupancy
check uses both generated images and a separate oracle.

## Replaying R292 loop publication

Build BEFORE at R291 (`25ca790`) and AFTER at R292. Use the pinned
assembler and unchanged game sources. The two compact R291 layout
files record contiguous instruction widths by function followed by
RAM objects, function entries, formals and source checkpoints.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_rotate_publication.py --output "$out" \
  --before "$BEFORE" --after "$AFTER"
python3 -B scripts/verify_game_occupancy.py --output "$out"
python3 -B AgentWorking/optimization/round292-stack-profile.py \
  "$out/stack" --compiler "$AFTER"
python3 -B AgentWorking/optimization/round292-layout-probe.py \
  "$out/layout" --compiler "$AFTER"
```

The native proof must reproduce all R291 input counts and cycle
baselines, 252 cycles saved per binary cell, zero regressions and
16 rejected corruptions. Occupancy uses a separate executable.
The final command is an assembly experiment. Its smaller PRGs
are excluded from [R292 results](../AgentWorking/ROTATE_PUBLICATION_R292.md).

## Replaying R287 binary loop rotation

Use the R286 compiler at 4bd8d79 for BEFORE and the R287 build for
AFTER. Use unchanged game sources and the pinned assembler.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_rotated_loop.py --output "$out" \
  --before "$BEFORE" --after "$AFTER"
```

Expect 32,768 seed cases per game in source-binding-proof.json,
44 rejected corruptions in adverse/proof.json and 1,656,358
application comparisons in native-proof.json. The [R287 report](../AgentWorking/ROTATED_LOOP_R287.md)
explains the mask, ordered memory accesses and expected timing.

## Replaying R286 stride index forwarding

Use the R285 compiler at `0dd751e` for BEFORE and the R286 build for
AFTER. Run with the pinned assembler and unchanged game sources.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_stride_index.py --output "$out" \
  --before "$BEFORE" --after "$AFTER"
```

Expect 73,728 isolated cases per game in source-binding-proof.json,
26 rejected corruptions in adverse/proof.json and 1,656,358 application
pairs in native-proof.json. See [R286](../AgentWorking/STRIDE_INDEX_R286.md)
for the binary and decimal checks and cumulative timings.

## Replaying R285 startup placement

Set `BEFORE` to the compiler from R284 at `58266f4` and `AFTER` to the
R285 build. Use the pinned assembler and unchanged sources.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_startup_placement.py --output "$out" \
  --before "$BEFORE" --after "$AFTER"
```

Expect 16,384 initializer cases and 22 relocated operands per game in
`source-binding-proof.json`, 36 rejected corruptions in `adverse/proof.json`
and 1,656,358 application pairs in `native-proof.json`. The
[round notes](../AgentWorking/STARTUP_PLACEMENT_R285.md) cover the
address checks, timings and memory layout.

## Replaying the R284 selector register change

Use the R283 compiler at `076d391` for `BEFORE` and the R284 build for
`AFTER`. Keep the unchanged application sources and pinned assembler.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_selector_register.py --output "$out" \
  --before "$BEFORE" --after "$AFTER"
```

Expect 32,768 extra cases per game in `source-binding-proof.json`,
28 rejected corruptions in `adverse/proof.json` and 1,656,358 pairs
in `native-proof.json`. See [R284](../AgentWorking/SELECTOR_REGISTER_R284.md)
for the register comparison and timing domains.

## Replaying the R283 carry guard

Set `BEFORE` to the R282 compiler from `b08e991` and `AFTER` to the R283
compiler. Use the pinned assembler and unchanged game sources.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_carry_guard.py --output "$out" \
  --before "$BEFORE" --after "$AFTER"
```

Expect 73,728 carry-clear cases per application, 18 rejected corruptions
and 1,656,358 full application pairs. Check `source-binding-proof.json`,
`adverse/proof.json` and `native-proof.json` under the output directory.
The [round notes](../AgentWorking/CARRY_GUARD_R283.md) explain the
decimal fallback, seed carry lifetime and page checks.

## Replaying the R282 loop capture differential

Set `BEFORE` to the R281 compiler from `5080a51` and `AFTER` to the R282
compiler. Use the pinned assembler and unchanged game sources.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_capture_forwarding.py --output "$out" \
  --before "$BEFORE" --after "$AFTER"
```

The runner checks both PRGs against the R281 experiment, then compares
all 16,384 combinations of captured byte and status per application.
Expect 16 rejected corruptions and 1,656,358 application pairs. Inspect
`source-binding-proof.json`, `adverse/proof.json` and `native-proof.json`
under the output directory.

## Replaying the R281 binary word update

Set `BEFORE` to the R280 compiler from `c5eedcc` and `AFTER` to the R281
compiler. Use the same pinned assembler and original game sources.
The runner builds the comparison engine using the R279 application
harness and checks the instruction changes against the recorded R280
images before any differential timing.

```sh
out=$(mktemp -d)
python3 -B scripts/verify_binary_stride.py --output "$out" \
  --before "$BEFORE" --after "$AFTER"
```

Expect 2,097,152 binary flag and word combinations per application,
14 rejected corruptions and 1,656,358 application pairs. Inspect the
results in `source-binding-proof.json`, `adverse/proof.json` and
`native-proof.json`.

## Replaying the R280 table placement differential

Run from the repository root with `BEFORE` pointing to the R279 compiler
from `54beba8` and `AFTER` pointing to the R280 compiler. Use the pinned
64tass. The runner checks the recorded application sources and prior PRGs,
reconstructs both output images and runs the Peddle comparisons. The
test intentionally rejects unrelated changes to the instruction stream.

```sh
out=$(mktemp -d)
c++ -std=c++20 -O2 -Ithird_party/peddle -Ithird_party/peddle/Peddle \
  AgentWorking/optimization/round279-native.cpp \
  third_party/peddle/Peddle/*.cpp -o "$out/check"
python3 -B scripts/verify_constant_placement.py --output "$out/results" \
  --oracle "$out/check" --before "$BEFORE" --after "$AFTER"
```

The expected results are 20 rejected corruptions and 1,656,358 matched
pairs. Inspect `adverse/proof.json`, `source-binding-proof.json` and
`native-proof.json` in the results directory.

## Native byte values

`zig build native-values-test` independently checks the compiler's compact
native byte-value facts against Peddle. The generated grids cover logical
operands, shifts, register/memory wrapping counters and real comparison/branch
edges across all 256 CPU status states per input. The generator imports the
production analysis module. Artifacts are written under
`build/native-byte-values/`; this target runs independently of VICE.

The test suite separates compiler behavior, generated 6502 behavior, assembler integration, and full C64 integration. Most language work can be checked without launching VICE.

## Test commands

| Command | Purpose | Required tools |
| --- | --- | --- |
| `zig build test` | Unit tests for the compiler and host emulator runner | Zig |
| `zig build e2e` | Assemble the small demos and verify their artifacts, including D64 images | Zig, 64tass, Bash, Perl, `c1541` |
| `zig build asm-test` | Run the same small-demo gate as `e2e` | Zig, 64tass, Bash, Perl, `c1541` |
| `zig build emu-test` | Compile fixtures and run PRGs in the Peddle-backed host runner | Zig, 64tass |
| `zig build section-marker-test` | Verify ownership markers and `.zpmap.json` without changing PRG bytes | Zig, 64tass, Bash |
| `zig build size-report` | Build PRGs and write size reports under `build/size-report/` | `e2e` tools, Python 3, BSD `stat` |
| `zig build vice-test` | Run optional headless C64/REU integration plans | `e2e` tools, `x64sc`, .NET SDK, VICE task harness |

Run `zig build test`, `zig build emu-test`, and `zig build e2e` for a normal language or backend change. Add the focused section, size, or VICE gate when the change affects that contract.

If 64tass is installed outside `../zeropage-tooling/bin/`, set `ZEROPAGE_64TASS` to its absolute path for `section-marker-test`. The section-marker script invokes the assembler directly.

## Fixture layout

```text
tests/fixtures/emu/
  lang/pass/          pure language behavior
  lang/fail_compile/  expected compiler diagnostics
  lang/fail_runtime/  expected target-side assertion failures
  smoke/              screen, KERNAL, keyboard, MMIO, and REU behavior
  modules/            separately compiled module payloads
```

Pure language fixtures use `@import("test6502")` and belong under `lang/`. Keep C64 I/O out of them so failures identify language or code-generation problems. Use `smoke/` for visible hardware behavior. Larger parity sweeps should live in a named subdirectory rather than a new catch-all file.

Compile-negative fixtures include a matching directive:

```zig
// zeropage-emu-error: expected diagnostic text
```

## Host 6502/6510 runner

`emu-test` assembles each fixture, loads the PRG into a Peddle-backed 6510 runner, and starts at `main` or the generated `$080d` entry point. It stops at the generated test exit or an explicit `test6502` pass/fail hook.

The runner observes target memory, labels, test snapshots, KERNAL output, and a simulated 16 MB REU. It models the KERNAL calls used by the project: `CHROUT`, `GETIN`, `SETNAM`, `SETLFS`, and `LOAD`.

Leading comments can configure a case:

```text
zeropage-emu-start: program_entry
zeropage-emu-disk: enemyrt
zeropage-emu-module: filename=enemyrt source=tests/fixtures/emu/modules/enemy_runtime.zp64
zeropage-emu-memory: $c000=$4c
zeropage-emu-label-memory: zeropage_module_registry_loaded=$01
zeropage-emu-reu: $030000=$4c
```

`zeropage-emu-module` compiles a separate source into a module disk payload and supplies its sidecars to the consuming build. This proves the real packaging and relocation path without target-side metadata parsing.

## Demo and application gates

`scripts/verify_small_demos.sh` compiles the numbered examples under `examples/small/`, validates their expected artifacts, and checks the PRG load address. It uses `c1541` to package and inspect module-loading D64s even without launching `x64sc`. If needed, set `ZEROPAGE_C1541` to the executable's absolute path.

`scripts/verify_sampleapps.sh` compiles application-sized examples separately. Use `--skip-build` when `zp64c` is already built, and `--vice` to run their UI plans.

Examples demonstrate features, but assertions belong in unit or emulated fixtures as well. A new supported construct should normally have:

- a successful compiler or emulator case;
- a rejection case for unsupported or invalid forms;
- a C64 smoke case only when hardware-visible behavior matters;
- documentation in the language, API, ABI, or memory reference it changes.

## Optional VICE tests

VICE tests exercise generated programs in `x64sc`, including real screen output, keyboard input, KERNAL disk loading, banking, and a 16 MB REU. They are intentionally environment-gated because the UI task harness is maintained outside this repository.

Configure tools with:

```sh
export ZEROPAGE_VICE_X64SC=/path/to/x64sc
export ZEROPAGE_C1541=/path/to/c1541
# Optional: prepare a source harness outside the default sibling location.
python3 scripts/prepare_vice_harness.py --source /path/to/ViceTasks.Binary.csproj
export ZEROPAGE_VICE_TASKS="$PWD/build/vice-harness/ViceTasks.Binary/ViceTasks.Binary.csproj"
zig build vice-test
```

The repository includes generated-plan code and verification scripts. It does not include VICE, .NET, the external task harness, ROM images, or disk images.

With the default sibling harness, `zig build vice-test` prepares an isolated,
pinned bridge with the established macOS monitor-readiness fix. The original
bridge can misreport an available monitor as unreachable because it relies on
TCP-listener enumeration. A monitor timeout alone is not evidence of an emulator
crash. See [test dependencies](dependencies.md#optional-and-test-only-tools).
An explicit `ZEROPAGE_VICE_TASKS` overrides that prepared project; the example
above prepares the platform fix before selecting the override. Border-only
plans use bounded retries on the actual expected MMIO value, allowing autostart
to complete without relying on a fixed delay or injected keypress.

Image and region behavior has fast Peddle coverage in `tests/fixtures/emu/lang/pass/abi/`: custom raw image entry, direct placement, startup copy under KERNAL ROM, and named arena/DLL/REU-cache integration. Matching compile-fail fixtures cover invalid image limits and entry points, overlapping or wrong-space regions, invalid bank modes and reservations, unknown placement sections, unsafe resident reads of banked constants, invalid pools and far materialization targets, and invalid DLL declarations and loader policies.

Small demos `95_memory_regions_placement.zp64` and `96_memory_regions_dll.zp64` are the UI automation proofs. Their VICE plans assert screen completion, direct-placement and arena bytes, processor-port restoration, the active DLL window, and an REU dump.

## Backend changes

For a behavior-preserving refactor, save hashes of the generated PRGs before editing and require byte-for-byte equality afterward. Assembly and label snapshots are useful for diagnosis, but PRG bytes are the gate.

For an optimization, behavior is the stronger proof. Save a pre-change size table, run the normal behavior suites, then compare `zig build size-report` with `ZEROPAGE_SIZE_BASELINE=/path/to/prg-sizes.tsv`. Document intentional growth instead of hiding it.

## Optimization measurements

Use Peddle for the fast inner loop. Select related fixtures with comma-separated
path substrings, for example:

```sh
ZEROPAGE_EMU_FILTER='tictactoe_core,optimization_' zig build emu-test
```

An empty selection fails. Targeted runs print a distinct `targeted-peddle`
completion line and cannot be mistaken for a full-corpus snapshot. Run broader
host and VICE gates after substantial optimization batches, following the user's
requested cadence. Record deferred gates and the last green VICE checkpoint.

`zig build emu-test` emits tab-separated `host-metrics` rows after each successful
case: source, PRG path, PRG file bytes (including the two-byte load header),
stepped CPU cycles, stepped instructions, and intercepted call count. Peddle's
host advances its clock once per microcycle, including idle and page-crossing
cycles. Counters begin after reset/setup and end when the fixture completes.

KERNAL and test hooks are intercepted without executing their `JSR`, callee,
or `RTS`; their costs are excluded. This is useful for comparisons of pure
language fixtures with identical inputs and hooks. It is not whole-C64 timing:
VIC stalls, real CIA/ROM/drive behavior, and REU transfer timing are not modeled.
Smoke-case counters are observations only. Use VICE for hardware-facing proof
and separately designed timing plans for wall-clock or raster/frame claims.

Use immutable snapshots for each pass (choose a new round name each time):

```sh
zig build emu-test > build/round-before.log 2> build/round-before.err
python3 scripts/optimization_report.py snapshot --label before \
  --emu-log build/round-before.log --output build/round-before.jsonl
# Apply the optimization, then repeat the behavior suites.
zig build emu-test > build/round-after.log 2> build/round-after.err
python3 scripts/optimization_report.py snapshot --label after \
  --emu-log build/round-after.log --output build/round-after.jsonl
python3 scripts/optimization_report.py compare \
  build/round-before.jsonl build/round-after.jsonl --output build/round-comparison.md
zig build optimization-report-test
```

Snapshots require a completed host suite and fresh artifacts whose byte sizes
match the log. They save source/import and binary SHA-256 values plus compiler
hashes. `--extra source.zp64=output.prg` adds a freshly compiled size-only sample;
compile that artifact with the corresponding before/after compiler first.
Counters are absent for size-only samples. The report compares common inputs,
rejects source/import or interceptor-count changes, and lists added/missing
artifacts separately. It refuses to overwrite prior snapshots/reports. Back up
the pre-change compiler and assembly under `build/opt-baseline/` when deeper
binary diagnosis may be needed.

### Calling convention benchmarks

The `optimization_reference/abi_calls/` fixtures pair the same scalar workload
and expected checksum with static parameters and software-stack parameters.
Both variants keep the harness and driver static. The nested benchmark
also exercises a stack-to-stack call while the caller has live local values.
The full host suite includes all six variants, and optimization comparisons
print both conventions for each workload even when a compiler round leaves
their measurements unchanged.
The standalone size report also shows the static and stack PRG sizes side by
side, with separate deltas when the selected size baseline contains those
artifacts. Full and targeted measurement snapshots require every variant.

For a fast, standalone before/after comparison, collect each run with
`ZEROPAGE_EMU_FILTER=optimization_reference/abi_calls/ zig build emu-test` and
pass `--abi-only` to the snapshot command above. Set
`ZEROPAGE_TEST_COMPILER` to the pinned compiler for the baseline. Save the
first snapshot before running the second compiler because the runner writes
to the same artifact paths. Use separate log and snapshot paths. The targeted
snapshot requires the complete matched suite.

The fixture metadata enables stack measurement. `host-stack-metrics` records
the source, peak 6502 hardware-stack depth, highest byte written in the
software-stack region, and the region's reserved size. The write extent can
be smaller than the space reserved by live frames. The static-frame column
sums the assembler map's resident static-frame sections, already included in
the PRG size. The software-stack reservation is additional RAM. The stack
variants also use two zero-page pointer pairs for their stack and frame
pointers. The comparisons use the same Peddle timing model as the full suite.

Save durable round data and interpretation in `AgentWorking/optimization/` and
`AgentWorking/OPTIMIZATION_FINDINGS.md`. Retain both favorable and unfavorable
rows. Source-import hashing follows local `.zp64` imports; built-in compiler
changes are identified by the compiler hash. Source-level size reports do not
measure total resident RAM, BSS, zero-page usage, or stack capacity.

For an optimization baseline, set
`ZEROPAGE_TEST_COMPILER=/absolute/path/to/saved/zp64c` during `zig build emu-test`.
Both passing and negative fixtures then use that exact saved compiler even if
the build installs a newer `zig-out/bin/zp64c`. Pass the same executable to the
snapshot tool's `--compiler` option. Omit the override for after measurements.

Capture metrics from a dedicated `emu-test` stream. When recording a parallel
build log, pipe through `tee` and enable shell `pipefail`; direct multi-process
redirection can leave incomplete metric data. The snapshot tool checks that
metric rows equal the reported language-pass plus smoke counts, even when a
completion footer is present. A partial corpus must not become a size/performance
claim merely because missing rows were excluded from a comparison.

For runtime page-layout changes, `scripts/verify_runtime_loop_pages.py` assembles
the actual clear-screen and multiplication bodies at every low-byte origin and
executes all 512 cases through the Peddle C ABI. It checks results, filler skips,
branch pages, cycle counts, and bounded padding. On macOS, build its shared shim
with an available C++ compiler, then run:

```sh
c++ -dynamiclib -std=c++20 -O2 -Ithird_party/peddle -Ithird_party/peddle/Peddle \
  third_party/peddle/zeropage_peddle.cpp third_party/peddle/Peddle/Peddle.cpp \
  third_party/peddle/Peddle/PeddleDebugger.cpp \
  third_party/peddle/Peddle/PeddleDisassembler.cpp third_party/peddle/Peddle/StrWriter.cpp \
  -o build/peddle-loops.dylib
python3 -B scripts/verify_runtime_loop_pages.py --library build/peddle-loops.dylib
```

Assembler resolution uses `--assembler`, `ZEROPAGE_64TASS`, sibling tooling,
then `PATH`. Outputs remain under `build/runtime-loop-pages/` by default.

Use the same shared shim for exhaustive runtime multiplication verification:

```sh
python3 -B scripts/verify_runtime_products.py --library build/peddle-loops.dylib
```

This assembles the real helper and checks all 65,536 byte operand pairs, 256 word
boundary pairs, and 4,096 deterministic word pairs against host integer products.
It varies incoming carry and checks A/X, result and consumed scratch slots, Y,
hardware stack pointer, instruction counts, and CPU cycles excluding final RTS.
`--runtime`, `--base-cycles`, and `--base-instructions` permit testing a saved
pre-pass runtime with its original timing contract. Normal source fixtures also
check literal host-calculated expected products through the full compiler path.

`scripts/verify_pointer_reuse.py` uses the same shared shim to compare PRGs from
saved/current compilers for `optimization_pointer_base_reuse.zp64` and
`optimization_pointer_alias_barriers.zp64`. Compile each fixture with each
compiler, retaining its `.labels` file, then run:

```sh
python3 -B scripts/verify_pointer_reuse.py --library build/peddle-loops.dylib \
  --before-read build/before-read.prg --after-read build/after-read.prg \
  --before-alias build/before-alias.prg --after-alias build/after-alias.prg \
  --output build/pointer-equivalence.json
```

The 6,656 paired cases cover every pointer low byte, word page crossings,
all four-by-four byte index pairs, calls, branches, volatile accesses, and
assembly clobbers. Native-only cases also make an indirect store overwrite the
pointer parameter slot itself; this does not extend source address-of syntax.
Checks compare host-calculated results, A/X/Y/P/SP, record writes, and final
pointer scratch. CPU counts exclude the final top-level RTS. These focused
equivalence tests supplement the normal host suite and configured VICE gates.

For value/stack cleanup, compile `optimization_value_cleanup.zp64` and
`optimization_stack_cleanup.zp64` with saved/current compilers, then use:

```sh
python3 -B scripts/verify_value_cleanup.py --library build/peddle-loops.dylib \
  --before build/before-values.prg --after build/after-values.prg \
  --before-stack build/before-stack.prg --after-stack build/after-stack.prg \
  --output build/value-equivalence.json
```

The 262,144 paired cases cover all byte values with 64 input-flag combinations
and every 16-bit value in both word probes. Checks compare A/X/Y/P/SP, complete
function-frame RAM, host expected results where applicable, and pointer scratch.
Private frame addresses are compared by owner/byte offset because code shrinkage
can relocate them; fixed RAM/IO addresses remain literal. The earlier pointer
verifier uses the same address-identity rule. Two CPU reads of the modeled CIA
timer must still produce separate values. Half the value cases set decimal mode
to challenge flag handling; this compares NMOS behavior and does not add a source
decimal-arithmetic guarantee. Dead hardware-stack bytes are excluded under the
existing private-stack ABI; the live SP is checked exactly.


For loop-invariant bases and direct ALU operands, compile the matching
`optimization_loop_invariants.zp64` or `optimization_direct_operands.zp64`
fixture with saved/current compilers, then run:

```sh
python3 -B scripts/verify_loop_invariants.py --library build/peddle-loops.dylib \
  --before build/before-loops.prg --after build/after-loops.prg \
  --output build/loop-equivalence.json
python3 -B scripts/verify_direct_operands.py --library build/peddle-loops.dylib \
  --before build/before-direct.prg --after build/after-direct.prg \
  --output build/direct-equivalence.json
```

The loop matrix has 26,624 paired cases across all pointer low bytes, with
nested/zero-trip loops, early returns, scalar callees, aliasing stores, source
reassignment, and volatile callees. The ALU matrix has 728,064 paired cases,
including all byte pairs for each of five operators and all word values against
a permuted RHS. Both compare A/X/Y/P/SP, current function frame RAM, visible RAM,
and pointer-scratch identity, plus binary-mode host result oracles. Decimal
cases compare actual NMOS execution rather than assume binary arithmetic.

Rebuild the shared library after changing the C wrapper. Its bounded native
`run_until_rts` entry point accelerates these matrices using exactly the same
microcycle stepper; nested calls execute normally and the final top-level RTS
is excluded. BRK/budget stops fail the matrix. A unit test compares registers
and exact cycle/instruction counts with ordinary stepping. Python retains a
stepping fallback for older shared libraries. This entry point does not replace
the normal hook-aware fixture runner.


For bounded capture ranges and shifts, compile the corresponding
`optimization_loop_ranges.zp64` and `optimization_shifts.zp64` with the pinned
before/current compilers, then use:

```sh
python3 -B scripts/verify_loop_ranges.py --library build/peddle-loops.dylib \
  --before build/before-ranges.prg --after build/after-ranges.prg \
  --output build/range-equivalence.json
python3 -B scripts/verify_shifts.py --library build/peddle-loops.dylib \
  --before build/before-shifts.prg --after build/after-shifts.prg \
  --output build/shift-equivalence.json
```

The 647,680 range pairs seed complete current frames, exercise all word seeds
in eight functions, and test direct/callee aliases to both capture bytes. Only
private-pointer argument address bytes are normalized, with the pointed-to
identity and all other frame bytes checked. The 2,807,808 shift pairs include
all word inputs at every legal literal count, byte/count/flag cross products,
all runtime byte counts, nested shifts, all assignment forms, operand effects,
and volatile word reads even at count zero. Both compare complete A/X/Y/P/SP,
visible RAM, pointer scratch identity, and binary host oracles. CPU decimal
cases compare actual execution without adding a source decimal-mode guarantee.

For constant-result switches, `scripts/verify_switch_results.py` accepts normal
before/after PRGs, supplementary `--before-large`/`--after-large` PRGs, the Peddle
`--library`, and an `--output` JSON path. It checks 623,616 paired calls, including
311,808 decimal cases: every word selector, all byte/64-flag combinations,
biased/holey/full tables, raw signed keys, casts/enums/bools/chars, direct ranges,
known/uniform outputs, payload fallback, selector effects, and volatile read width.
A second CIA read independently proves an otherwise discarded selector still ran.
The proof compares A/X/SP, I/D/V, complete current frames, visible RAM and pointer
identity. It explicitly counts changes in caller-clobbered Y/C/N/Z rather than
claiming those accidental outputs are preserved. Source callers also consume the
results under normal assertion tests. The supplementary large probes use the
same pinned 64tass `-B` on both sides; their metrics are excluded from the normal
corpus because the previous CLI did not relax those large legacy branches.

`scripts/verify_index_register.py --before BEFORE.prg --after AFTER.prg
--library PEDDLE.dylib --output REPORT.json` checks 131,072 index-reuse pairs,
including 65,536 decimal cases. It compares exact A/X/Y/P/SP, current frames,
visible RAM, canonical pointer scratch and independent binary results over
all byte inputs/64 flag combinations. Cases include alternative indexes,
mutation, control flow, calls, pointer stores aliasing the cached index and two
real CIA reads. Only explicitly seeded private-frame pointer argument bytes
are normalized after checking the target owner/field identity.

Oscar64-inspired source workloads live under
`tests/fixtures/emu/lang/pass/optimization_reference/`. The adjacent `zero_page_`
variants declare application-owned policy and retain the same algorithm. Pure
fixtures use current supported expressions, loops and pointers; no C extensions
are accepted. `scripts/verify_oscar64_workloads.py --prg-dir DIR --library LIB
--output REPORT.json` checks nine precompiled PRGs, independent results/RAM and
6,809 direct kernel cases, separately from hook-aware fixture execution.

`scripts/verify_zero_page_lifecycle.py --prg-dir DIR --library LIB --compiler BIN
--output REPORT.json` executes the ten `tests/fixtures/optimization/zero_page_lifecycle_*`
PRGs through actual entry/normal return. It seeds all ZP and checks reservations,
BASIC/KERNAL protection, moved-cell initialization, pointer/string aliases,
fragmented capacity, strict stack pointers, startup copies, restore=false,
current main-return registers/physical flags and live caller-stack bytes. Its
60 entry cases and448 helper pairs supplement host language assertions.

The normal host pass hook and `zeropage_test_exit` stop BEFORE lifecycle leave.
Thus configured host counters include entry setup but exclude subsequent
restoration. Do not label them complete program costs. Native entry proofs
continue beyond pass hooks, report body/entry/exit separately, and verify restored
system state after cleanup. Small programs may lose overall speed despite better
kernels. VICE is still needed for real ROM/IRQ/BASIC-return proof; Peddle does not
simulate ROM execution or stock interrupt behavior.

Private parameter promotion has a paired native proof:

```sh
python3 scripts/verify_zero_page_scalars.py --before BEFORE_PRGS --after AFTER_PRGS \
  --library PEDDLE_LIBRARY --output REPORT.json
```

Compile identical `.allocation = .scalars` fixtures with the saved scratch-only
checkpoint and the promotion-enabled compiler. The verifier checks exact
A/X/Y/P/SP, individually named parameters/locals, canonical pointer identity,
independent results and reserved RAM. It checks typed byte/word/bool/enum/pointer
values, known nonleaf calls, pointer aliases into parameter low/high bytes,
software-stack-to-static bridges, fixed application reservations and exclusion
boundaries. Its scratch-only control must remain byte-identical. Full-entry
cases start at `zeropage_entry` and continue through initialization, source
return and restoration; native direct calls measure kernel costs separately.
Source code still requires binary arithmetic mode. Decimal-mode machine proofs
cover their reported cases and do not extend the source or software-stack ABI.

The accepted R21 evidence is
[`round21-native-scalars.json`](../AgentWorking/optimization/round21-native-scalars.json)
(357,952 paired calls, including 178,464 decimal cases) with
[`native provenance`](../AgentWorking/optimization/round21-native-provenance.json).
[`round21-entry-partitions.json`](../AgentWorking/optimization/round21-entry-partitions.json)
separates body, entry and exit costs for eight before/after complete entries.
[`round21-targeted-vice.json`](../AgentWorking/optimization/round21-targeted-vice.json)
and its [provenance](../AgentWorking/optimization/round21-targeted-vice-provenance.json)
record two normal BASIC `SYS` runs with promoted values live across real
CHROUT/GETIN and stock IRQ activity, followed by return and usable BASIC. These
are normal-return proofs; STOP/RESTORE and arbitrary NMI exits remain outside
the preservation contract. Compare sizes and host cycle counts using the saved
[`R21 comparison`](../AgentWorking/optimization/round21-comparison.md), retaining
slower complete-entry cases alongside kernel improvements.

Fixed-stride helper proof can be regenerated directly from compiler code:

```sh
zig run src/stride_probe.zig > build/stride-probe.asm
64tass --m65xx --cbm-prg --vice-labels -l build/stride-probe.prg.labels \
  -o build/stride-probe.prg build/stride-probe.asm
python3 scripts/verify_stride_helpers.py --prg build/stride-probe.prg \
  --library build/peddle-loops.dylib --output build/stride-helpers.json
```

It checks 3,039,680 paired calls (1,519,840 decimal), all word values at23 factors,
flag boundary cross-products, exact A/X/Y/P/SP/result scratch/canaries and actual
helper byte lengths. The durable generator's PRG matches the accepted proof.
`scripts/verify_stride_addresses.py` accepts precompiled before/after PRGs and
runs the supplemental `stride_address_equivalence.zp64` source matrix. Its
786,432 production binary pairs compare all word inputs, valid indexes, exact
state, current frames, independent row/result oracles and canaries. Another
30,464 flag cases use explicitly normalized private-frame addresses, including
15,232 decimal. Production-D frame-relocation diagnostics are recorded separately;
they are not counted as passed production-program parity.


### Scalar call argument optimization (round22)

The accepted same-source comparison is
[round22-comparison.md](../AgentWorking/optimization/round22-comparison.md):
288 artifacts, 83 smaller, 7,195 fewer bytes, no size increases; 81 faster and
2 slower host cases. Exact instruction-page branch penalties for both slower
cases are preserved in
[round22-final-regressions.json](../AgentWorking/optimization/round22-final-regressions.json).
Early marker-barrier candidates are separately named and are not acceptance data.

[Native call proof](../AgentWorking/optimization/round22-native-call-arguments.json)
covers 18,240 paired calls, including 8,640 decimal-mode cases: pre-JSR and exit
A/X/Y/P/SP, typed source objects/pointers, canaries, nested/alias/ABI barriers and
ordered stateful CIA/raster reads. Seven full normal-return fixtures improve or
stay equal. `scripts/verify_call_arguments.py` reproduces the private proof with
explicit compiler/artifact inputs. Dead compiler captures are not source objects;
normalization is restricted to verified typed private pointers, never broad RAM.

The pass is covered by actual parser/emitter backend tests and suffix machine
barriers; 461 combined unit tests pass. Full173 language/109 smoke,546 compile-fail,
7 runtime-fail,74 section cases,96 demos and8 report tests pass. No additional
VICE sweep was run for this pure call-copy change; R21's actual ROM restoration
proof remains the latest system gate. Optional source-effect call planning is
unit-tested but does not authorize production rewrites without lowered checks.


### Boolean branch materialization (round23)

[Round23 comparison](../AgentWorking/optimization/round23-comparison.md) retains
288 unchanged sources:16smaller/-187bytes,15faster/one+1cycle row, no size growth.
The [native proof](../AgentWorking/optimization/round23-native-booleans.json) and
[provenance](../AgentWorking/optimization/round23-native-provenance.json) cover
419,200 paired calls,209,600decimal-mode cases, complete physical CPU state,
independent C/V/I/D invariants, named objects/guards and ordered XOR/CIA effects.
Both byte functions exhaust every pair with Dclear/set. Six complete entries
improve or remain equal; ASM and value-only controls are complete-PRG identical.
475unit/fullhost/74sections/96demos/eightreport tests pass. No additional VICE
sweep was needed for this pure fold. The flag proof does not extend the language
ABI to BCD arithmetic or unsupported signed ordering.


Timing boundary clarification for R22/R23 native entry tables: they run through
main return and all lifecycle cleanup, then stop immediately before the final
top-level RTS. That shared six-cycle RTS is excluded from both columns. Source
assertion hooks are intercepted; VIC/CIA/ROM elapsed time is not included. These
are full entry/body/cleanup CPU partitions, not actual ROM SYS-return timing.
R21's separate real-ROM VICE proof executes the genuine SYS/RTS return and
subsequent BASIC commands. Kernel paired calls retain their stated native-call
scope. See each native provenance entry_scope for exact boundaries.


R23's one-cycle slower row is explained in
[round23-regressions.json](../AgentWorking/optimization/round23-regressions.json):
8 saved main cycles are outweighed by the existing multiply-alignment JMP on
three calls (9 cycles). This is retained acceptance data, not a filtered outlier.


### CFG dead register assignments (round24)

[Round24 comparison](../AgentWorking/optimization/round24-comparison.md) covers
288 unchanged sources:20smaller/-234bytes,21faster,no size or host-cycle increase.
489unit/fullhost/74sections/96demos/eightreport tests pass.
[Source proof](../AgentWorking/optimization/round24-native-source.json) has419,200
paired probes; [graph proof](../AgentWorking/optimization/round24-native-graphs.json)
adds16,384 pairs over32 actual-pass graphs, total435,584. Both retain exact CPU
state; graph data/ZP/live-stack and independent MMIO oracles supplement named
source objects/effects. Dead loaded values never authorize removing device reads.
Provenance and exact entry/RTS timing boundaries are linked from
[the native summary](../AgentWorking/optimization/round24-native-SUMMARY.md).
No additional VICE run was made for this pure machine-state optimization.


### Final word call arguments (round25)

[Round25 comparison](../AgentWorking/optimization/round25-comparison.md) uses the
same 288 source hashes as accepted round24: 68 smaller PRGs, 2,017 fewer bytes,
no size increases, 65 faster host cases and three retained layout regressions.
The default core improves from 4,716 to 4,662 bytes and 589,726 to 586,022 host
cycles; its scalars variant improves from 4,274 to 4,238 bytes and 571,544 to
569,257 host cycles. These host counters retain the pass-hook/lifecycle timing
boundary described above.

The final-word extension preserves exact pre-JSR A/X/Y/P/SP by keeping a
high-byte destination reload at the old copy position. Final-byte staging stays
unchanged. Actual parser/emitter/pipeline tests cover single u16/i16/usize/pointer
arguments, nested calls, retained earlier copies, typed ownership and exclusions.
A fully direct word call with no other borrowed ZP state has no call-argument
claim or lifecycle shim; map validation checks zero restored bytes. The shared
allocation/corrupt-map workload deliberately retains a final byte capture so
those tests continue to exercise real scratch claims.

The [focused native proof](../AgentWorking/optimization/round25-native-focused.json)
adds 10,560 paired cases, including 5,280 with D set; the
[reused call-argument corpus](../AgentWorking/optimization/round25-native-reused.json)
adds 18,240 pairs, including 8,640 with D set.
Together these are 28,800 pairs, 13,920 decimal-mode cases, with exact CPU state,
source objects and aliases and no slower native case.
[Provenance](../AgentWorking/optimization/round25-native-provenance.json) fixes
compiler/source/artifact hashes and exact input domains. The
[entry partitions](../AgentWorking/optimization/round25-native-entry-partitions.json)
cover ten before/after entries through main return and lifecycle cleanup,
stopping before the final top-level RTS; these intercepted-hook CPU timings
must not be reported as real ROM SYS-return timings. The
[native summary](../AgentWorking/optimization/round25-native-SUMMARY.md) collects
the partitions and proof scope.

All 499 combined unit tests pass, together with 173 language cases, 546
compile-fail cases, seven runtime-fail cases, 109 smoke cases, 74 section cases,
96 demo end-to-end cases and eight report tests. Exactly one new
[targeted real-ROM VICE gate](../AgentWorking/optimization/round25-targeted-vice.json)
with [provenance](../AgentWorking/optimization/round25-targeted-vice-provenance.json)
verifies keyboard SYS entry, actual RTS into ROM, and subsequent BASIC
POKE/PRINT `1000`/READY. Live values `$81ff` and `$da5f` survive CHROUT/GETIN and
stock IRQ activity; `consume` receives `$5ba0` with entry A=X=`$5b`. All 142 BASIC
bytes at `$02`–`$8f` and 12 borrowed bytes across six claims are restored.
Successful harness cleanup leaves no owned VICE/runner process. An earlier
boot-only working-directory correction executed zero app cases and is not an
additional passed gate. Normal-return preservation does not extend to arbitrary
NMI/forced exits.


### Dead compiler call-capture storage (round26)

[Round26 comparison](../AgentWorking/optimization/round26-comparison.md) records
63smaller artifacts/-184bytes/92unused compiler words over288unchanged sources,
with no size growth and unchanged host cycles.514unit/fullhost/74sections/96demos/
8report tests pass. The [storage audit](../AgentWorking/optimization/round26-storage-proof.json)
independently verifies identical instructions and all other source/data records;
[native proofs and scope](../AgentWorking/optimization/round26-native-SUMMARY.md)
cover28,800 pairs/13,920decimal cases and20entry-only endpoints.
[Alias-validator mocks](../AgentWorking/optimization/round26-alias-validator.json)
are separately counted. Zero own-symbol uses alone cannot authorize removal:
neighbor offsets/address/index/data references and aliases must be excluded.
Latest actual-ROM checkpoint remainsR25; this pass removed data only.

### Unread private capture stores (round27)

[Round27 comparison](../AgentWorking/optimization/round27-comparison.md) covers
288 unchanged sources: 88 smaller artifacts, 2,022 fewer bytes, no size growth,
87 faster cases and one retained 23-cycle data-layout regression. The default
core reaches 4,439 bytes and 579,147 host cycles. All 529 unit tests and the full
host, section, demo and report suites pass.

[The native proof](../AgentWorking/optimization/round27-native-SUMMARY.md) covers
46,208 paired executions, including 22,624 decimal-mode cases, plus 26 complete
entry phase runs. Raw pre-call and endpoint CPU state, source/formal objects,
and every still-read private capture byte remain exact; only independently
proved unread private bytes may disappear or differ. The
[store audit](../AgentWorking/optimization/round27-store-proof.json) verifies
638 removed private stores, 139 logical capture words and map-derived lifecycle
changes over the corpus. Actual lifecycle execution validates ownership,
initialization, snapshots and restoration before generated bindings are
normalized. Seventeen verifier-only mocks are separately counted. The latest
actual ROM SYS/RTS checkpoint remains round25.

### X-held RAM forwarding (round28)

[Round28 comparison](../AgentWorking/optimization/round28-comparison.md) covers
288 unchanged sources: 89 smaller programs, 2,199 fewer bytes, no growth,
85 faster host cases and one retained 250-cycle branch-page regression. All
545 unit tests and full host/section/demo/report suites pass. Default core is
4,381 bytes/578,022 host cycles, versus the original 6,767/949,154 baseline.

[The native summary](../AgentWorking/optimization/round28-native-SUMMARY.md)
scopes 68,736 paired executions, including 33,888 decimal-mode cases, plus
26 entry runs. Actual real-CLI stage traces have complete PRG identity to the
pinned compiler and frozen corpus. Independent checks prove all 1,303 corpus
LDA→TXA substitutions, recompute necessary private bytes, and validate typed
pointer bindings and actual lifecycle execution before normalizing generated
text. Source/formal bytes and physical CPU flags are never blanket-masked.
[The regression trace](../AgentWorking/optimization/round28-regressions.json)
retains +256 branch-page penalties minus six saved reload cycles. No new VICE
run; round25 remains the latest actual ROM SYS/RTS checkpoint.

### Unique loop edge A reuse (round29)

[Round29 comparison](../AgentWorking/optimization/round29-comparison.md) measures
27 smaller/faster programs, 74 fewer bytes and no size/cycle regressions over
288 unchanged sources. All 566 unit and full host/section/demo/report tests pass.
Default core reaches 4,374 bytes and 568,816 host cycles, 40.07% fewer cycles than
the original same-source baseline.

[The native summary](../AgentWorking/optimization/round29-native-SUMMARY.md)
records 835,584 pairs, including 417,792 decimal-mode cases, plus 12 entry runs.
All 74 corpus substitutions are independently proved from actual CLI stages;
only the approved counter LDA→ORA #0 changes meaningful assembly. Data, claims,
parameter facts, lifecycle and labels remain identical. ORA retains the exact
physical flags the removed load would produce; dead-N/Z cleanup is a separate
future increment. No new VICE run in this round.

### Logical identities with dead N/Z (round30)

[Round30 comparison](../AgentWorking/optimization/round30-comparison.md) measures
38 smaller PRGs, 208 fewer bytes, no growth, 37 faster cases and two retained
small branch-page regressions over 288 unchanged sources. All 577 unit and full
host/section/demo/report suites pass. Default core reaches 4,360 bytes/559,969
host cycles, 41.00% fewer cycles than its original same-source baseline.

[The native summary](../AgentWorking/optimization/round30-native-SUMMARY.md)
records 2,828,096 pairs, including 1,413,792 D-set pairs, separate entry runs,
exact CPU/source/ZP/stack checks and independent word-value oracles. Actual CLI
stages prove all 107 new corpus identity removals against the surviving CFG;
only N/Z are outputs of unchanged-A identities. All other raw assembly, data,
labels, claims and lifecycle plans stay identical. New literal elimination
unlocked by identities is separately tested, not mislabeled as identity removal.

Exactly one new [actual ROM gate](../AgentWorking/optimization/round30-targeted-vice.json)
with [provenance](../AgentWorking/optimization/round30-targeted-vice-provenance.json)
passes SYS/CHROUT/GETIN/stock IRQ, real RTS into ROM and subsequent BASIC
POKE/PRINT 1000/READY. All 142 BASIC bytes and 14 borrowed bytes across seven
claims restore; process cleanup is observed. This actual driver does not have a
separate pre-leave AXYP checkpoint; exact cleanup CPU preservation is covered
by native entries. [Regression evidence](../AgentWorking/optimization/round30-regressions.json)
retains +10/+11 branch penalties and the arrays fixture's six-byte fill growth.

### HH00 word carry reduction (round31)

[Round31 comparison](../AgentWorking/optimization/round31-comparison.md) records
14 smaller programs, 148 fewer bytes, no growth, 13 faster cases and one retained
132-cycle indexed-data layout regression. All 618 unit and complete host/section/
demo/report suites pass. Wide-index variants save 32 bytes and about20–21k host
cycles each; all three core binaries remain identical.

[The native proof](../AgentWorking/optimization/round31-native-SUMMARY.md) covers
2,544,512 pairs, including 1,272,256 D-set pairs, plus six entry pairs. Actual CLI
stage identity and independent carry/entry/N/Z liveness checks prove every one
of the 37 corpus reductions. Final raw text differs only by approved BNE/CMP #0
pairs; source objects, physical flags, ZP, stack, data, claims and lifecycle stay
exact. [Regression evidence](../AgentWorking/optimization/round31-regressions.json)
replays all385 assertions: +135 indexed-page cycles minus three removed branch
cycles. No R31 VICE run; R30 is the latest actual ROM checkpoint.


### R32 address-observer safety checkpoint

The frozen R32 compiler is `4078433861fd0ceb29e63fe131f824fced1c6ab8144267aba598e5a9cfb0097a`.
All 637 units and full host/section/demo/report suites pass. The unchanged
288-source comparison records eighteen larger PRGs (+1,109 bytes), sixteen
slower and two faster tests; the three core binaries remain identical. This is
a conservative safety fallback, not a new speedup. Twelve native page/wide
profile replays explain both faster rows by branch-page changes.

Targeted QA adds 42 source pairs, 84 actual-stage PRG identity compiles, 2,460
per-image source/address-oracle calls, 78 entry runs, 312 exact lifecycle
component executions and 78 map replays. Recorded call AXYP is distinguished
from independently checked return/SP/source results; exact CPU preservation is
proved for lifecycle cleanup and same-image scalar/scratch fallback. Older
unsafe physical-layout observations are classified, not treated as equivalence
or permanent ABI. Unknown-pointer/index domains remain explicit frontiers.
See `AgentWorking/optimization/round32-native-SUMMARY.md` and the build, stage,
native and layout-cost reports. R30 remains the latest actual-ROM VICE gate.


### R33 independent argument proof checkpoint

Compiler b75db3fb15cdd854c2b0d22735edf01020656a1efd5a432113213a1e2c677a95
passes 649 units and all full suites. Eighteen corpus PRGs shrink 1,063 bytes
versus R32; sixteen tests improve and two reverse already traced page effects.
All core binaries, 103 module/placement binaries and 288 parameter-policy maps
remain exact. The 104 recovered selections/33 final words are bound to 45,056
paired native suffix executions by actual production module and nineteen corpus
stage hashes. Integrated QA adds 78 triple-identity stages, 28 entry phases,
78 maps and separate 140/52 lifecycle component runs. Raw address values and
volatile read order are checked without address normalization. See
AgentWorking/optimization/round33-argument-SUMMARY.md and build-verification.
No new VICE run; R30 remains the latest actual-ROM checkpoint.


### R34 pointer-address forwarding checkpoint

Compiler e9ead98687c635baa951341ba4e8344a2b7ac17e4c9b5b04738ada121aef22d3
passes661 units and full suites. Twenty of288 PRGs shrink716 bytes and run faster;
none regress. Page/wide default workloads improve about5.9%/5.8%, with exact
instruction/page and kernel/harness decomposition in round34-layout-profiles.
The three core binaries,103 guarded binaries and288 parameter-policy maps stay
identical. All four pointer/scratch stores are retained. Native proof checks
12,730,368 paired executions including invalid BCD and fullCPU/all64K RAM at two
checkpoints without masks. Integrated actual-stage/source/native/map/entry gates
are in AgentWorking/optimization/round34-pointer-cli-SUMMARY.md; do not merge
these separate execution categories. R30 remains the latest actual-ROM VICE gate.


### R35 ordinary edge reuse checkpoint

Compiler1eb9d43cfd93efd39f41b3395331e6773e5202de37cbf7fee8b93826cb7db46d
passes678units/fullsuites.7/288programs shrink99B and runfaster;none regress.
Core default4332B/552730steppedcycles is36.0%smaller/41.8%fewer cycles than the
fixedR3same-source baseline. Actuallegacy output42graphs remains exact;
newordinary pass followsfirstCFG withconditionalcleanup. See round35-build-
verification/ordinary-cli-SUMMARY and overall-through-round35 for detailed
counts/scopes, superseded-probe correction and typedpointer relocation binding.
R30 remains latest actualROMgate; no new VICE or wall-clock/competitor claim.

### R36–R38 retained facts, domains and zero-test values

R36 owned retained typed inventory passes691 units; R37 bounded memory-domain
rejection passes709. Both preserve all288 complete PRG/ASM/label triples, maps
apart from output path, and timings. R37's new adversarial domain probes are
separate from that original corpus; eleven actual-main PRGs match its reviewed
private compiler. The initial fixture-receiver cleanup failure and excluded
MOS6510 DDR raw-memory oracle attempt remain explicit in the proof history.

R38 compilerab822c696bcfa4dac1295d51afca4c92531150a734a4f91087cf8de1ca883932
passes718 units,173language/546compilefail/7runtimefail/109smoke host fixtures,
74 section checks,96 demos and eight report tests. Of288 same-input programs,
nine shrink136B, eight run faster and none grow or slow. All source labels and
parameter-policy arrays match;103 saved module/placement controls stay identical.

Standalone nativegraph65536pairs/32768D and separate actual-CLI-source49152pairs/
24576D compare exactAXYP/SP and all64K RAM without masks. The actual source
manifest binds typed one-byte formal and internal-code relocations to encoded
original PRG instructions. It does not normalize arbitrary native pointers or
raw machine state. Final guarded graphASM/PRG identity authorizes reuse of the
standalone proof; independent symbolic65536cases are not extraCPU executions.
Six application profiles are reused only after complete integrated PRG/ASM/label
identity and decompose structural cycles from branch/table page penalties.
See AgentWorking/optimization/round38-build-verification.json and linked proof
manifests. Rejected slower inverse and mixed-case control counterexample are
excluded history. R30 remains latest realVICE/ROM checkpoint; no competitor
parity or wall-clock claim. New local placement/width fixes remain private.

The R39–R40 optimization checkpoints are recorded in
`AgentWorking/optimization/round39-build-verification.json` and
`round40-build-verification.json`. R39 adds a real host fixture composing pointer
field construction, aggregate arguments/returns, indirect access and an effectful
index; opaque pointer VALUE matrices remain distinct from scoped alias tests.
R40 runs 756 units, the full host corpus, 74 section fixtures, 96 demos and eight
report tests. Its 76 final assembler adversaries check inverse predicates and
encoded spans, including named-A/parenthesized expressions and range fallbacks.
The saved 40-graph native proof is reused only after exact final generator/PRG
binding. SoA layout regressions have fresh source assertions and per-instruction
cycle traces. See `AgentWorking/SHORT_BRANCH_STRATEGY.md`; real VICE remains an
optional separate gate, last run at R30.

R41 composes numeric array and field stores, many-pointer reads and stores,
volatile index evaluation, nested pending stores and a recursive software-stack
index helper in `pending_index_values.zp64`. Its accepted R40 output fails the
source oracle; R41 passes. Native matrices and independent QA bind exact final
CLI artifacts, check live caller stack and source effects, and retain the
conservative cast/direct-field costs. See `AgentWorking/PENDING_INDEX_VALUE_REPAIR.md`.

## Native calling calibration

Runtime-input branching, leaf and nested calling benchmarks are available in
[`examples/benchmarks/calls/`](../examples/benchmarks/calls/README.md). The native
runner measures both ZeroPage conventions before compiling pinned C/Prog8
counterparts. It records actual image sizes, per-input cycles, RAM/ZP footprints
and guard checks. The named entry, ABI/inlining rules, ordinary-RAM observation
boundary and source-policy controls are part of the report; these are separate
from the original fixed-input compiler regression corpus.

## Spreadsheet sample

`ZEROPAGE_EMU_FILTER=spreadsheet zig build emu-test` runs the production formula
engine with separate Peddle fixtures. `zig build spreadsheet` builds the
standalone disk and the ReadyOS disk when the Precog 0.5 release manifest is
available. `zig build spreadsheet-vice` rebuilds the disks and runs their
keyboard and screen plans serially. The gallery requests full VIC-II frames
using the harness’s `include_border` option. The plans cover decimal and
currency formatting, native and SimpleCells loads, rejected files, text
results after edits and reloading, help, and a 1,536-cell forward reference
chain. The ReadyOS plan also checks app switching and resume.

The parameter-alias runtime profiles use
`scripts/run_parameter_alias_calibration.py` with the shared native calibration
library. They cover matched static/stack XOR calls through the same static core,
plus direct static XOR/addition with word-returning API roots. The measurement
engine accepts explicit case/input protocols; its default original calling
protocol remains unchanged. The four new rows contain900 sampled calls per
compiler and retain distinct before/prior baselines. R189 additionally runs
278528 full-hardware source pairs, exact snapshot read-point/stack-link checks,
and independent instruction/page attribution; see
[the evidence](../AgentWorking/BALANCED_PARAMETER_ALIAS_R189.md).

R190 verifies complete forwarded STA/STX producers through independently bound
old/new source snapshots, actual read/store addresses and full reference/type/
allocation certificates.139264 fresh core pairs repeat in the unchanged strong
hardware engine;8134656 identity transfers are separate.48 profile traces,
36 layout traces and the complete changed corpus trace account for removed
instructions/cycles/page costs. Two focused VICE steps pass; both static/stack
profile families and four retained parameter profiles stay measured.
[Evidence](../AgentWorking/FORWARDED_PARAMETER_ALIAS_R190.md).

R191 independently binds unique real entries/JSRs, exact adjacent typed byte
publications, complete source snapshots and canonical allocation closure.
Supplemental checks on all ten changed programs / 11 formals audit actual direct
addresses, indexed intervals and interpreted literal indirect addresses with
possible wrong-page reads; annotations decode real JSR bytes without changing
images. 139,264 fresh core pairs repeat in the unchanged full-hardware engine;
8,134,656 identity transfers remain separate. Full host, 1,335+14 tests, 74
sections and two focused VICE steps pass. Corpus traces distinguish 352 removed
store cycles from four page cycles.
[Evidence](../AgentWorking/UNREAD_REAL_PARAMETERS_R191.md).

R192 checks byte read footprints independently from complete word source
snapshots. Literal-high and retained mask-packet certificates reject high reads,
unknown aliases, incomplete producers and corrupt snapshot/read points. Runtime
corruption of the unread high source byte must still fail. Fresh original
69,632 plus new masked static/stack 139,264 domains each repeat in unchanged
full-hardware engines; 8,204,288 transfers are separate. New stack source gets a
fresh oracle despite image equality. 1,340+14 tests, full host, 74 sections,
90 paired instruction/layout traces and four VICE steps pass. All 345 general
corpus images remain identical; no corpus gain is claimed.
[Evidence](../AgentWorking/BYTE_READ_PARAMETERS_R192.md).


Round193 byte-constant evidence is frozen in
`AgentWorking/optimization/round193-byte-constant-masks.json` and
`AgentWorking/BYTE_CONSTANT_MASKS_R193.md`. Both static and stack masked examples,
original14 calling profiles, retained4 parameter profiles and public6 sources
remain represented. Fresh source domains, repeated full-hardware checks,
all-status primitive grids, instruction traces and exact prior-oracle transfers
are counted separately. Full-host assertions and actual opcode/page traces
explain every changed corpus cycle; target cycles exclude intercepted calls.
A final Debug compiler rebuild after test-only changes is separately certified
by exact generated assembly equality, preserving the real measured compiler ID.


Round194's dead-hardware-temporary proof adds exact lifetime certificates to
the strict source/hardware checker.139,264 source pairs repeat with full active
stack/event checks; only each certified dead free cell may differ after its pop.
Actual writes revoke the permission and actual stale reads reject. Known
free-SP dummy JSR/RTS/PLP reads retain their events and normalize unused values.
The pinned Peddle PLA implementation omits its dummy-read callback; this bus
coverage gap is explicitly outside the claim. All byte/status/four-SP primitive
pairs, consecutive-pop flag regression, extra PHP/PLP negatives and both masked
VICE sources are recorded in `AgentWorking/DEAD_HARDWARE_TEMPORARIES_R194.md`.


Round195 adds independently proved all-caller Y liveness to the source/hardware
checker. Only return Y at exact certified private RTS sites is normalized;
entry Y, root/final Y, full source snapshots/read points and A/X/P/SP stay exact.
Six retained/masked profiles freshly cover417,792 source pairs;20 primitive
families cover11,755,520 pairs across all statuses and rotating SP contexts.
Those grids are explicitly sampled across non-edge statuses, not a full
Cartesian-product claim. New negative controls retain unread full-word high
snapshots and reject missing Y/lifetime certificates and extra real PHP/PLP.
The pinned Peddle PLA dummy-read callback gap remains documented. See
`AgentWorking/REGISTER_TEMPORARIES_R195.md` for exact baselines and evidence.


R196 known-byte proofs retain every physical data read while testing neutral
ORA/EOR/AND identities and staged pure A-producer removal. The exact R193 strong
engine runs417,792 fresh source pairs with raw A/X/Y/P/SP and all hardware bytes;
no Y/lifetime relaxation is used.33 all-byte/all-status primitive families run
2,162,688 pairs with rotating SP contexts and ordered read callbacks. A fake
read-to-clear MMIO negative fails despite equal final CPU.16 static negatives,
three runtime negatives,67 paired traces and matched static/stack VICE complete
the evidence. Corpus46 instruction cycles plus12 branch-page cycles are recorded
separately. See AgentWorking/KNOWN_BYTE_VALUES_R196.md.


R197 extends strict logical read protocols with individually bound actual CPU
register anchors for stable owned reloads. The real register must equal owned
memory and the complete source cell's published byte; source shadows never
supply CPU state. Seven domains execute487,424 fresh pairs and2,351,104 register
checks.11 primitive families execute720,896 all-byte/status pairs at rotating SPs,
checking every certificate hit and all remaining physical read/write events.
Missing/wrong anchors, corrupt unread full-word high snapshots and omitted MMIO
reads fail. Raw A/X/Y/P/SP and full hardware checks need no Y/lifetime mask.
See AgentWorking/OWNED_RELOADS_R197.md for all baselines,62 traces and VICE gates.


R198 tests general pure CPU deletion with full register/physical-flag demand and
source consumers.29 actual production primitive families run1,900,544 all-byte/
status pairs at rotating SPs with independent final CPU/flag oracles and exact
physical data events.32 static negatives retain live C/N/Z/V, PHP/source readers,
backedges, memory/stack and mode effects. The actual omitted MMIO-read runtime
negative fails despite equal final CPU.72 paired traces separate812 instruction
cycles from nine net branch-page cycles. All20 calling images are identical, so
487,424 R197 source pairs transfer explicitly with0 fresh claimed. Test-only
Debug rebuilds require all365 final emissions and full final host verification.
See AgentWorking/DEAD_CPU_RESULTS_R198.md.


R200's late closed-CFG inliner has173 targeted tests plus the full1,381 Zig/14
report suite and host language/smoke checks. Seven changed source domains run
487,424 fresh instruction pairs with raw A/X/Y/P, complete logical words and
precise erased-return-cell lifetimes; thirteen unchanged profiles transfer exact
images without adding fresh counts. Three production-pass backend CFG families
run196,608 byte/status pairs including decimal and SP wrap. Static/runtime
negatives cover logical contexts, outside entries, physical stack events and
actual unread formal high bytes. All21 changed broader fixtures independently
replay every reached golden assertion and account for all opcode/cycle changes,
including branch-page regressions. This corpus layer does not assert raw private
pointer-bit or unused speculative fetch equality; the stricter experimental
corpus bisimulator remains incomplete and uncounted. Two VICE runs exercise ten
source oracle cases across original static/stack nested examples. Peddle's known
PLA dummy-read callback gap remains explicit. Detailed baselines/proof boundaries:
AgentWorking/LATE_CLOSED_INLINE_R200.md.


R201 adds bounded post-inline cleanup tests and independently binds both actual
stages: pure full-output/source demand, then owned-byte/simultaneous-NZ equality.
Full1,385 Zig/14 report,197 targeted and host suites pass.139,264 fresh source
pairs cover nested plus the actual affine unit source with independent integer
oracles, full words, actual read replacement registers, exact physical/root CPU
and every hardware event. Logical snapshots and publications sharing a PC retain
raw-line order. Retained typed RMW reads remain physical. Ten static/five runtime
negatives reject unproved consumers, omitted read/snapshot points, wrong actual
highs and extra stack operations preserving final CPU. Nine complete corpus
replays explain all opcode/page-cycle differences; ten both-convention VICE
source cases pass. Prior all-status proofs cover unchanged algorithms;0 fresh
backend grid cases claimed. Details: AgentWorking/POST_INLINE_CLEANUP_R201.md.


R202 freezes20 static/stack calling profiles and345 corpus inputs. Four changed source domains have278,528 fresh paired source checks, independently typed alias/CFG certificates and integer oracles;14 static and6 runtime mutations verify rejection strength.36 additional traces account exact store/opcode/page costs. Prototype source executions bind final production through365 exact emissions; production separately passes full host, profiles and10 source-oracle VICE cases over4steps. Source-boundary counters count bytes; D-clear/four-SP sampling and pinned Peddle PLA callback limits remain explicit. See AgentWorking/CLOSED_PARAMETER_ALIAS_R202.md.


Byte calling benchmarks use scripts/run_byte_call_calibration.py with an explicit output directory, compiler and Peddle library, matching the other calibration runners. The four first-class sources keep memory arenas and static/stack calls in code; real map regions supply reserved frame bounds. zig build byte-call-protocol-test checks independent boundary/wrapping oracles and case integrity, also included by optimization-report-test. R203 retains24 profiles:1,028 fresh native cases/compiler for the4 byte profiles and4,628 prior cases transferred through exact original20 images. 208,896 paired source checks include real u8/bool/i8 aliases; comparison supplemental counts vary CPU contexts rather than a source loop. Full host/unit/sections,17static/6runtime mutations,19 golden/opcode/page replays and20 VICE oracle cases/8steps pass. See AgentWorking/BYTE_PARAMETER_ALIAS_R203.md.


R204 keeps24 profiles and345 corpus inputs, adds69,632 actual source pairs and131,072 separate production-generated backend pairs. Backend A/status grids cover carry/decimal behavior and every word AX payload through an explicit permutation, with derived Y/four rotating SPs; they are not full register/status/SP Cartesian or frontend-oracle coverage. Actual old RAM writes and new register publications are compared directly.19 static,6 source-runtime and2 backend controls pass. Before profile timings transfer from exact R203;225 changed after cases are fresh,23 profiles transfer exact targets. Full host/unit/sections,12 golden/opcode/page replays and10 VICE cases over4steps pass; the stack oracle control has a different root layout from the static addition fixture. See AgentWorking/LATE_UNREAD_PARAMETERS_R204.md.


Explicit native parameter-call profiles are in
[`examples/benchmarks/calls/real_calls/`](../examples/benchmarks/calls/real_calls/README.md).
Branch, word-leaf and nested pairs declare each arithmetic helper's static or
stack convention in source. `scripts/run_real_call_calibration.py` measures all
six images with Peddle (1,414 timed cases) and separately checks 24 actual native
traces: complete parameter RAM at executed JSRs, full AX results at RTSs,
physical return addresses/SP and restored software pointers. The driver remains
static; original private-helper profiles remain separate for inlining analysis.
`zig build real-call-calibration-test` checks paired source policies, wrapping
oracles, immutable history inputs and regression-preserving comparison logic;
it is also included by `optimization-report-test`. Use a new output directory
per compiler/source/runner and `--reference` for exact-source comparisons.

The explicit arithmetic helpers are pure: a current optimizer may summarize a
loop prefix while keeping a real final parameter call. The report preserves
every original input and records source-event indices, retained native entries
and eliminated pure calls. Every executed JSR/RTS still checks full typed RAM,
AX and physical return state. `verify_native_calls` defaults to strict complete
source-call coverage; the original pure-profile report explicitly selects its
ordered retained-call audit. Original saved runner fingerprints remain frozen.

The additive `scripts/run_word_context_calibration.py` profiles exercise three
real full-word leaf calls per iteration at direct and nested frame depths.
Both static/stack pairs use identical 224-input matrices and independent closed
recurrence oracles, with strict complete source-call coverage and actual
software-frame base checks. `zig build word-context-calibration-test` tests the
source pair and oracles; `optimization-report-test` includes it.

`scripts/verify_relative_word_transport.py` executes real tails extracted from
two complete normal-CLI images. Pass `--before`, `--after`, `--inventory` (the
compiled `tests/perf/stack_frame_inventory.zig` tool), `--oracle` (compiled
`tests/perf/relative_word_peddle.cpp` with the vendored CPU), and `--output`.
R276 checks 11,206,656 native pairs, all status bytes/SPs, page-crossing frames,
full CPU equality at actual surviving definitions, full parameter cells and
each phase's own hardware/RAM journals. Five real opcode/operand faults and a
forged source-slot claim must fail. Compiler scratch dummy-read values can
differ; their addresses and each phase's reconstructed bytes remain checked.
Peddle's documented PLA dummy-read callback gap still applies; this is not an
exact VIC/IRQ/bus simulator. Settled VICE qualification remains separate.

## Explicit static call scheduling

Save an R276 compiler in `BEFORE` and the candidate in `AFTER` as paths.
Run the following from the repository root with Python assertions enabled.
The comparison uses the normal CLI and 64tass for each source, then runs both
images in Peddle. The adverse checks target the R277 word-sum instructions.

```sh
out=build/static-call-check
mkdir -p "$out"
c++ -O2 -std=c++20 -Ithird_party/peddle -Ithird_party/peddle/Peddle \
  tests/perf/static_call_peddle.cpp third_party/peddle/Peddle/Peddle.cpp \
  third_party/peddle/Peddle/PeddleDebugger.cpp third_party/peddle/Peddle/PeddleDisassembler.cpp \
  third_party/peddle/Peddle/StrWriter.cpp -o "$out/compare"
python3 -B scripts/verify_static_calls.py --before "$BEFORE" --after "$AFTER" \
  --oracle "$out/compare" --output "$out/results"
```

Inspect `results/proof.json` for input and image hashes, hardware peaks
including the outer caller, executed calls and differential timings. The
benchmark cycle interval omits the outer caller. Keep the separate stack
controls and resource measurements in the [round history](../AgentWorking/STATIC_CALL_SCHEDULING_R277.md).

### Repeated stack setup

Use the same comparison executable and compiler paths as above. Keep the
static results and use a separate output directory for the stack profiles.

```sh
python3 -B scripts/verify_static_calls.py --word-stack --before "$BEFORE" \
  --after "$AFTER" --oracle "$out/compare" --output "$out/stack"
```

This mode targets the two word benchmarks with an arena at `$c800` and
FP/SP at `$f9/$f7`. It binds actual CLI entries to the map, checks the frame
required by each caller, compares all four parameter bytes and records the
first 16 arena bytes and both pointers at every call and return. It checks
the full 256-byte arena on exit and rejects writes above the tested span.
It exercises every 16-bit seed at count one, every byte count on 16 seeds,
additional status and hardware SP values, and five deliberately damaged
programs. The two modes check their own ABI against the saved compiler.
See [R278 measurements](../AgentWorking/REPEATED_STACK_SETUP_R278.md).

### Private calls inside counted loops

Run `zig test src/root.zig --test-filter "loop call scheduling"` from
the checkout root. The tests cover both application sources, a renamed
eight-iteration loop, different pointer low bytes, an unavailable Y value,
alias and control hazards, late caller changes and public interfaces.
The [R279 differential](../AgentWorking/LOOP_CALL_SCHEDULING_R279.md)
compares the original and scheduled calls at their real JSR with Peddle.
Timing starts and ends at different boundaries for keyboard replay and
the standalone startup experiment. Compare like intervals only.

### Replaying R288 literal display stores

Use a ReleaseSafe R287 executable from af2316d as the baseline. With
the current executable built, run the following from the checkout root.

```sh
python3 -B scripts/verify_display_runs.py \
  --before build/opt-after/round288/zp64c-before \
  --after zig-out/bin/zp64c --output build/opt-after/round288/recheck
```

The [R288 replay](../AgentWorking/DISPLAY_RUNS_R288.md) checks complete
PRGs in Peddle through the main exit label. It pairs ordinary writes by
map byte, display writes by address, and call entries by label. It checks
registers at calls and returns, real return bytes and stack depth. It
also corrupts both arms, destinations, color loads, a shared character
and the private save and restore. The machine record separates the
shared-tail fixture from the seven existing programs.

### Replaying R289 display compaction

Build the R288 baseline from commit `4a23f79` and the R289 candidate
with ReleaseSafe. The following command uses the saved baseline path.

```sh
python3 -B scripts/verify_display_runs.py --prefix \
  --before build/opt-after/round289/zp64c-before \
  --after zig-out/bin/zp64c --output build/opt-after/round289/recheck
```

The [R289 replay](../AgentWorking/DISPLAY_COMPACTION_R289.md) adds a
shared prefix with two different endings. It corrupts each copy of
the clear loop, the second increment, the shared text, the comparison
and each branch in separate runs. It permits removal of the private
save when X can be recovered without memory. Every other mapped data
byte must match, as must all ordered display writes.

### Replaying R290 screen clearing and game state checks

Use a ReleaseSafe R289 compiler from `0bdf217` and the new executable.
The first command builds both game variants, validates every changed
byte and reruns the full game differential. The second tests the
resulting candidate helpers with all ternary boards and both turns.

```sh
python3 -B scripts/verify_gap_clear.py \
  --before build/opt-after/round290/zp64c-before --after zig-out/bin/zp64c \
  --output build/opt-after/round290/recheck
python3 -B scripts/verify_game_occupancy.py --output build/opt-after/round290/recheck
```

The [R290 record](../AgentWorking/GAP_CLEAR_R290.md) distinguishes
normal binary ABI runs from isolated decimal address probes. The
helper tests accept only the reviewed image layouts. Their results
cannot authorize transformations on other sources.

### Replaying R291 indirect display placement

Use the R290 compiler from `a69ec93` as the baseline. The installed
candidate and both source programs should match the [R291 measurements](../AgentWorking/INDIRECT_DISPLAY_R291.md).

```sh
out=$(mktemp -d)
python3 -B scripts/verify_indirect_display.py --output "$out" \
  --before build/opt-after/round291/zp64c-before --after zig-out/bin/zp64c
python3 -B scripts/verify_game_occupancy.py --output "$out"
```

The first command runs the five earlier Peddle domains plus a separate
full-render grid. Expect 1,656,358 existing pairs and 20,480 additional
pairs. The second command checks the resulting record helpers on all
ternary boards and both turns. Keep the normal D-clear game contract
separate from the isolated decimal probes.
