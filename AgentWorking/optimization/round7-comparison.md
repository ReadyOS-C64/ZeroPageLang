# round7-before → round7-after

| Source | PRG before | PRG after | Delta | CPU cycles before | CPU cycles after | Delta |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `examples/repeated_hello.zp64` | 640 | 644 | +4 | — | — | — |
| `examples/small/15_array_lookup.zp64` | 1071 | 1097 | +26 | 12086 | 12060 | -26 |
| `examples/small/38_far_reu_materialize_flush.zp64` | 2019 | 2027 | +8 | 10673 | 10421 | -252 |
| `examples/small/43_module_rodata_relocs.zp64` | 622 | 631 | +9 | 10200 | 9948 | -252 |
| `examples/small/55_module_registry_plan.zp64` | 612 | 627 | +15 | 10200 | 9948 | -252 |
| `examples/small/70_module_dependency_on_demand_policy.zp64` | 1267 | 1277 | +10 | 11237 | 10968 | -269 |
| `examples/small/80_module_graph_node_sidecars.zp64` | 622 | 627 | +5 | 10390 | 10138 | -252 |
| `examples/small/83_module_multi_window_metadata.zp64` | 617 | 627 | +10 | 10313 | 10043 | -270 |
| `examples/small/88_module_typed_basic_bank_window.zp64` | 3095 | 3101 | +6 | 15718 | 15468 | -250 |
| `examples/small/92_module_kernal_bank_hardening.zp64` | 1836 | 1844 | +8 | 11590 | 11339 | -251 |
| `tests/fixtures/emu/lang/pass/parity/abi/far_reu_materialize_range.zp64` | 2453 | 2493 | +40 | 5616 | 5580 | -36 |
| `tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_constant_multiply_word.zp64` | 1601 | 1615 | +14 | 83974 | 81374 | -2600 |

Common artifacts: 244; changed: 12; PRG delta: +155 bytes.
New artifacts (excluded from delta): none.
Missing artifacts (excluded from delta): none.

Peddle stepped CPU cycles; intercepted test/KERNAL calls excluded; no VIC/CIA/ROM timing.
