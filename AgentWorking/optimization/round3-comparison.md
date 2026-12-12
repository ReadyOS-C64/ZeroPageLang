# round3-before → round3-after

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/repeated_hello_buffered_balanced.zp64` | 1836 | 1814 | -22 | — | — | — |
| `examples/repeated_hello_buffered_highlevel.zp64` | 2247 | 2225 | -22 | — | — | — |
| `examples/small/15_array_lookup.zp64` | 1129 | 1107 | -22 | 12117 | 12081 | -36 |
| `examples/small/19_enum_struct_game.zp64` | 1578 | 1570 | -8 | 17276 | 17214 | -62 |
| `examples/small/20_struct_value_helpers.zp64` | 1781 | 1773 | -8 | 21622 | 21616 | -6 |
| `examples/small/22_pointer_indexing.zp64` | 1554 | 1538 | -16 | 12120 | 12091 | -29 |
| `examples/small/38_far_reu_materialize_flush.zp64` | 2200 | 2162 | -38 | 11223 | 11144 | -79 |
| `examples/small/39_far_reu_materialize_range.zp64` | 2493 | 2455 | -38 | 12680 | 12660 | -20 |
| `examples/small/95_memory_regions_placement.zp64` | 6162 | 6154 | -8 | 10825 | 10810 | -15 |
| `sampleapps/tictactoe/tictactoe.zp64` | 9866 | 9706 | -160 | — | — | — |
| `sampleapps/tictactoe/tictactoe_idiomatic.zp64` | 9890 | 9730 | -160 | — | — | — |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 6767 | 6695 | -72 | 949154 | 948177 | -977 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_flush.zp64` | 2017 | 1985 | -32 | 4686 | 4636 | -50 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_range.zp64` | 2515 | 2453 | -62 | 5670 | 5616 | -54 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 1139 | 1131 | -8 | 1562 | 1547 | -15 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 1474 | 1414 | -60 | 3176 | 3076 | -100 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 2243 | 2227 | -16 | 11052 | 10948 | -104 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 3239 | 3067 | -172 | 11985 | 11632 | -353 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64` | 1825 | 1785 | -40 | 3045 | 2977 | -68 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1893 | 1863 | -30 | 3683 | 3633 | -50 |
| `tests/fixtures/emu/lang/pass/parity/composites/composite_structs.zp64` | 714 | 690 | -24 | 1827 | 1781 | -46 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_arrays.zp64` | 1244 | 1192 | -52 | 4310 | 4225 | -85 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_initializers.zp64` | 312 | 304 | -8 | 275 | 260 | -15 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 1079 | 1057 | -22 | 2145 | 2110 | -35 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 997 | 897 | -100 | 1681 | 1506 | -175 |
| `tests/fixtures/emu/lang/pass/parity/control/discard_statements.zp64` | 227 | 197 | -30 | 361 | 311 | -50 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 1338 | 1226 | -112 | 2335 | 2150 | -185 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1847 | 1839 | -8 | 3419 | 3404 | -15 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1733 | 1703 | -30 | 2450 | 2385 | -65 |
| `tests/fixtures/emu/lang/pass/parity/control/switch_payload_captures.zp64` | 593 | 501 | -92 | 1007 | 841 | -166 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optional_pointers.zp64` | 926 | 918 | -8 | 1243 | 1228 | -15 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optionals_scalars.zp64` | 1283 | 1227 | -56 | 1653 | 1573 | -80 |
| `tests/fixtures/emu/lang/pass/parity/pointers/many_item_pointers.zp64` | 3124 | 3064 | -60 | 5291 | 5191 | -100 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointer_edges.zp64` | 944 | 914 | -30 | 1213 | 1163 | -50 |
| `tests/fixtures/emu/lang/pass/parity/pointers/volatile_pointer_indexing.zp64` | 721 | 713 | -8 | 979 | 964 | -15 |
| `tests/fixtures/emu/lang/pass/parity/scalars/as_casts.zp64` | 778 | 756 | -22 | 887 | 852 | -35 |
| `tests/fixtures/emu/lang/pass/parity/scalars/assignments.zp64` | 408 | 376 | -32 | 425 | 365 | -60 |
| `tests/fixtures/emu/lang/pass/parity/scalars/basic.zp64` | 209 | 193 | -16 | 248 | 218 | -30 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 2263 | 2241 | -22 | 5930 | 5895 | -35 |
| `tests/fixtures/emu/lang/pass/parity/scalars/expressions.zp64` | 610 | 578 | -32 | 1074 | 1014 | -60 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 794 | 764 | -30 | 1363 | 1313 | -50 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 797 | 775 | -22 | 1008 | 973 | -35 |
| `tests/fixtures/emu/lang/pass/parity/scalars/multiplication.zp64` | 2298 | 2188 | -110 | 32220 | 32045 | -175 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 1313 | 1253 | -60 | 2477 | 2376 | -101 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 1587 | 1521 | -66 | 2368 | 2263 | -105 |
| `tests/fixtures/emu/lang/pass/parity/strings_asm/inline_asm.zp64` | 627 | 619 | -8 | 929 | 914 | -15 |
| `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64` | 933 | 895 | -38 | 1734 | 1669 | -65 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 897 | 875 | -22 | 1634 | 1599 | -35 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_immediate_arithmetic.zp64` | 1172 | 910 | -262 | 86190 | 74280 | -11910 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_struct_copies.zp64` | 777 | 769 | -8 | 5348 | 5303 | -45 |
| `tests/fixtures/emu/smoke/scalars_assignments.zp64` | 545 | 537 | -8 | 7621 | 7351 | -270 |

Common artifacts: 239; changed: 51; PRG delta: -2392 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
