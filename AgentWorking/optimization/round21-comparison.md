# round21-before-policy-checkpoint → round21-private-scalar-parameters

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_active_index_chain.zp64` | 1035 | 1014 | -21 | 12435 | 12459 | 24 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_reduction.zp64` | 1274 | 1254 | -20 | 130382 | 130292 | -90 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_relations.zp64` | 1994 | 1966 | -28 | 25758 | 25076 | -682 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_odd_constant_multiply.zp64` | 1647 | 1592 | -55 | 28463 | 28529 | 66 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_page_cross_copy.zp64` | 920 | 906 | -14 | 680281 | 675498 | -4783 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_short_scalar_calls.zp64` | 698 | 631 | -67 | 2222 | 2496 | 274 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_wide_index_rebase.zp64` | 1405 | 1383 | -22 | 733539 | 731749 | -1790 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_private_aos.zp64` | 1750 | 1735 | -15 | 44974 | 44645 | -329 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_tictactoe_core.zp64` | 5219 | 4885 | -334 | 613485 | 596366 | -17119 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_typed_calls.zp64` | 1002 | 932 | -70 | 27835 | 27500 | -335 |

Common artifacts: 288; changed: 10; PRG delta: -646 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
