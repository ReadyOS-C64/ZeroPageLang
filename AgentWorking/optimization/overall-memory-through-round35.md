# Size and memory results through R35

Controlled baseline: R3-before on 2026-11-09; accepted target output: R35. R36 is intended to preserve those outputs. This supplements overall-through-round35.md. All counts below are bytes. PRG files contain a two-byte load-address header; these ordinary contiguous images occupy PRG size minus two bytes when loaded.

| Same-source workload | PRG before | PRG R35 | Reduction | Loaded image before → R35 |
| --- | ---: | ---: | ---: | ---: |
| Core game logic | 6,767 | 4,332 | 36.0% | 6,765 → 4,330 |
| Full Tic Tac Toe | 9,866 | 7,518 | 23.8% | 9,864 → 7,516 |
| Idiomatic Tic Tac Toe | 9,890 | 7,677 | 22.4% | 9,888 → 7,675 |
| Mostly high-level buffered greeting | 2,247 | 1,906 | 15.2% | 2,245 → 1,904 |
| Balanced buffered greeting | 1,836 | 1,629 | 11.3% | 1,834 → 1,627 |

The original 239-artifact cohort totals 296,968 → 269,670 PRG bytes: 27,298 fewer bytes / 9.2%. 122 shrink, 110 are unchanged and seven grow. The sum describes a test corpus, not a single application's RAM use. Source/input identities are retained in the baseline and per-round reports. Earlier much larger historical de-bloating also changed sources/ABI and is excluded from these controlled percentages.

## Buffers change the total RAM percentage

The mostly high-level greeting owns 3,024 display-buffer bytes (two 1,000-byte screen matrices plus a 1,024-byte text ring) and six fixed zero-page scratch bytes. These reservations are unchanged. Its owned resident total is therefore 2,247−2+3,024+6 = 5,275 before, and 1,906−2+3,024+6 = 4,934 now: 341 bytes / 6.5% less RAM. The balanced version owns seven fixed zero-page bytes: 4,865 → 4,658 resident bytes, 207 / 4.3% less. These totals exclude separate color RAM, shared system workspace and hardware-stack use, following docs/memory-model.md and scripts/compare_repeated_hello.py. Neither greeting allocates a heap.

## Zero-page policy is a different source configuration

Current frozen core maps:

| Core policy | PRG | Loaded image | Zero-page claims | Save snapshot, already in image | Image + ZP |
| --- | ---: | ---: | ---: | ---: | ---: |
| Default | 4,332 | 4,330 | 4 fixed pointer bytes | 0 | 4,334 |
| KERNAL / scratch | 4,343 | 4,341 | 8 | 4 | 4,349 |
| KERNAL / scalars | 4,017 | 4,015 | 46 | 42 | 4,061 |

Default fixed conventions are $fb/$fc and $fd/$fe; maps omit a zero_page object when no explicit policy is declared. Source-controlled scalar policy claims 38 parameter bytes, four extra scratch bytes and the four fixed pointer bytes. It saves/restores the 42 borrowed bytes on normal exit. The 42-byte snapshot is included in the 4,015-byte loaded image; do not add it twice. Scalar configuration saves 315 PRG bytes / 7.3%, and 273 combined image-plus-ZP bytes / 6.3%, relative to the current default core. Scratch-only configuration grows by 11 PRG bytes and 15 combined bytes; its lifecycle cost is retained in the results.

The current default core map reports 237 bytes of static function frames plus four bytes of resident compiler scratch. The scalar map reports 199 static-frame bytes, zero resident scratch and a 42-byte snapshot: also 241 resident data bytes in those categories. Moving parameters into ZP is not deleting their storage; its net size advantage comes from smaller generated instructions after lifecycle overhead. Local-variable ZP allocation, frame lifetime overlay and packing remain future work and are not counted as achieved savings.

## Limits

No cumulative peak hardware-stack, software-stack or heap high-water reduction has been established. Configured capacity is not measured use. These simple core images have no configured memory regions or placements in their maps; other programs can reserve heaps, software stacks, module windows, staging or REU storage outside the PRG. Their reserved and peak-live usage must be reported separately. Application RAM totals above exclude the C64's shared system memory and do not imply all remaining 64 KB is freely usable.

Evidence: AgentWorking/optimization/round3-before.jsonl; round35-after.jsonl; frozen build/opt-after/round35/{artifacts,comparison} PRG and .zpmap.json files; docs/memory-model.md; scripts/compare_repeated_hello.py. Performance behavior proof and latest real VICE checkpoint remain as documented in overall-through-round35.md; these memory calculations add no new VICE claim.
