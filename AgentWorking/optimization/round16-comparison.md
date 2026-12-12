# round16-before-expanded-r15 → round16-after

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/19_enum_struct_game.zp64` | 1462 | 1334 | -128 | 16706 | 16371 | -335 |
| `examples/small/20_struct_value_helpers.zp64` | 1635 | 1611 | -24 | 21140 | 20850 | -290 |
| `examples/small/23_as_casts.zp64` | 1223 | 1181 | -42 | 10661 | 10617 | -44 |
| `examples/small/24_optional_union_event.zp64` | 1306 | 1276 | -30 | 11627 | 11604 | -23 |
| `examples/small/25_struct_array_table.zp64` | 1665 | 1648 | -17 | 29579 | 29531 | -48 |
| `sampleapps/tictactoe/tictactoe.zp64` | 7827 | 7606 | -221 | — | — | — |
| `sampleapps/tictactoe/tictactoe_idiomatic.zp64` | 7992 | 7771 | -221 | — | — | — |
| `tests/fixtures/emu/lang/pass/integration/tictactoe_core.zp64` | 5752 | 5631 | -121 | 647031 | 638759 | -8272 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64` | 1683 | 1470 | -213 | 2844 | 2350 | -494 |
| `tests/fixtures/emu/lang/pass/parity/composites/composite_structs.zp64` | 580 | 542 | -38 | 1343 | 1199 | -144 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_arrays.zp64` | 491 | 467 | -24 | 1324 | 1178 | -146 |
| `tests/fixtures/emu/lang/pass/parity/composites/enum_struct_extra.zp64` | 585 | 547 | -38 | 1246 | 1056 | -190 |
| `tests/fixtures/emu/lang/pass/parity/composites/enums.zp64` | 505 | 469 | -36 | 569 | 512 | -57 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_params_returns.zp64` | 1035 | 1011 | -24 | 1957 | 1790 | -167 |
| `tests/fixtures/emu/lang/pass/parity/pointers/many_item_pointers.zp64` | 2907 | 2904 | -3 | 4733 | 4723 | -10 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointer_in_place_game.zp64` | 1696 | 1680 | -16 | 3240 | 3226 | -14 |
| `tests/fixtures/emu/lang/pass/parity/scalars/as_casts.zp64` | 708 | 668 | -40 | 749 | 719 | -30 |
| `tests/fixtures/emu/lang/pass/parity/unions/tagged_unions.zp64` | 849 | 834 | -15 | 1571 | 1535 | -36 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/for_switch_lowering.zp64` | 802 | 787 | -15 | 1334 | 1322 | -12 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_switch_results.zp64` | 3211 | 1831 | -1380 | 3737 | 2233 | -1504 |

Common artifacts: 256; changed: 20; PRG delta: -2646 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
