# Round 170: forward agreed managed scalar load values

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/abi/imported_callconv.zp64` | 64 | 63 | -1 | 63 | 61 | -2 |
| `tests/fixtures/emu/lang/pass/apps/spreadsheet_numbers.zp64` | 772 | 761 | -11 | 16536 | 16476 | -60 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_static.zp64` | 252 | 249 | -3 | 13829 | 13541 | -288 |
| `tests/fixtures/emu/lang/pass/optimization_reference/dead_store_scratch.zp64` | 152 | 149 | -3 | 169 | 163 | -6 |
| `tests/fixtures/emu/lang/pass/optimization_reference/grouped_affine_reduction.zp64` | 653 | 651 | -2 | 14139 | 14129 | -10 |
| `tests/fixtures/emu/lang/pass/optimization_reference/literal_pointer_io.zp64` | 177 | 176 | -1 | 179 | 177 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/local_register_boolean_folds.zp64` | 194 | 193 | -1 | 268 | 266 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/mixed_induction.zp64` | 276 | 275 | -1 | 33660 | 33658 | -2 |
| `tests/fixtures/emu/lang/pass/optimization_reference/word_store_streaming.zp64` | 377 | 376 | -1 | 520 | 518 | -2 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_absolute_alu.zp64` | 844 | 842 | -2 | 1193 | 1189 | -4 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_expression_values.zp64` | 1501 | 1497 | -4 | 2123 | 2115 | -8 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_bridges.zp64` | 626 | 616 | -10 | 4472 | 4452 | -20 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_parameters.zp64` | 385 | 382 | -3 | 758 | 748 | -10 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64` | 806 | 802 | -4 | 1017 | 1009 | -8 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 869 | 854 | -15 | 1057 | 1027 | -30 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_types.zp64` | 1939 | 1921 | -18 | 25054 | 25018 | -36 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_frame_metadata.zp64` | 71 | 69 | -2 | 58 | 54 | -4 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 212 | 207 | -5 | 243 | 233 | -10 |
| `tests/fixtures/emu/lang/pass/parity/calls/function_params_locals.zp64` | 254 | 246 | -8 | 340 | 324 | -16 |
| `tests/fixtures/emu/lang/pass/parity/calls/functions.zp64` | 412 | 403 | -9 | 700 | 680 | -20 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_initializers.zp64` | 258 | 239 | -19 | 201 | 163 | -38 |
| `tests/fixtures/emu/lang/pass/parity/composites/structs.zp64` | 200 | 189 | -11 | 138 | 116 | -22 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 604 | 589 | -15 | 907 | 877 | -30 |
| `tests/fixtures/emu/lang/pass/parity/control/bool_short_circuit.zp64` | 630 | 621 | -9 | 624 | 602 | -22 |
| `tests/fixtures/emu/lang/pass/parity/control/byte_bound_induction.zp64` | 363 | 360 | -3 | 30119 | 30102 | -17 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow.zp64` | 298 | 293 | -5 | 715 | 705 | -10 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow_returns.zp64` | 317 | 315 | -2 | 812 | 808 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/discard_statements.zp64` | 147 | 145 | -2 | 197 | 193 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 734 | 708 | -26 | 1044 | 978 | -66 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_syntax.zp64` | 470 | 466 | -4 | 889 | 873 | -16 |
| `tests/fixtures/emu/lang/pass/parity/control/switch_payload_captures.zp64` | 404 | 383 | -21 | 716 | 665 | -51 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 262 | 256 | -6 | 343 | 331 | -12 |
| `tests/fixtures/emu/lang/pass/parity/modules/modules.zp64` | 365 | 354 | -11 | 598 | 574 | -24 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optionals_scalars.zp64` | 1045 | 967 | -78 | 1399 | 1244 | -155 |
| `tests/fixtures/emu/lang/pass/parity/scalars/assignments.zp64` | 342 | 314 | -28 | 308 | 252 | -56 |
| `tests/fixtures/emu/lang/pass/parity/scalars/basic.zp64` | 125 | 123 | -2 | 103 | 99 | -4 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bool.zp64` | 205 | 197 | -8 | 187 | 171 | -16 |
| `tests/fixtures/emu/lang/pass/parity/scalars/char_literals.zp64` | 116 | 115 | -1 | 43 | 41 | -2 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1165 | 1130 | -35 | 1243 | 1166 | -77 |
| `tests/fixtures/emu/lang/pass/parity/scalars/expressions.zp64` | 389 | 383 | -6 | 583 | 571 | -12 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 549 | 529 | -20 | 776 | 735 | -41 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 573 | 537 | -36 | 655 | 583 | -72 |
| `tests/fixtures/emu/lang/pass/parity/scalars/scalars.zp64` | 339 | 319 | -20 | 256 | 216 | -40 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 945 | 903 | -42 | 1313 | 1225 | -88 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 432 | 421 | -11 | 545 | 525 | -20 |

Common artifacts: 344; changed: 45; PRG delta: -525 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 164 | 183 | +19 | 9,294 | 10,253 | +959 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 159 | +19 | 7,989 | 9,093 | +1,104 | 10 / 4 | 3 / 4 | 6 / 256 |
| nested | 249 | 315 | +66 | 13,541 | 17,206 | +3,665 | 20 / 4 | 5 / 6 | 19 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 183 → 183 | 10253 → 10253 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 164 → 164 | 9294 → 9294 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 159 → 159 | 9093 → 9093 | 4 → 4 | 4 → 4 | 6 → 6 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 315 → 315 | 17206 → 17206 | 4 → 4 | 6 → 6 | 19 → 19 | 256 → 256 |
| nested | static | 252 → 249 | 13829 → 13541 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
