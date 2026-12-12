# round76-before-exact-accepted-round75 → round76-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/dead_store_scratch.zp64` | 193 | 189 | -4 | 255 | 243 | -12 |
| `tests/fixtures/emu/lang/pass/optimization_reference/literal_pointer_io.zp64` | 247 | 243 | -4 | 301 | 289 | -12 |
| `tests/fixtures/emu/lang/pass/optimization_reference/local_register_boolean_folds.zp64` | 221 | 213 | -8 | 338 | 314 | -24 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_odd_constant_multiply.zp64` | 1577 | 1557 | -20 | 7494 | 7075 | -419 |
| `tests/fixtures/emu/lang/pass/optimization_reference/private_leaf_coalescing.zp64` | 265 | 257 | -8 | 4644 | 4248 | -396 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_odd_constant_multiply.zp64` | 1468 | 1448 | -20 | 7293 | 6862 | -431 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_odd_constant_multiply.zp64` | 1504 | 1484 | -20 | 7145 | 6732 | -413 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 966 | 962 | -4 | 1086 | 1074 | -12 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1607 | 1603 | -4 | 5028 | 4980 | -48 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64` | 1281 | 1277 | -4 | 2170 | 2156 | -14 |
| `tests/fixtures/emu/lang/pass/parity/calls/function_params_locals.zp64` | 258 | 254 | -4 | 352 | 340 | -12 |
| `tests/fixtures/emu/lang/pass/parity/calls/functions.zp64` | 418 | 414 | -4 | 714 | 702 | -12 |
| `tests/fixtures/emu/lang/pass/parity/composites/enums.zp64` | 396 | 392 | -4 | 446 | 434 | -12 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_initializers.zp64` | 270 | 266 | -4 | 225 | 213 | -12 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 922 | 910 | -12 | 1597 | 1561 | -36 |
| `tests/fixtures/emu/lang/pass/parity/comptime/layout_builtins.zp64` | 451 | 443 | -8 | 313 | 289 | -24 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 637 | 617 | -20 | 981 | 922 | -59 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 341 | 333 | -8 | 448 | 424 | -24 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 752 | 748 | -4 | 1074 | 1064 | -10 |
| `tests/fixtures/emu/lang/pass/parity/control/scalar_if_expressions.zp64` | 1215 | 1199 | -16 | 1548 | 1499 | -49 |
| `tests/fixtures/emu/lang/pass/parity/modules/imports_extra.zp64` | 274 | 266 | -8 | 373 | 349 | -24 |
| `tests/fixtures/emu/lang/pass/parity/scalars/basic.zp64` | 129 | 125 | -4 | 115 | 103 | -12 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1470 | 1454 | -16 | 2897 | 2849 | -48 |
| `tests/fixtures/emu/lang/pass/parity/scalars/inferred_locals.zp64` | 572 | 560 | -12 | 822 | 786 | -36 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 599 | 587 | -12 | 705 | 669 | -36 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 713 | 709 | -4 | 908 | 896 | -12 |
| `tests/fixtures/emu/lang/pass/parity/scalars/u16_math.zp64` | 1003 | 995 | -8 | 1387 | 1363 | -24 |
| `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64` | 804 | 792 | -12 | 1511 | 1480 | -31 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1305 | 1233 | -72 | 1848 | 1632 | -216 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64` | 438 | 426 | -12 | 38957 | 32717 | -6240 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_struct_copies.zp64` | 697 | 689 | -8 | 5093 | 5072 | -21 |

Common artifacts: 301; changed: 31; PRG delta: -348 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
