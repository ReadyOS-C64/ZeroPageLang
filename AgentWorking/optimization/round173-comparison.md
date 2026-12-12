# Round 173: unread private static storage

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/abi/imported_callconv.zp64` | 60 | 59 | -1 | 57 | 57 | 0 |
| `tests/fixtures/emu/lang/pass/apps/spreadsheet_numbers.zp64` | 758 | 757 | -1 | 16468 | 16468 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_static.zp64` | 243 | 241 | -2 | 13157 | 13157 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/literal_pointer_io.zp64` | 170 | 168 | -2 | 169 | 169 | 0 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_frame_metadata.zp64` | 66 | 65 | -1 | 50 | 50 | 0 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 195 | 191 | -4 | 217 | 217 | 0 |
| `tests/fixtures/emu/lang/pass/parity/calls/function_params_locals.zp64` | 231 | 226 | -5 | 304 | 304 | 0 |
| `tests/fixtures/emu/lang/pass/parity/calls/functions.zp64` | 397 | 396 | -1 | 672 | 672 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 586 | 585 | -1 | 873 | 873 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/bool_short_circuit.zp64` | 606 | 605 | -1 | 582 | 582 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 328 | 327 | -1 | 418 | 418 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow.zp64` | 275 | 273 | -2 | 689 | 689 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow_returns.zp64` | 312 | 311 | -1 | 804 | 803 | -1 |
| `tests/fixtures/emu/lang/pass/parity/control/discard_statements.zp64` | 142 | 141 | -1 | 189 | 189 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 666 | 653 | -13 | 906 | 906 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 454 | 453 | -1 | 865 | 865 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/switch_payload_captures.zp64` | 380 | 379 | -1 | 661 | 661 | 0 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 250 | 248 | -2 | 323 | 323 | 0 |
| `tests/fixtures/emu/lang/pass/parity/modules/modules.zp64` | 348 | 347 | -1 | 566 | 566 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/assignments.zp64` | 290 | 286 | -4 | 220 | 220 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/basic.zp64` | 117 | 115 | -2 | 91 | 91 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bool.zp64` | 191 | 189 | -2 | 163 | 163 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/char_literals.zp64` | 109 | 108 | -1 | 33 | 33 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1112 | 1106 | -6 | 1142 | 1142 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/expressions.zp64` | 380 | 379 | -1 | 567 | 567 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 502 | 498 | -4 | 699 | 699 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/scalars.zp64` | 235 | 207 | -28 | 104 | 104 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 873 | 865 | -8 | 1185 | 1185 | 0 |

Common artifacts: 344; changed: 28; PRG delta: -98 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 164 | 183 | +19 | 9,294 | 10,253 | +959 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 153 | +13 | 7,989 | 8,581 | +592 | 10 / 4 | 3 / 4 | 4 / 256 |
| nested | 241 | 285 | +44 | 13,157 | 15,286 | +2,129 | 18 / 4 | 5 / 6 | 17 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 183 → 183 | 10253 → 10253 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 164 → 164 | 9294 → 9294 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 153 → 153 | 8581 → 8581 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 285 → 285 | 15286 → 15286 | 4 → 4 | 6 → 6 | 17 → 17 | 256 → 256 |
| nested | static | 243 → 241 | 13157 → 13157 | 20 → 18 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
