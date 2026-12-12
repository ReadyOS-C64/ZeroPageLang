# Rounds 137–141: same-source resumed optimization work

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/27_stack_main_border.zp64` | 174 | 109 | -65 | 400 | 260 | -140 |
| `examples/small/28_static_calls_stack_helper.zp64` | 140 | 132 | -8 | 166 | 151 | -15 |
| `examples/small/30_stack_main_calls_static_helper.zp64` | 214 | 172 | -42 | 247 | 200 | -47 |
| `examples/small/31_stack_calls_stack_helper.zp64` | 260 | 210 | -50 | 349 | 287 | -62 |
| `examples/small/32_stack_recursive_border.zp64` | 345 | 295 | -50 | 1112 | 1001 | -111 |
| `tests/fixtures/emu/lang/pass/abi/imported_callconv.zp64` | 111 | 103 | -8 | 121 | 106 | -15 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 269 | 245 | -24 | 16325 | 15086 | -1239 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 256 | 244 | -12 | 18701 | 17357 | -1344 |
| `tests/fixtures/emu/lang/pass/parity/abi/software_stack_main.zp64` | 503 | 417 | -86 | 1504 | 1308 | -196 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 1214 | 1158 | -56 | 2749 | 2491 | -258 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64` | 661 | 644 | -17 | 1117 | 1073 | -44 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 552 | 498 | -54 | 832 | 758 | -74 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_compact_exact_fit.zp64` | 346 | 302 | -44 | 489 | 442 | -47 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_exact_fit.zp64` | 346 | 302 | -44 | 491 | 444 | -47 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_recursion.zp64` | 1146 | 1072 | -74 | 4624 | 4303 | -321 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1561 | 1511 | -50 | 2483 | 2376 | -107 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 1002 | 954 | -48 | 1369 | 1308 | -61 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_exact_fit.zp64` | 283 | 283 | +0 | 502 | 484 | -18 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 373 | 348 | -25 | 493 | 444 | -49 |

Common artifacts: 321; changed: 19; PRG delta: -757 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/parity/abi/stack_byte_direct_math.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_compact_word_exact_page_fit.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_math_scratch_widths.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_word_page_math.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 245 | +75 | 9,412 | 15,086 | +5,674 | 7 / 4 | 5 / 4 | 4 / 256 |
| leaf | 168 | 244 | +76 | 10,045 | 17,357 | +7,312 | 10 / 4 | 3 / 4 | 7 / 256 |
| nested | 290 | 540 | +250 | 16,046 | 38,190 | +22,144 | 20 / 4 | 5 / 6 | 20 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 269 → 245 | 16325 → 15086 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 256 → 244 | 18701 → 17357 | 4 → 4 | 4 → 4 | 7 → 7 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 540 → 540 | 38190 → 38190 | 4 → 4 | 6 → 6 | 21 → 20 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
