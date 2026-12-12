# Round 145: specialize proven FP slot addresses

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/27_stack_main_border.zp64` | 109 | 100 | -9 | 260 | 199 | -61 |
| `examples/small/28_static_calls_stack_helper.zp64` | 91 | 88 | -3 | 111 | 101 | -10 |
| `examples/small/30_stack_main_calls_static_helper.zp64` | 172 | 170 | -2 | 200 | 193 | -7 |
| `examples/small/31_stack_calls_stack_helper.zp64` | 210 | 201 | -9 | 287 | 256 | -31 |
| `examples/small/32_stack_recursive_border.zp64` | 295 | 291 | -4 | 1001 | 987 | -14 |
| `tests/fixtures/emu/lang/pass/abi/imported_callconv.zp64` | 66 | 65 | -1 | 70 | 67 | -3 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 199 | 192 | -7 | 11406 | 10914 | -492 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 203 | 195 | -8 | 14029 | 12237 | -1792 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 505 | 457 | -48 | 35693 | 27725 | -7968 |
| `tests/fixtures/emu/lang/pass/parity/abi/software_stack_main.zp64` | 417 | 352 | -65 | 1308 | 808 | -500 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_byte_direct_math.zp64` | 352 | 339 | -13 | 531 | 479 | -52 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_compact_word_exact_page_fit.zp64` | 99 | 94 | -5 | 125 | 110 | -15 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 917 | 889 | -28 | 2226 | 2045 | -181 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64` | 436 | 404 | -32 | 756 | 613 | -143 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_expression_values.zp64` | 1805 | 1736 | -69 | 2974 | 2698 | -276 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_bridges.zp64` | 678 | 672 | -6 | 5536 | 5383 | -153 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_parameters.zp64` | 454 | 433 | -21 | 951 | 865 | -86 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_known_frame_bodies.zp64` | 1418 | 1359 | -59 | 11133 | 9772 | -1361 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_math_scratch_widths.zp64` | 783 | 745 | -38 | 1237 | 1091 | -146 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 498 | 473 | -25 | 758 | 675 | -83 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_compact_exact_fit.zp64` | 302 | 291 | -11 | 442 | 408 | -34 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_exact_fit.zp64` | 302 | 291 | -11 | 444 | 410 | -34 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_recursion.zp64` | 1072 | 1053 | -19 | 4303 | 4236 | -67 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64` | 935 | 885 | -50 | 1365 | 1197 | -168 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1511 | 1429 | -82 | 2376 | 2093 | -283 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 954 | 933 | -21 | 1308 | 1235 | -73 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_exact_fit.zp64` | 173 | 168 | -5 | 328 | 283 | -45 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_page_math.zp64` | 420 | 400 | -20 | 609 | 542 | -67 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 237 | 226 | -11 | 312 | 277 | -35 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/compound_index_once.zp64` | 604 | 599 | -5 | 1447 | 1432 | -15 |

Common artifacts: 331; changed: 30; PRG delta: -687 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 192 | +22 | 9,412 | 10,914 | +1,502 | 7 / 4 | 5 / 4 | 4 / 256 |
| leaf | 168 | 195 | +27 | 10,045 | 12,237 | +2,192 | 10 / 4 | 3 / 4 | 7 / 256 |
| nested | 290 | 457 | +167 | 16,046 | 27,725 | +11,679 | 20 / 4 | 5 / 6 | 20 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 199 → 192 | 11406 → 10914 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 203 → 195 | 14029 → 12237 | 4 → 4 | 4 → 4 | 7 → 7 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 505 → 457 | 35693 → 27725 | 4 → 4 | 6 → 6 | 20 → 20 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
