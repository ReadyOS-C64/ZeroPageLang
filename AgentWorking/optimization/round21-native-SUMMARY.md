# R21 private parameter QA

357,952 paired native calls, 178,464 D-set cases, zero slower native cases. Eight sources/paired PRGs/compilers are hash-frozen in provenance.json. Complete A/X/Y/P/SP, all named parameters/locals, source width/frame bounds, source-object pointer identities and application reservations pass.

| Fixture | Before body | After body | Before enter/leave | After enter/leave | Before full | After full |
| --- | ---: | ---: | --- | --- | ---: | ---: |
| values | 1393 | 1322 | 274/166 | 841/502 | 1833 | 2665 |
| scratch_control | 1393 | 1393 | 274/166 | 274/166 | 1833 | 1833 |
| alias | 460 | 439 | 274/166 | 463/271 | 900 | 1173 |
| barriers | 658 | 654 | 1266/197 | 1320/227 | 2121 | 2201 |
| asm | 105 | 105 | 76/59 | 76/59 | 240 | 240 |
| main_export | 21 | 21 | 0/0 | 0/0 | 21 | 21 |
| stack_bridge | 1234 | 1204 | 285/197 | 420/272 | 1716 | 1896 |
| reserved | 398 | 390 | 274/173 | 301/181 | 845 | 872 |

Entry means all pre-main startup (including fixed copies/stack initialization where present); cleanup includes the nested main RTS but excludes final top-level RTS. Hooks are validated and intercepted. Tiny programs can grow in full cycles because more borrowed bytes must be initialized/saved/restored; native function calls improve or stay equal.

Ranges select compiler-exclusive candidate bytes, reservations remove app-owned bytes. The reserved $02 source store is expected to persist; $03 remains a canary. An unreserved known-low literal is outside this ownership contract, not a valid differential case.
