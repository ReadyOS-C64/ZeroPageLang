# Round189 balanced readonly parameter snapshots

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `tests/fixtures/emu/lang/pass/optimization_reference/abi_calls/branch_static.zp64` | 158 | 154 | -4 | 8738 | 8418 | -320 |
| `tests/fixtures/emu/lang/pass/parity/calls/function_params_locals.zp64` | 226 | 222 | -4 | 304 | 300 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/block_expressions.zp64` | 572 | 568 | -4 | 859 | 851 | -8 |
| `tests/fixtures/emu/lang/pass/parity/control/conditions.zp64` | 321 | 317 | -4 | 410 | 406 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/discard_statements.zp64` | 141 | 137 | -4 | 189 | 185 | -4 |
| `tests/fixtures/emu/lang/pass/parity/control/else_if_short_circuit_extra.zp64` | 643 | 639 | -4 | 882 | 878 | -4 |
| `tests/fixtures/emu/lang/pass/parity/scalars/local_consts.zp64` | 529 | 525 | -4 | 575 | 571 | -4 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_flags_and_branches.zp64` | 421 | 413 | -8 | 525 | 517 | -8 |

Common artifacts: 345; changed: 8; PRG delta: -36 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.


## Static and software-stack calling conventions

| Workload | Static PRG | Stack PRG | Δ bytes | Static cycles | Stack cycles | Δ cycles | Static frame B (static / stack) | Hardware stack B (static / stack) | Software stack B written / reserved |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | 154 | 179 | +25 | 8,418 | 9,718 | +1,300 | 6 / 4 | 5 / 4 | 3 / 256 |
| leaf | 132 | 151 | +19 | 7,477 | 8,389 | +912 | 8 / 4 | 3 / 4 | 4 / 256 |
| nested | 223 | 271 | +48 | 12,293 | 14,085 | +1,792 | 14 / 4 | 5 / 6 | 17 / 256 |

| Workload | ABI | PRG before → after | Cycles before → after | Static frame B before → after | Hardware stack B before → after | Software stack B written before → after | Software stack B reserved before → after |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| branch | stack | 179 → 179 | 9718 → 9718 | 4 → 4 | 4 → 4 | 3 → 3 | 256 → 256 |
| branch | static | 158 → 154 | 8738 → 8418 | 7 → 6 | 5 → 5 | 0 → 0 | 0 → 0 |
| leaf | stack | 151 → 151 | 8389 → 8389 | 4 → 4 | 4 → 4 | 4 → 4 | 256 → 256 |
| leaf | static | 132 → 132 | 7477 → 7477 | 8 → 8 | 3 → 3 | 0 → 0 | 0 → 0 |
| nested | stack | 271 → 271 | 14085 → 14085 | 4 → 4 | 6 → 6 | 17 → 17 | 256 → 256 |
| nested | static | 223 → 223 | 12293 → 12293 | 14 → 14 | 5 → 5 | 0 → 0 | 0 → 0 |

ABI deltas compare stack to static in the same compiler. Software stack usage is the highest byte written within the declared reservation.
