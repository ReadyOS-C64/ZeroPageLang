# round33-before-exact-accepted-round32 → round33-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/22_pointer_indexing.zp64` | 1447 | 1413 | -34 | 11973 | 11944 | -29 |
| `examples/small/33_reu_copy_smoke.zp64` | 1033 | 951 | -82 | 9472 | 9364 | -108 |
| `examples/small/36_far_reu_arena.zp64` | 1409 | 1335 | -74 | 9945 | 9862 | -83 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_active_index_chain.zp64` | 1003 | 936 | -67 | 12394 | 11980 | -414 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_page_cross_copy.zp64` | 890 | 854 | -36 | 707064 | 707601 | 537 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_wide_index_rebase.zp64` | 1324 | 1278 | -46 | 709774 | 710742 | 968 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_active_index_chain.zp64` | 1003 | 955 | -48 | 12334 | 11935 | -399 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_page_cross_copy.zp64` | 908 | 881 | -27 | 680233 | 679858 | -375 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_wide_index_rebase.zp64` | 1320 | 1279 | -41 | 683087 | 682640 | -447 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_active_index_chain.zp64` | 1003 | 955 | -48 | 12334 | 11935 | -399 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_page_cross_copy.zp64` | 908 | 881 | -27 | 680233 | 679858 | -375 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_wide_index_rebase.zp64` | 1320 | 1279 | -41 | 683087 | 682640 | -447 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_arena.zp64` | 1825 | 1691 | -134 | 3742 | 3562 | -180 |
| `tests/fixtures/emu/lang/pass/parity/abi/raw_reu_runtime.zp64` | 915 | 794 | -121 | 2361 | 2199 | -162 |
| `tests/fixtures/emu/lang/pass/parity/pointers/many_item_pointers.zp64` | 2860 | 2763 | -97 | 4690 | 4558 | -132 |
| `tests/fixtures/emu/lang/pass/parity/pointers/scalar_pointer_edges.zp64` | 873 | 827 | -46 | 1100 | 1044 | -56 |
| `tests/fixtures/emu/lang/pass/parity/pointers/struct_pointers.zp64` | 885 | 811 | -74 | 1185 | 1093 | -92 |
| `tests/fixtures/emu/lang/pass/parity/pointers/volatile_mmio.zp64` | 226 | 206 | -20 | 258 | 236 | -22 |

Common artifacts: 288; changed: 18; PRG delta: -1063 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
