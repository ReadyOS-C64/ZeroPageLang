# Round 164: fold constant private stack pointer updates

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 355 | 342 | -13 | 20277 | 19317 | -960 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 878 | 828 | -50 | 1847 | 1733 | -114 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_compare.zp64` | 841 | 830 | -11 | 24508 | 24220 | -288 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_expression_values.zp64` | 1614 | 1545 | -69 | 2391 | 2287 | -104 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_bridges.zp64` | 645 | 628 | -17 | 4951 | 4688 | -263 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_math_scratch_widths.zp64` | 658 | 647 | -11 | 932 | 916 | -16 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 393 | 358 | -35 | 549 | 497 | -52 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_compact_exact_fit.zp64` | 241 | 219 | -22 | 356 | 324 | -32 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_exact_fit.zp64` | 241 | 219 | -22 | 356 | 324 | -32 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64` | 843 | 826 | -17 | 1130 | 1106 | -24 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1356 | 1237 | -119 | 1886 | 1705 | -181 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 930 | 878 | -52 | 1229 | 1154 | -75 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_types.zp64` | 1984 | 1973 | -11 | 25192 | 25176 | -16 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_y_result.zp64` | 1029 | 992 | -37 | 1765 | 1709 | -56 |

Common artifacts: 344; changed: 14; PRG delta: -486 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 164 | 183 | +19 | 9,294 | 10,413 | +1,119 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 140 | 165 | +25 | 7,989 | 9,733 | +1,744 | 10 / 4 | 3 / 4 | 6 / 256 |
| nested | 252 | 342 | +90 | 13,829 | 19,317 | +5,488 | 20 / 4 | 5 / 6 | 19 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 183 → 183 | 10413 → 10413 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 164 → 164 | 9294 → 9294 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 165 → 165 | 9733 → 9733 | 4 → 4 | 4 → 4 | 6 → 6 | 256 → 256 |
| leaf | static | 140 → 140 | 7989 → 7989 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 355 → 342 | 20277 → 19317 | 4 → 4 | 6 → 6 | 19 → 19 | 256 → 256 |
| nested | static | 252 → 252 | 13829 → 13829 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
