# Round 156: available register values

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/apps/spreadsheet_numbers.zp64` | 787 | 772 | -15 | 17304 | 16536 | -768 |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 3567 | 3562 | -5 | 427117 | 427117 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_static.zp64` | 170 | 168 | -2 | 9412 | 9412 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_static.zp64` | 146 | 142 | -4 | 8373 | 8117 | -256 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_static.zp64` | 268 | 252 | -16 | 14789 | 13829 | -960 |
| `tests/fixtures/emu/lang/pass/optimization_reference/affine_reduction.zp64` | 366 | 359 | -7 | 21964 | 21958 | -6 |
| `tests/fixtures/emu/lang/pass/optimization_reference/dead_store_scratch.zp64` | 155 | 152 | -3 | 173 | 169 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/grouped_affine_reduction.zp64` | 659 | 653 | -6 | 14139 | 14139 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/literal_pointer_io.zp64` | 188 | 177 | -11 | 193 | 179 | -14 |
| `tests/fixtures/emu/lang/pass/optimization_reference/local_register_boolean_folds.zp64` | 203 | 194 | -9 | 280 | 268 | -12 |
| `tests/fixtures/emu/lang/pass/optimization_reference/masked_multiply_ranges.zp64` | 458 | 456 | -2 | 2006 | 2006 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_reduction.zp64` | 1085 | 1078 | -7 | 28144 | 28144 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_relations.zp64` | 1747 | 1741 | -6 | 23288 | 23248 | -40 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_odd_constant_multiply.zp64` | 1521 | 1485 | -36 | 6710 | 6464 | -246 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_aos.zp64` | 1726 | 1718 | -8 | 51625 | 51558 | -67 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_soa.zp64` | 1387 | 1386 | -1 | 10791 | 10787 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 468 | 464 | -4 | 1483 | 1483 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/private_leaf_coalescing.zp64` | 244 | 242 | -2 | 4219 | 4219 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_reduction.zp64` | 1099 | 1091 | -8 | 27790 | 27798 | 8 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_relations.zp64` | 1707 | 1700 | -7 | 22520 | 22459 | -61 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_odd_constant_multiply.zp64` | 1412 | 1402 | -10 | 6569 | 6569 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_aos.zp64` | 1666 | 1657 | -9 | 45593 | 45528 | -65 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 457 | 455 | -2 | 1894 | 1894 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_private_aos.zp64` | 1656 | 1647 | -9 | 43778 | 43714 | -64 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 3290 | 3285 | -5 | 413786 | 413786 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/word_store_streaming.zp64` | 400 | 377 | -23 | 550 | 520 | -30 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_reduction.zp64` | 1118 | 1111 | -7 | 27869 | 27869 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_relations.zp64` | 1726 | 1720 | -6 | 23126 | 23076 | -50 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_odd_constant_multiply.zp64` | 1448 | 1410 | -38 | 6432 | 6166 | -266 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_aos.zp64` | 1666 | 1657 | -9 | 45593 | 45528 | -65 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 523 | 519 | -4 | 1586 | 1586 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 3616 | 3611 | -5 | 426591 | 426286 | -305 |
| `tests/fixtures/emu/lang/pass/parity/abi/fixed_heap_blocks.zp64` | 1017 | 1015 | -2 | 1808 | 1808 | 0 |
| `tests/fixtures/emu/lang/pass/parity/abi/near_heap_arena.zp64` | 695 | 693 | -2 | 1101 | 1101 | 0 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_frame_metadata.zp64` | 73 | 71 | -2 | 62 | 58 | -4 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 955 | 938 | -17 | 1061 | 1035 | -26 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 589 | 586 | -3 | 1012 | 1012 | 0 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1496 | 1486 | -10 | 4838 | 4820 | -18 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64` | 1276 | 1266 | -10 | 2155 | 2143 | -12 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1218 | 1211 | -7 | 2156 | 2150 | -6 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_struct_extra.zp64` | 496 | 494 | -2 | 911 | 909 | -2 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_initializers.zp64` | 266 | 258 | -8 | 213 | 201 | -12 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_values.zp64` | 542 | 540 | -2 | 930 | 940 | 10 |
| `tests/fixtures/emu/lang/pass/parity/composites/structs.zp64` | 202 | 200 | -2 | 142 | 138 | -4 |
| `tests/fixtures/emu/lang/pass/parity/comptime/layout_builtins.zp64` | 439 | 433 | -6 | 283 | 277 | -6 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 617 | 608 | -9 | 922 | 911 | -11 |
| `tests/fixtures/emu/lang/pass/parity/control/byte_bound_induction.zp64` | 366 | 363 | -3 | 30119 | 30119 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 747 | 736 | -11 | 1062 | 1046 | -16 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1076 | 1073 | -3 | 1779 | 1780 | 1 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1188 | 1184 | -4 | 1473 | 1472 | -1 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 264 | 262 | -2 | 347 | 343 | -4 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optionals_scalars.zp64` | 1050 | 1045 | -5 | 1405 | 1399 | -6 |
| `tests/fixtures/emu/lang/pass/parity/pointers/pointer_struct_address_optimization.zp64` | 632 | 630 | -2 | 863 | 863 | 0 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointers.zp64` | 839 | 836 | -3 | 1044 | 1044 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/assignments.zp64` | 343 | 342 | -1 | 308 | 308 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1397 | 1364 | -33 | 2696 | 2640 | -56 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bool.zp64` | 206 | 205 | -1 | 189 | 187 | -2 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1187 | 1165 | -22 | 1270 | 1243 | -27 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 556 | 549 | -7 | 782 | 776 | -6 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 578 | 575 | -3 | 659 | 657 | -2 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 683 | 673 | -10 | 838 | 830 | -8 |
| `tests/fixtures/emu/lang/pass/parity/scalars/scalars.zp64` | 343 | 339 | -4 | 256 | 256 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 984 | 947 | -37 | 1351 | 1315 | -36 |
| `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64` | 784 | 754 | -30 | 1465 | 1414 | -51 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64` | 676 | 675 | -1 | 134744 | 134744 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 770 | 768 | -2 | 34750 | 34702 | -48 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1208 | 1145 | -63 | 1581 | 1491 | -90 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 435 | 432 | -3 | 547 | 545 | -2 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_immediate_arithmetic.zp64` | 646 | 640 | -6 | 36638 | 36634 | -4 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64` | 409 | 388 | -21 | 32667 | 29522 | -3145 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_struct_copies.zp64` | 656 | 655 | -1 | 5031 | 5031 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 1549 | 1538 | -11 | 1976 | 1963 | -13 |

Common artifacts: 339; changed: 72; PRG delta: -657 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 168 | 186 | +18 | 9,412 | 10,653 | +1,241 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 142 | 188 | +46 | 8,117 | 11,405 | +3,288 | 10 / 4 | 3 / 4 | 6 / 256 |
| nested | 252 | 423 | +171 | 13,829 | 25,133 | +11,304 | 20 / 4 | 5 / 6 | 19 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 186 → 186 | 10653 → 10653 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 170 → 168 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 188 → 188 | 11405 → 11405 | 4 → 4 | 4 → 4 | 6 → 6 | 256 → 256 |
| leaf | static | 146 → 142 | 8373 → 8117 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 423 → 423 | 25133 → 25133 | 4 → 4 | 6 → 6 | 19 → 19 | 256 → 256 |
| nested | static | 268 → 252 | 14789 → 13829 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
