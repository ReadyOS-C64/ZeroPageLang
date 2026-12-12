# round26-before-exact-accepted-round25 → round26-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/05_struct_fields.zp64` | 477 | 475 | -2 | 7057 | 7057 | 0 |
| `examples/small/06_module_main.zp64` | 548 | 546 | -2 | 7087 | 7087 | 0 |
| `examples/small/08_assignment_math.zp64` | 508 | 506 | -2 | 7049 | 7049 | 0 |
| `examples/small/21_pointer_mmio.zp64` | 1014 | 1012 | -2 | 9660 | 9660 | 0 |
| `examples/small/22_pointer_indexing.zp64` | 1422 | 1418 | -4 | 11948 | 11948 | 0 |
| `examples/small/33_reu_copy_smoke.zp64` | 973 | 971 | -2 | 9388 | 9388 | 0 |
| `examples/small/36_far_reu_arena.zp64` | 1355 | 1353 | -2 | 9882 | 9882 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_active_index_chain.zp64` | 987 | 985 | -2 | 12062 | 12062 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_reduction.zp64` | 1250 | 1248 | -2 | 146170 | 146170 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_relations.zp64` | 1984 | 1978 | -6 | 25639 | 25639 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_odd_constant_multiply.zp64` | 1735 | 1733 | -2 | 31622 | 31622 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_page_cross_copy.zp64` | 877 | 871 | -6 | 707643 | 707643 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 541 | 539 | -2 | 1671 | 1671 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_wide_index_rebase.zp64` | 1320 | 1316 | -4 | 730988 | 730988 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_active_index_chain.zp64` | 964 | 962 | -2 | 12099 | 12099 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_reduction.zp64` | 1224 | 1222 | -2 | 129854 | 129854 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_relations.zp64` | 1922 | 1916 | -6 | 24743 | 24743 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_odd_constant_multiply.zp64` | 1564 | 1562 | -2 | 28239 | 28239 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_page_cross_copy.zp64` | 884 | 878 | -6 | 675915 | 675915 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 515 | 513 | -2 | 2163 | 2163 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_wide_index_rebase.zp64` | 1305 | 1301 | -4 | 701641 | 701641 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_private_aos.zp64` | 1723 | 1721 | -2 | 44163 | 44163 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_active_index_chain.zp64` | 987 | 985 | -2 | 12084 | 12084 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_reduction.zp64` | 1247 | 1245 | -2 | 129988 | 129988 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_relations.zp64` | 1943 | 1937 | -6 | 25384 | 25384 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_odd_constant_multiply.zp64` | 1601 | 1599 | -2 | 28101 | 28101 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_page_cross_copy.zp64` | 898 | 892 | -6 | 679900 | 679900 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 594 | 592 | -2 | 1908 | 1908 | 0 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_wide_index_rebase.zp64` | 1321 | 1317 | -4 | 703654 | 703654 | 0 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_arena.zp64` | 1725 | 1723 | -2 | 3602 | 3602 | 0 |
| `tests/fixtures/emu/lang/pass/parity/abi/raw_reu_runtime.zp64` | 825 | 823 | -2 | 2235 | 2235 | 0 |
| `tests/fixtures/emu/lang/pass/parity/calls/broad_language_parity_extra.zp64` | 1383 | 1379 | -4 | 2378 | 2378 | 0 |
| `tests/fixtures/emu/lang/pass/parity/calls/functions.zp64` | 465 | 463 | -2 | 754 | 754 | 0 |
| `tests/fixtures/emu/lang/pass/parity/composites/enums.zp64` | 454 | 452 | -2 | 492 | 492 | 0 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 957 | 951 | -6 | 1718 | 1718 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/bool_short_circuit.zp64` | 794 | 792 | -2 | 713 | 713 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 387 | 385 | -2 | 479 | 479 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/loops_calls_conditions_extra.zp64` | 1301 | 1293 | -8 | 2001 | 2001 | 0 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1335 | 1333 | -2 | 1650 | 1650 | 0 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 326 | 324 | -2 | 414 | 414 | 0 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optional_pointers.zp64` | 852 | 848 | -4 | 1127 | 1127 | 0 |
| `tests/fixtures/emu/lang/pass/parity/pointers/pointer_struct_address_optimization.zp64` | 675 | 673 | -2 | 916 | 916 | 0 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointer_edges.zp64` | 845 | 841 | -4 | 1058 | 1058 | 0 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointers.zp64` | 877 | 875 | -2 | 1080 | 1080 | 0 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointers.zp64` | 829 | 827 | -2 | 1107 | 1107 | 0 |
| `tests/fixtures/emu/lang/pass/parity/pointers/volatile_mmio.zp64` | 215 | 213 | -2 | 242 | 242 | 0 |
| `tests/fixtures/emu/lang/pass/parity/pointers/volatile_pointer_indexing.zp64` | 672 | 668 | -4 | 902 | 902 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/expressions.zp64` | 417 | 415 | -2 | 611 | 611 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 623 | 621 | -2 | 854 | 854 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 818 | 816 | -2 | 986 | 986 | 0 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 1047 | 1043 | -4 | 1441 | 1441 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_call_byte_widening.zp64` | 341 | 339 | -2 | 960 | 960 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_word_boundaries.zp64` | 906 | 902 | -4 | 37786 | 37786 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_word.zp64` | 1354 | 1350 | -4 | 69662 | 69662 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1411 | 1409 | -2 | 1942 | 1942 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 484 | 482 | -2 | 587 | 587 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_general_multiply.zp64` | 4006 | 4004 | -2 | 98123 | 98123 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_pointer_base_reuse.zp64` | 1215 | 1211 | -4 | 2132 | 2132 | 0 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_struct_copies.zp64` | 712 | 710 | -2 | 5105 | 5105 | 0 |
| `tests/fixtures/emu/smoke/c64_builtins.zp64` | 865 | 863 | -2 | 8968 | 8968 | 0 |
| `tests/fixtures/emu/smoke/functions_calls.zp64` | 386 | 384 | -2 | 6949 | 6949 | 0 |
| `tests/fixtures/emu/smoke/module_main.zp64` | 266 | 264 | -2 | 6744 | 6744 | 0 |
| `tests/fixtures/emu/smoke/nested_calls.zp64` | 720 | 718 | -2 | 7660 | 7660 | 0 |

Common artifacts: 288; changed: 63; PRG delta: -184 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
