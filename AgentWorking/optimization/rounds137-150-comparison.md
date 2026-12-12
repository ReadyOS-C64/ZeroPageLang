# Rounds 137–150: same-source optimization and correctness work

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/27_stack_main_border.zp64` | 174 | 100 | -74 | 400 | 199 | -201 |
| `examples/small/28_static_calls_stack_helper.zp64` | 140 | 87 | -53 | 166 | 98 | -68 |
| `examples/small/30_stack_main_calls_static_helper.zp64` | 214 | 170 | -44 | 247 | 193 | -54 |
| `examples/small/31_stack_calls_stack_helper.zp64` | 260 | 200 | -60 | 349 | 253 | -96 |
| `examples/small/32_stack_recursive_border.zp64` | 345 | 291 | -54 | 1112 | 987 | -125 |
| `tests/fixtures/emu/lang/pass/abi/imported_callconv.zp64` | 111 | 65 | -46 | 121 | 67 | -54 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 269 | 186 | -83 | 16325 | 10653 | -5672 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/leaf_stack.zp64` | 256 | 188 | -68 | 18701 | 11405 | -7296 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/nested_stack.zp64` | 540 | 423 | -117 | 38190 | 25133 | -13057 |
| `tests/fixtures/emu/lang/pass/parity/abi/software_stack_main.zp64` | 503 | 348 | -155 | 1504 | 800 | -704 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64` | 1214 | 889 | -325 | 2749 | 2045 | -704 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_arithmetic.zp64` | 661 | 376 | -285 | 1117 | 549 | -568 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 552 | 474 | -78 | 832 | 672 | -160 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_compact_exact_fit.zp64` | 346 | 291 | -55 | 489 | 408 | -81 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_nested_exact_fit.zp64` | 346 | 291 | -55 | 491 | 410 | -81 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_recursion.zp64` | 1146 | 1053 | -93 | 4624 | 4236 | -388 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_stack_bridge.zp64` | 1561 | 1417 | -144 | 2483 | 2073 | -410 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64` | 1002 | 933 | -69 | 1369 | 1235 | -134 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_word_exact_fit.zp64` | 283 | 162 | -121 | 502 | 253 | -249 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 373 | 219 | -154 | 493 | 264 | -229 |
| `tests/fixtures/emu/lang/pass/parity/arrays_for_switch/compound_index_once.zp64` | 643 | 593 | -50 | 1499 | 1422 | -77 |

Common artifacts: 321; changed: 21; PRG delta: -2183 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/parity/abi/stack_absolute_alu.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_byte_direct_math.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_compact_word_exact_page_fit.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_compare.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_direct_word_compare_exact.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_expression_call_order.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_expression_values.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_bridges.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_known_base_parameters.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_known_frame_bodies.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_math_scratch_widths.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_return_contexts.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_word_literal_scratch_exact.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_word_page_math.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_word_types.zp64, tests/fixtures/emu/lang/pass/parity/abi/stack_word_y_result.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 186 | +16 | 9,412 | 10,653 | +1,241 | 7 / 4 | 5 / 4 | 3 / 256 |
| leaf | 168 | 188 | +20 | 10,045 | 11,405 | +1,360 | 10 / 4 | 3 / 4 | 6 / 256 |
| nested | 290 | 423 | +133 | 16,046 | 25,133 | +9,087 | 20 / 4 | 5 / 6 | 19 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 269 → 186 | 16325 → 10653 | 4 → 4 | 4 → 4 | 4 → 3 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 256 → 188 | 18701 → 11405 | 4 → 4 | 4 → 4 | 7 → 6 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 540 → 423 | 38190 → 25133 | 4 → 4 | 6 → 6 | 21 → 19 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
