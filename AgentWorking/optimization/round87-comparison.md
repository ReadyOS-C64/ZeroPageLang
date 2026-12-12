# round87-before-exact-accepted-round86 → round87-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_typed_calls.zp64` | 816 | 836 | +20 | 18241 | 16545 | -1696 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_struct_view.zp64` | 1899 | 1925 | +26 | 3464 | 2858 | -606 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zp64` | 2316 | 2342 | +26 | 5993 | 5241 | -752 |
| `tests/fixtures/emu/lang/pass/parity/composites/struct_arrays.zp64` | 1137 | 1163 | +26 | 3732 | 2492 | -1240 |
| `tests/fixtures/emu/lang/pass/parity/scalars/multiplication.zp64` | 1447 | 1473 | +26 | 11897 | 6658 | -5239 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_word.zp64` | 1299 | 1325 | +26 | 68390 | 44326 | -24064 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_general_multiply.zp64` | 3664 | 3690 | +26 | 96588 | 82040 | -14548 |

Common artifacts: 302; changed: 7; PRG delta: +176 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
