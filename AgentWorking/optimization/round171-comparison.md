# Round 171: remove proved write-only private local stores

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/abi/imported_callconv.zp64` | 63 | 60 | -3 | 61 | 57 | -4 |
| `tests/fixtures/emu/lang/pass/apps/spreadsheet_numbers.zp64` | 761 | 758 | -3 | 16476 | 16468 | -8 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_static.zp64` | 249 | 243 | -6 | 13541 | 13157 | -384 |
| `tests/fixtures/emu/lang/pass/optimization_reference/literal_pointer_io.zp64` | 176 | 170 | -6 | 177 | 169 | -8 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_frame_metadata.zp64` | 69 | 66 | -3 | 54 | 50 | -4 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 207 | 195 | -12 | 233 | 217 | -16 |
| `tests/fixtures/emu/lang/pass/parity/calls/function_params_locals.zp64` | 246 | 231 | -15 | 324 | 304 | -20 |
| `tests/fixtures/emu/lang/pass/parity/calls/functions.zp64` | 403 | 397 | -6 | 680 | 672 | -8 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 589 | 586 | -3 | 877 | 873 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/bool_short_circuit.zp64` | 621 | 606 | -15 | 602 | 582 | -20 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 331 | 328 | -3 | 422 | 418 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow.zp64` | 293 | 275 | -18 | 705 | 689 | -16 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow_returns.zp64` | 315 | 312 | -3 | 808 | 804 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/discard_statements.zp64` | 145 | 142 | -3 | 193 | 189 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 708 | 666 | -42 | 978 | 906 | -72 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 466 | 454 | -12 | 873 | 865 | -8 |
| `tests/fixtures/emu/lang/pass/parity/control/switch_payload_captures.zp64` | 383 | 380 | -3 | 665 | 661 | -4 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 256 | 250 | -6 | 331 | 323 | -8 |
| `tests/fixtures/emu/lang/pass/parity/modules/modules.zp64` | 354 | 348 | -6 | 574 | 566 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/assignments.zp64` | 314 | 290 | -24 | 252 | 220 | -32 |
| `tests/fixtures/emu/lang/pass/parity/scalars/basic.zp64` | 123 | 117 | -6 | 99 | 91 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bool.zp64` | 197 | 191 | -6 | 171 | 163 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/char_literals.zp64` | 115 | 109 | -6 | 41 | 33 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1130 | 1112 | -18 | 1166 | 1142 | -24 |
| `tests/fixtures/emu/lang/pass/parity/scalars/expressions.zp64` | 383 | 380 | -3 | 571 | 567 | -4 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 529 | 502 | -27 | 735 | 699 | -36 |
| `tests/fixtures/emu/lang/pass/parity/scalars/scalars.zp64` | 319 | 235 | -84 | 216 | 104 | -112 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 903 | 873 | -30 | 1225 | 1185 | -40 |

Common artifacts: 344; changed: 28; PRG delta: -372 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 164 | 183 | +19 | 9,294 | 10,253 | +959 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 159 | +19 | 7,989 | 9,093 | +1,104 | 10 / 4 | 3 / 4 | 6 / 256 |
| nested | 243 | 315 | +72 | 13,157 | 17,206 | +4,049 | 20 / 4 | 5 / 6 | 19 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 183 → 183 | 10253 → 10253 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 164 → 164 | 9294 → 9294 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 159 → 159 | 9093 → 9093 | 4 → 4 | 4 → 4 | 6 → 6 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 315 → 315 | 17206 → 17206 | 4 → 4 | 6 → 6 | 19 → 19 | 256 → 256 |
| nested | static | 249 → 243 | 13541 → 13157 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
