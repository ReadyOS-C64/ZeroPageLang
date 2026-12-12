# Overall optimization results through R40

Controlled baseline: same sources at R3-before, 2026-11-09. Accepted compiler
`efe4fcad17c309eff3bbbd2731202541fdf9b8ae71ff0219524c57c505a0197b`.

| Workload | PRG before → current | CPU cycles before → current | Fewer cycles |
| --- | ---: | ---: | ---: |
| Core game logic | 6,767 → 4,157 | 949,154 → 537,218 | 43.4% |
| Multiplication | 2,298 → 1,448 | 32,220 → 12,547 | 61.1% |
| Immediate arithmetic | 1,172 → 690 | 86,190 → 40,525 | 53.0% |
| Struct-array table | 1,771 → 1,495 | 32,550 → 15,950 | 51.0% |
| For loops | 2,243 → 1,695 | 11,052 → 5,416 | 51.0% |

Core is **38.6% smaller**, using43.4% fewer stepped CPU cycles (approximately1.77×
fixed-clock throughput). Original239 artifacts total296,968→268,600PRG bytes:
28,368fewer /9.6%.122 shrink,110 are unchanged, seven grow. Of233 timed original
cases,124 are faster,109 unchanged, none slower. Do not sum unrelated cycles.
Source/transitive input hashes retain the same-input boundary.

R39 repaired admitted pointer/optional-pointer fields and aggregate copying;
all288 prior outputs/timings remained identical. The new pointer regression has
no valid old timing because its prior output fails. R40 branch shortening then
shrinks72of289 by1,746B, with70faster and two14cycle-slower SoA policy variants.
Those newer reference variants are outside the original239. Their3B saving and
0.126% slowdown remain in the detailed report:25structural cycles saved,39new
indexed page penalties. No benchmark-specific exception was introduced.

Full-app size-only figures remain TicTacToe9866→7518B (23.8%), idiomatic9890→7677B
(22.4%), high-level buffered greeting2247→1906B (15.2%). Greeting's unchanged3024B
buffers dilute total owned RAM savings to6.5%. Current core image+ZP is4159B
default,3886B scalar; that different source policy saves273combined bytes after
counting borrowed ZP/snapshot, not315physical bytes. Peak stack/heap reductions
remain unmeasured. See `overall-memory-through-round40.md`.

R40 validation:756units/fullhost174language/546compile-fail/7runtime-fail/109smoke,
74sections/96demos/8report tests. All289 full label sequences/ZP policies and103
saved module/placement PRGs preserved.655360native branch pairs/327680D are bound
to40unchanged final graph images; separate actual core source assertions/metrics
and slower-layout traces verify application behavior. R39's opaque pointer VALUE
matrices and scoped alias cases have separate exact artifact bindings/scope.

Peddle measurements exclude intercepted KERNAL/test calls and model no VIC/CIA/ROM
timing. Latest real VICE/ROM gate remainsR30. These are our compiler baselines,
not competitor parity claims. Local-ZP/cost/closure and access-lineage work remain
private; no broad local placement, stack overlay or packing saving is included.
