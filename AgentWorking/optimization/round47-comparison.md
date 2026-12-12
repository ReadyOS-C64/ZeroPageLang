# round47-before-exact-accepted-round46 → round47-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/39_far_reu_materialize_range.zp64` | 2350 | 2314 | -36 | 12218 | 10643 | -1575 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_bounded_reduction.zp64` | 1215 | 1111 | -104 | 146087 | 30861 | -115226 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_odd_constant_multiply.zp64` | 1635 | 1597 | -38 | 31457 | 7794 | -23663 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_bounded_reduction.zp64` | 1203 | 1125 | -78 | 129759 | 30501 | -99258 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_odd_constant_multiply.zp64` | 1513 | 1499 | -14 | 28153 | 7797 | -20356 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_typed_calls.zp64` | 808 | 816 | +8 | 26412 | 18412 | -8000 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_bounded_reduction.zp64` | 1223 | 1144 | -79 | 129869 | 30578 | -99291 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_odd_constant_multiply.zp64` | 1543 | 1538 | -5 | 27985 | 7655 | -20330 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_flush.zp64` | 1977 | 1929 | -48 | 4343 | 2753 | -1590 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_range.zp64` | 2442 | 2384 | -58 | 5275 | 3697 | -1578 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_struct_view.zp64` | 1900 | 1899 | -1 | 4049 | 3464 | -585 |
| `tests/fixtures/emu/lang/pass/parity/scalars/multiplication.zp64` | 1448 | 1447 | -1 | 12547 | 11987 | -560 |

Common artifacts: 291; changed: 12; PRG delta: -454 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
