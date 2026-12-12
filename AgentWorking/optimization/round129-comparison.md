# round128-stack-direct-word → round129-stack-direct-conditions

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/small/27_stack_main_border.zp64` | 214 | 182 | -32 | 514 | 408 | -106 |
| `examples/small/28_static_calls_stack_helper.zp64` | 175 | 159 | -16 | 206 | 185 | -21 |
| `examples/small/31_stack_calls_stack_helper.zp64` | 289 | 273 | -16 | 376 | 355 | -21 |
| `examples/small/32_stack_recursive_border.zp64` | 380 | 364 | -16 | 1243 | 1134 | -109 |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_stack.zp64` | 335 | 303 | -32 | 22039 | 19033 | -3006 |
| `tests/fixtures/emu/lang/pass/parity/abi/software_stack_main.zp64` | 540 | 505 | -35 | 1613 | 1506 | -107 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_mixed_argument_scratch.zp64` | 608 | 592 | -16 | 889 | 867 | -22 |
| `tests/fixtures/emu/lang/pass/parity/abi/stack_recursion.zp64` | 1286 | 1222 | -64 | 5248 | 4768 | -480 |
| `tests/fixtures/emu/lang/pass/parity/abi/static_to_stack_bridge.zp64` | 451 | 435 | -16 | 589 | 568 | -21 |

Common artifacts: 313; changed: 9; PRG delta: -243 bytes.
New artifacts (excluded from delta): tests/fixtures/emu/lang/pass/parity/abi/stack_direct_byte_conditions.zp64.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 170 | 303 | +133 | 9,412 | 19,033 | +9,621 | 7 / 4 | 5 / 4 | 4 / 256 |
| leaf | 168 | 284 | +116 | 10,045 | 20,687 | +10,642 | 10 / 4 | 3 / 4 | 7 / 256 |
| nested | 290 | 581 | +291 | 16,046 | 40,399 | +24,353 | 20 / 4 | 5 / 6 | 21 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 335 → 303 | 22039 → 19033 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| branch | static | 170 → 170 | 9412 → 9412 | 7 → 7 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 284 → 284 | 20687 → 20687 | 4 → 4 | 4 → 4 | 7 → 7 | 256 → 256 |
| leaf | static | 168 → 168 | 10045 → 10045 | 10 → 10 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 581 → 581 | 40399 → 40399 | 4 → 4 | 6 → 6 | 21 → 21 | 256 → 256 |
| nested | static | 290 → 290 | 16046 → 16046 | 20 → 20 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
