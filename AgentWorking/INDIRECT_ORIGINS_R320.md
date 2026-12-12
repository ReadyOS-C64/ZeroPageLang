# R320 • Trace Spreadsheet indirect addresses

This diagnostic explains the origins of 443 of 532 indirect accesses
across two builds under explicit assumptions. It leaves compiler output
unchanged. See the [per-site record](optimization/round320-indirect-origins.json)
and [division experiment](SHEET_TRIAL_R319.md).

| Image | Conditional sites | Binary calculations checked | Decimal calculations checked | Unresolved sites |
|---|---:|---:|---:|---:|
| Standalone | 220 / 264 | 5,575 | 129 | 44 |
| ReadyOS | 223 / 268 | 5,323 | 131 | 45 |

The host probe loads source with the compiler's import and metadata
handling. It connects pointer declarations and staged arguments to
assembled labels. It tracks whether a pointer initialization reaches
a use along every local path, including loop back edges. It recognizes
paired byte loads, carry chains, direct Y offsets and byte indices with
stride one or two. Ambiguous writes invalidate the local fact. Decimal
ADC needs its own range calculation. A high carry or address wrap leaves
that range unresolved.

Peddle runs the actual address setup from the assembled listing after
seeding the assumed pointer and any forwarded low byte. For a varying
index it tries all 256 inputs. It checks the effective address just
before the access. All conditional binary ranges miss the R319 edited
interval. Decimal checks only cover sites with a bounded decimal range.
This does **not** establish that the incoming values are intact at run
time. Indirect writes, other calls, banking, interrupts and DMA remain
separate obligations. Nothing here enables a production transformation.

In each image the probe accounts for 36/36 sites in grid movement,
27/34 in expression reduction and 22/23 in expression calculation.
Nine setups and five pointer origins remain unresolved, with another
27 sites in inline assembly. Standalone has three other pointer sites
in console code. R319 assigned these to the preceding paint function
after its section ended. The new check derives section boundaries
independently. This correction leaves R319 totals and timings intact.
ReadyOS has four additional unresolved paths.

All 1,815 Zig tests passed, including six new tests. Changing the
pointer low byte, inserting a conflicting write, damaging the high
carry operand or redirecting the zero-page slot reduced coverage as
expected in both images.

## Reproduction

Use the R318 compiler, the pinned tools and a Peddle calibration library.
Run from the repository root.

```sh
d=$(mktemp -d)
ZEROPAGE_COMPILER="$BEFORE" python3 -B scripts/build_spreadsheet.py --target both --output-dir "$d/sheet" --test-fixtures
zig build-exe src/indirect_probe.zig -OReleaseSafe -femit-bin="$d/probe"
lib=third_party/peddle
"${CXX:-c++}" -std=c++20 -O2 -I"$lib" -I"$lib/Peddle" tests/perf/indirect_origins_peddle.cpp "$lib"/Peddle/*.cpp -o "$d/check"
python3 -B scripts/verify_indirect_origins.py --probe "$d/probe" --oracle "$d/check" --images "$d/sheet" --output "$d/replay"
python3 -B AgentWorking/optimization/round320-entry-probe.py --compiler "$BEFORE" --library "$LIBRARY" --output "$d/trial"
```

## Independent call experiment

The [trial](optimization/round320-entry-probe.py) reverses the inputs
of ADC when the right operand already occupies a register on entry.
The [measurements](optimization/round320-entry-trial.json) show a
saving of 24 cycles per iteration with static parameters and 12 with
stack parameters across two word benchmarks. All 832 nonempty cases
improve and 64 zero-trip cases tie. Require a compiler proof for every
incoming call and a separate machine-state comparison before adoption.
