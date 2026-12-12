# round49-before-exact-accepted-round48 → round49-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_relations.zp64` | 1860 | 1850 | -10 | 24366 | 23537 | -829 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_page_cross_copy.zp64` | 770 | 760 | -10 | 579261 | 567706 | -11555 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_wide_index_rebase.zp64` | 1113 | 1103 | -10 | 587574 | 583739 | -3835 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_relations.zp64` | 1820 | 1810 | -10 | 23566 | 22726 | -840 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_page_cross_copy.zp64` | 809 | 799 | -10 | 565432 | 553877 | -11555 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_wide_index_rebase.zp64` | 1157 | 1147 | -10 | 576640 | 572805 | -3835 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_relations.zp64` | 1839 | 1829 | -10 | 24201 | 23361 | -840 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_page_cross_copy.zp64` | 809 | 799 | -10 | 565432 | 553877 | -11555 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_wide_index_rebase.zp64` | 1157 | 1147 | -10 | 576640 | 572805 | -3835 |
| `tests/fixtures/emu/lang/pass/parity/control/control_flow.zp64` | 309 | 303 | -6 | 756 | 720 | -36 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_condition_branches.zp64` | 698 | 688 | -10 | 141397 | 137563 | -3834 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_byte.zp64` | 634 | 624 | -10 | 1491411 | 1487576 | -3835 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_immediate_arithmetic.zp64` | 690 | 680 | -10 | 40525 | 36690 | -3835 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_stack_cleanup.zp64` | 451 | 441 | -10 | 42818 | 38983 | -3835 |

Common artifacts: 291; changed: 14; PRG delta: -136 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
