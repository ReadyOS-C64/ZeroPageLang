# round63-before-exact-accepted-round62-with-private-leaf-coalescing → round63-measured

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/literal_pointer_io.zp64` | 260 | 248 | -12 | 317 | 303 | -14 |
| `tests/fixtures/emu/lang/pass/optimization_reference/private_leaf_coalescing.zp64` | 328 | 298 | -30 | 5785 | 5191 | -594 |

Common artifacts: 297; changed: 2; PRG delta: -42 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
