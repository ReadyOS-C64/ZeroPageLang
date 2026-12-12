# round32-before-exact-accepted-round31 → round32-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/22_pointer_indexing.zp64` | 1413 | 1447 | +34 | 11944 | 11973 | 29 |
| `examples/small/33_reu_copy_smoke.zp64` | 951 | 1033 | +82 | 9364 | 9472 | 108 |
| `examples/small/36_far_reu_arena.zp64` | 1335 | 1409 | +74 | 9862 | 9945 | 83 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_active_index_chain.zp64` | 936 | 1003 | +67 | 11980 | 12394 | 414 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_page_cross_copy.zp64` | 854 | 890 | +36 | 707601 | 707064 | -537 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_wide_index_rebase.zp64` | 1278 | 1324 | +46 | 710742 | 709774 | -968 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_active_index_chain.zp64` | 935 | 1003 | +68 | 11992 | 12334 | 342 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_page_cross_copy.zp64` | 868 | 908 | +40 | 675879 | 680233 | 4354 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_wide_index_rebase.zp64` | 1266 | 1320 | +54 | 681398 | 683087 | 1689 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_active_index_chain.zp64` | 955 | 1003 | +48 | 11935 | 12334 | 399 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_page_cross_copy.zp64` | 881 | 908 | +27 | 679858 | 680233 | 375 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_wide_index_rebase.zp64` | 1279 | 1320 | +41 | 682640 | 683087 | 447 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_arena.zp64` | 1691 | 1825 | +134 | 3562 | 3742 | 180 |
| `tests/fixtures/emu/lang/pass/parity/abi/raw_reu_runtime.zp64` | 794 | 915 | +121 | 2199 | 2361 | 162 |
| `tests/fixtures/emu/lang/pass/parity/pointers/many_item_pointers.zp64` | 2763 | 2860 | +97 | 4558 | 4690 | 132 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointer_edges.zp64` | 827 | 873 | +46 | 1044 | 1100 | 56 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointers.zp64` | 811 | 885 | +74 | 1093 | 1185 | 92 |
| `tests/fixtures/emu/lang/pass/parity/pointers/volatile_mmio.zp64` | 206 | 226 | +20 | 236 | 258 | 22 |

Common artifacts: 288; changed: 18; PRG delta: +1109 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
