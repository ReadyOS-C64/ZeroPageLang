# Round 138: direct private stack byte arithmetic

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/27_stack_main_border.zp64` | 125 | 109 | -16 | 350 | 260 | -90 |
| `examples/small/28_static_calls_stack_helper.zp64` | 140 | 132 | -8 | 166 | 151 | -15 |
| `examples/small/31_stack_calls_stack_helper.zp64` | 218 | 210 | -8 | 302 | 287 | -15 |
| `examples/small/32_stack_recursive_border.zp64` | 303 | 295 | -8 | 1061 | 1001 | -60 |
| `tests/fixtures/emu/lang/pass/abi/imported_callconv.zp64` | 111 | 103 | -8 | 121 | 106 | -15 |
| `tests/fixtures/emu/lang/pass/parity/abi/software_stack_main.zp64` | 457 | 417 | -40 | 1462 | 1308 | -154 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_byte_direct_math.zp64` | 700 | 636 | -64 | 1040 | 903 | -137 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 1214 | 1158 | -56 | 2749 | 2525 | -224 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_recursion.zp64` | 1104 | 1072 | -32 | 4573 | 4303 | -270 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1519 | 1511 | -8 | 2436 | 2376 | -60 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 373 | 365 | -8 | 493 | 478 | -15 |

Common artifacts: 322; changed: 11; PRG delta: -256 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 269 | +99 | 9,412 | 16,325 | +6,913 | 7 / 4 | 5 / 4 | 4 / 256 |
| leaf | 168 | 256 | +88 | 10,045 | 18,701 | +8,656 | 10 / 4 | 3 / 4 | 7 / 256 |
| nested | 290 | 540 | +250 | 16,046 | 38,190 | +22,144 | 20 / 4 | 5 / 6 | 21 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 269 → 269 | 16325 → 16325 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 256 → 256 | 18701 → 18701 | 4 → 4 | 4 → 4 | 7 → 7 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 540 → 540 | 38190 → 38190 | 4 → 4 | 6 → 6 | 21 → 21 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
