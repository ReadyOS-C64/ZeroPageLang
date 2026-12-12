# Round 180: caller-proved private entry loads

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/apps/spreadsheet_numbers.zp64` | 757 | 751 | -6 | 16468 | 16414 | -54 |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 3562 | 3547 | -15 | 427117 | 425589 | -1528 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_static.zp64` | 164 | 161 | -3 | 9294 | 8974 | -320 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_static.zp64` | 233 | 231 | -2 | 12773 | 12677 | -96 |
| `tests/fixtures/emu/lang/pass/optimization_reference/local_register_boolean_folds.zp64` | 177 | 174 | -3 | 250 | 242 | -8 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_reduction.zp64` | 1078 | 1076 | -2 | 28144 | 28128 | -16 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 464 | 455 | -9 | 1483 | 1451 | -32 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_reduction.zp64` | 1111 | 1109 | -2 | 27869 | 27851 | -18 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 519 | 510 | -9 | 1586 | 1554 | -32 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 3611 | 3596 | -15 | 426286 | 424845 | -1441 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 938 | 935 | -3 | 1035 | 1031 | -4 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64` | 1266 | 1230 | -36 | 2143 | 2010 | -133 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1211 | 1202 | -9 | 2150 | 2122 | -28 |
| `tests/fixtures/emu/lang/pass/parity/composites/composite_structs.zp64` | 462 | 456 | -6 | 1015 | 971 | -44 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 400 | 397 | -3 | 1003 | 975 | -28 |
| `tests/fixtures/emu/lang/pass/parity/composites/enums.zp64` | 392 | 386 | -6 | 434 | 414 | -20 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 906 | 904 | -2 | 1549 | 1547 | -2 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_values.zp64` | 540 | 537 | -3 | 940 | 929 | -11 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 581 | 572 | -9 | 869 | 859 | -10 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 327 | 321 | -6 | 418 | 410 | -8 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1073 | 1070 | -3 | 1780 | 1776 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1182 | 1176 | -6 | 1470 | 1455 | -15 |
| `tests/fixtures/emu/lang/pass/parity/control/switch_payload_captures.zp64` | 379 | 377 | -2 | 661 | 655 | -6 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 240 | 238 | -2 | 315 | 313 | -2 |
| `tests/fixtures/emu/lang/pass/parity/modules/modules.zp64` | 347 | 345 | -2 | 566 | 564 | -2 |
| `tests/fixtures/emu/lang/pass/parity/pointers/pointer_struct_address_optimization.zp64` | 630 | 627 | -3 | 863 | 859 | -4 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointers.zp64` | 836 | 818 | -18 | 1044 | 1020 | -24 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1360 | 1357 | -3 | 2803 | 2799 | -4 |
| `tests/fixtures/emu/lang/pass/parity/scalars/basic.zp64` | 115 | 112 | -3 | 91 | 83 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1358 | 1352 | -6 | 2632 | 2632 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1106 | 1103 | -3 | 1142 | 1134 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 849 | 847 | -2 | 1169 | 1167 | -2 |
| `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64` | 754 | 751 | -3 | 1414 | 1410 | -4 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 669 | 663 | -6 | 1157 | 1130 | -27 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1145 | 1130 | -15 | 1491 | 1471 | -20 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 1538 | 1481 | -57 | 1963 | 1835 | -128 |

Common artifacts: 344; changed: 36; PRG delta: -283 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 161 | 183 | +22 | 8,974 | 10,253 | +1,279 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 153 | +13 | 7,989 | 8,581 | +592 | 10 / 4 | 3 / 4 | 4 / 256 |
| nested | 231 | 284 | +53 | 12,677 | 15,046 | +2,369 | 16 / 4 | 5 / 6 | 17 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 183 → 183 | 10253 → 10253 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 164 → 161 | 9294 → 8974 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 153 → 153 | 8581 → 8581 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 284 → 284 | 15046 → 15046 | 4 → 4 | 6 → 6 | 17 → 17 | 256 → 256 |
| nested | static | 233 → 231 | 12773 → 12677 | 16 → 16 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
