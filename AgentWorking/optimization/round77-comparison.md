# round77-before-exact-accepted-round76 → round77-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/dead_store_scratch.zp64` | 189 | 189 | +0 | 243 | 231 | -12 |
| `tests/fixtures/emu/lang/pass/optimization_reference/literal_pointer_io.zp64` | 243 | 243 | +0 | 289 | 286 | -3 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_odd_constant_multiply.zp64` | 1557 | 1557 | +0 | 7075 | 6844 | -231 |
| `tests/fixtures/emu/lang/pass/optimization_reference/oscar64_records_soa.zp64` | 1446 | 1446 | +0 | 11061 | 10917 | -144 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_odd_constant_multiply.zp64` | 1448 | 1448 | +0 | 6862 | 6715 | -147 |
| `tests/fixtures/emu/lang/pass/optimization_reference/scalars_oscar64_records_soa.zp64` | 1389 | 1389 | +0 | 10673 | 10529 | -144 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_odd_constant_multiply.zp64` | 1484 | 1484 | +0 | 6732 | 6585 | -147 |
| `tests/fixtures/emu/lang/pass/optimization_reference/zero_page_oscar64_records_soa.zp64` | 1389 | 1389 | +0 | 10673 | 10529 | -144 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_range.zp64` | 2379 | 2379 | +0 | 3694 | 3688 | -6 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/arrays.zp64` | 962 | 962 | +0 | 1074 | 1071 | -3 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/for_loops.zp64` | 1603 | 1603 | +0 | 4980 | 4971 | -9 |
| `tests/fixtures/emu/lang/pass/parity/optionals/optional_pointers.zp64` | 780 | 780 | +0 | 1072 | 1069 | -3 |
| `tests/fixtures/emu/lang/pass/parity/pointers/pointer_struct_address_optimization.zp64` | 659 | 659 | +0 | 902 | 896 | -6 |

Common artifacts: 301; changed: 13; PRG delta: +0 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
