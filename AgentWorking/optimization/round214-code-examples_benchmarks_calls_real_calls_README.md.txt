# Explicit static and stack parameter calls

These three matched pairs complement the original private-helper benchmarks:
branch selection, a word arithmetic leaf, and nested word arithmetic calls.
Each arithmetic helper declares `callconv(.static)` or `callconv(.stack)` in
the source. The driver remains static. The stack pair declares its `$C800–$C8FF`
arena with a first-class `memory` block. No compiler flags select the ABI.

The arithmetic and runtime inputs match within each pair. Static helpers retain
real parameter cells and calls; stack helpers retain real software frames and
calls. The runner verifies executed native JSR/RTS, complete parameter RAM,
full AX word returns and restored software pointers. It fails if inlining
removes an expected call. Original natural/private-helper profiles remain useful
for measuring inlining and whole-program transformations and stay separate.

Run all six examples using the normal Peddle calibration library:

```sh
python3 scripts/run_real_call_calibration.py \
  --library build/call-calibration/calibration-peddle.dylib \
  --output build/real-calls-current
```

`scripts/run_call_calibration.py --zeropage-only` can build that library, or
`ZEROPAGE_CALIBRATION_LIBRARY` can identify an existing one in other calibration
tools. Pass its actual path to `--library` here. `--compiler` selects a frozen
compiler for historical measurement; it does not change target ABI settings.

The shared independent oracles cover 257 branch and 225 leaf/nested inputs per
convention (1,414 timed invocations). Another 24 targeted native traces check
actual parameters and returns, including zero trips and wrapped high bytes.
Timing excludes startup and teardown. Reports retain PRG/loaded bytes, resident
working RAM, lifecycle ZP accesses, reserved/written software stack and hardware
stack peak separately. This is flat CPU timing; VICE provides separate C64
correctness checks.

Use a new directory after a compiler, source, runner or timing-engine change.
Inputs and source snapshots are frozen with hashes. To compare identical source
profiles with an earlier result, pass `--reference path/to/measurements.json`.
Every case delta and regression is retained alongside complete memory footprints.
These sources are ordinary reviewable `.zp64` artifacts; the runner never
generates or rewrites them.
