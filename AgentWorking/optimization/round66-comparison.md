# round66-before-exact-accepted-round65-with-local-folds → round66-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 4058 | 4050 | -8 | 535769 | 533380 | -2389 |
| `tests/fixtures/emu/lang/pass/optimization_reference/local_register_boolean_folds.zp64` | 237 | 223 | -14 | 371 | 346 | -25 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_odd_constant_multiply.zp64` | 1597 | 1591 | -6 | 7794 | 7770 | -24 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_short_scalar_calls.zp64` | 488 | 486 | -2 | 1579 | 1575 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_odd_constant_multiply.zp64` | 1499 | 1493 | -6 | 7797 | 7773 | -24 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 477 | 475 | -2 | 1989 | 1985 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 3743 | 3735 | -8 | 520357 | 519593 | -764 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_odd_constant_multiply.zp64` | 1538 | 1532 | -6 | 7655 | 7631 | -24 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_short_scalar_calls.zp64` | 543 | 541 | -2 | 1682 | 1678 | -4 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_tictactoe_core.zp64` | 4069 | 4061 | -8 | 534719 | 532203 | -2516 |
| `tests/fixtures/emu/lang/pass/parity/pointers/pointer_struct_address_optimization.zp64` | 661 | 659 | -2 | 906 | 902 | -4 |
| `tests/fixtures/emu/lang/pass/parity/scalars/bitwise_shifts.zp64` | 1504 | 1472 | -32 | 2962 | 2897 | -65 |
| `tests/fixtures/emu/lang/pass/parity/scalars/operator_precedence_extra.zp64` | 738 | 726 | -12 | 944 | 920 | -24 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64` | 1315 | 1309 | -6 | 1868 | 1856 | -12 |

Common artifacts: 300; changed: 14; PRG delta: -114 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
