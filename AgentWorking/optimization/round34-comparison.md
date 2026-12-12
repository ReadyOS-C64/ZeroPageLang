# round34-before-exact-accepted-round33 → round34-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/22_pointer_indexing.zp64` | 1413 | 1343 | -70 | 11944 | 11800 | -144 |
| `examples/small/23_as_casts.zp64` | 1176 | 1141 | -35 | 10613 | 10571 | -42 |
| `examples/small/34_near_heap_arena.zp64` | 981 | 961 | -20 | 10094 | 10071 | -23 |
| `examples/small/35_fixed_heap_blocks.zp64` | 1243 | 1223 | -20 | 11277 | 11250 | -27 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_active_index_chain.zp64` | 936 | 931 | -5 | 11980 | 11926 | -54 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_page_cross_copy.zp64` | 854 | 824 | -30 | 707601 | 665859 | -41742 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_wide_index_rebase.zp64` | 1278 | 1208 | -70 | 710742 | 669758 | -40984 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_active_index_chain.zp64` | 955 | 952 | -3 | 11935 | 11899 | -36 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_page_cross_copy.zp64` | 881 | 863 | -18 | 679858 | 652030 | -27828 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_wide_index_rebase.zp64` | 1279 | 1237 | -42 | 682640 | 656000 | -26640 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_active_index_chain.zp64` | 955 | 952 | -3 | 11935 | 11899 | -36 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_page_cross_copy.zp64` | 881 | 863 | -18 | 679858 | 652030 | -27828 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_wide_index_rebase.zp64` | 1279 | 1237 | -42 | 682640 | 656000 | -26640 |
| `tests/fixtures/emu/lang/pass/parity/abi/fixed_heap_blocks.zp64` | 1061 | 1051 | -10 | 1843 | 1831 | -12 |
| `tests/fixtures/emu/lang/pass/parity/abi/near_heap_arena.zp64` | 730 | 715 | -15 | 1123 | 1105 | -18 |
| `tests/fixtures/emu/lang/pass/parity/pointers/many_item_pointers.zp64` | 2763 | 2563 | -200 | 4558 | 4301 | -257 |
| `tests/fixtures/emu/lang/pass/parity/pointers/volatile_pointer_indexing.zp64` | 663 | 598 | -65 | 898 | 820 | -78 |
| `tests/fixtures/emu/lang/pass/parity/scalars/as_casts.zp64` | 647 | 637 | -10 | 695 | 683 | -12 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 477 | 457 | -20 | 583 | 559 | -24 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_shifts.zp64` | 3250 | 3230 | -20 | 12024 | 11930 | -94 |

Common artifacts: 288; changed: 20; PRG delta: -716 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
