# round11-after → round13-final

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/repeated_hello.zp64` | 613 | 577 | -36 | — | — | — |
| `examples/repeated_hello_buffered_balanced.zp64` | 1664 | 1635 | -29 | — | — | — |
| `examples/repeated_hello_buffered_highlevel.zp64` | 1996 | 1912 | -84 | — | — | — |
| `examples/small/03_functions.zp64` | 696 | 686 | -10 | 7139 | 7124 | -15 |
| `examples/small/06_module_main.zp64` | 569 | 559 | -10 | 7123 | 7109 | -14 |
| `examples/small/08_assignment_math.zp64` | 525 | 517 | -8 | 7080 | 7061 | -19 |
| `examples/small/17_for_array_loop.zp64` | 1008 | 987 | -21 | 12731 | 12629 | -102 |
| `examples/small/19_enum_struct_game.zp64` | 1483 | 1465 | -18 | 16902 | 16790 | -112 |
| `examples/small/26_static_abi_metadata.zp64` | 633 | 631 | -2 | 8584 | 8569 | -15 |
| `examples/small/30_stack_main_calls_static_helper.zp64` | 235 | 225 | -10 | 267 | 252 | -15 |
| `sampleapps/tictactoe/tictactoe.zp64` | 7873 | 7842 | -31 | — | — | — |
| `sampleapps/tictactoe/tictactoe_idiomatic.zp64` | 8038 | 8007 | -31 | — | — | — |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 5798 | 5767 | -31 | 726281 | 675543 | -50738 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 2050 | 2040 | -10 | 2996 | 2982 | -14 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 1120 | 1066 | -54 | 1528 | 1428 | -100 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_frame_metadata.zp64` | 84 | 74 | -10 | 77 | 62 | -15 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 1310 | 1230 | -80 | 2648 | 2497 | -151 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/edge_cases_extra.zp64` | 710 | 666 | -44 | 1235 | 1130 | -105 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1912 | 1838 | -74 | 6607 | 6158 | -449 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 2770 | 2661 | -109 | 7201 | 6708 | -493 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1646 | 1635 | -11 | 2768 | 2754 | -14 |
| `tests/fixtures/emu/lang/pass/parity/calls/function_params_locals.zp64` | 360 | 334 | -26 | 508 | 433 | -75 |
| `tests/fixtures/emu/lang/pass/parity/calls/functions.zp64` | 628 | 618 | -10 | 1123 | 958 | -165 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 501 | 491 | -10 | 1387 | 1342 | -45 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 784 | 771 | -13 | 1106 | 1092 | -14 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 415 | 402 | -13 | 541 | 499 | -42 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 942 | 931 | -11 | 1261 | 1247 | -14 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1533 | 1487 | -46 | 1935 | 1865 | -70 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 456 | 422 | -34 | 632 | 542 | -90 |
| `tests/fixtures/emu/lang/pass/parity/modules/modules.zp64` | 544 | 526 | -18 | 941 | 791 | -150 |
| `tests/fixtures/emu/lang/pass/parity/pointers/many_item_pointers.zp64` | 3009 | 2963 | -46 | 4972 | 4873 | -99 |
| `tests/fixtures/emu/lang/pass/parity/pointers/pointer_struct_address_optimization.zp64` | 729 | 711 | -18 | 998 | 964 | -34 |
| `tests/fixtures/emu/lang/pass/parity/pointers/volatile_pointer_indexing.zp64` | 713 | 693 | -20 | 964 | 930 | -34 |
| `tests/fixtures/emu/lang/pass/parity/scalars/assignments.zp64` | 351 | 343 | -8 | 323 | 308 | -15 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 2194 | 1763 | -431 | 5818 | 5046 | -772 |
| `tests/fixtures/emu/lang/pass/parity/scalars/comparisons.zp64` | 1461 | 1429 | -32 | 1752 | 1552 | -200 |
| `tests/fixtures/emu/lang/pass/parity/scalars/expressions.zp64` | 543 | 525 | -18 | 935 | 755 | -180 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 687 | 668 | -19 | 1018 | 914 | -104 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 764 | 724 | -40 | 954 | 829 | -125 |
| `tests/fixtures/emu/lang/pass/parity/scalars/multiplication.zp64` | 1709 | 1687 | -22 | 12883 | 12848 | -35 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 1119 | 934 | -185 | 1587 | 1272 | -315 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 1503 | 1173 | -330 | 2239 | 1609 | -630 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 816 | 806 | -10 | 1424 | 1376 | -48 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_comparison_operands.zp64` | 1751 | 1643 | -108 | 5538 | 4999 | -539 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64` | 904 | 893 | -11 | 174600 | 171017 | -3583 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_byte.zp64` | 751 | 740 | -11 | 1523691 | 1520107 | -3584 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_general_multiply.zp64` | 4058 | 4036 | -22 | 101518 | 100287 | -1231 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_immediate_arithmetic.zp64` | 815 | 788 | -27 | 52677 | 41413 | -11264 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_pointer_alias_barriers.zp64` | 489 | 421 | -68 | 650 | 545 | -105 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_pointer_base_reuse.zp64` | 1646 | 1404 | -242 | 3014 | 2384 | -630 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64` | 514 | 503 | -11 | 49650 | 46066 | -3584 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_value_cleanup.zp64` | 884 | 844 | -40 | 142545 | 128450 | -14095 |
| `tests/fixtures/emu/smoke/c64_builtins.zp64` | 902 | 892 | -10 | 9049 | 9004 | -45 |
| `tests/fixtures/emu/smoke/functions_calls.zp64` | 447 | 437 | -10 | 7062 | 7017 | -45 |
| `tests/fixtures/emu/smoke/module_main.zp64` | 297 | 295 | -2 | 6786 | 6771 | -15 |
| `tests/fixtures/emu/smoke/nested_calls.zp64` | 859 | 849 | -10 | 8027 | 7832 | -195 |

Common artifacts: 250; changed: 56; PRG delta: -2645 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_call_byte_widening.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64, tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_loop_invariants.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
