# R232 actual helper body timings

Original full-program calls, physical helper entry through RTS; caller JSR excluded. Both calls and every sampled seed/status/SP context agree for each count. Full256-count data: `kernel-cycles.json`/`.csv`. These are kernel timings, not complete application scores.

| Count | sum3 before → after | sum7 before → after | sum256 before → after |
| ---: | ---: | ---: | ---: |
| 0 | 65 → 55 | 65 → 55 | 65 → 55 |
| 1 | 201 → 185 | 273 → 228 | 261 → 167 |
| 2 | 337 → 186 | 481 → 229 | 457 → 168 |
| 3 | 473 → 238 | 689 → 281 | 653 → 220 |
| 7 | 1017 → 291 | 1521 → 334 | 1437 → 273 |
| 8 | 1153 → 242 | 1729 → 285 | 1633 → 224 |
| 15 | 2105 → 344 | 3185 → 387 | 3005 → 326 |
| 16 | 2241 → 270 | 3393 → 313 | 3201 → 252 |
| 31 | 4281 → 397 | 6513 → 440 | 6141 → 379 |
| 32 | 4417 → 298 | 6721 → 341 | 6337 → 280 |
| 63 | 8633 → 450 | 13169 → 493 | 12413 → 432 |
| 64 | 8769 → 326 | 13377 → 369 | 12609 → 308 |
| 127 | 17337 → 503 | 26481 → 546 | 24957 → 485 |
| 128 | 17473 → 354 | 26689 → 397 | 25153 → 336 |
| 254 | 34609 → 505 | 52897 → 547 | 49849 → 486 |
| 255 | 34745 → 556 | 53105 → 599 | 50045 → 538 |

No measured helper/count regression. Original u8 count/u16 seed/index/total, real calls and frame9/9/11B remain.
