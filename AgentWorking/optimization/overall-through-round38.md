# Overall optimization results through R38

Controlled baseline: same sources at R3-before, 2026-11-09. Accepted compiler
ab822c696bcfa4dac1295d51afca4c92531150a734a4f91087cf8de1ca883932.

| Workload | PRG before → current | CPU cycles before → current | Fewer cycles |
| --- | ---: | ---: | ---: |
| Core game logic | 6,767 → 4,304 | 949,154 → 551,620 | 41.9% |
| Multiplication | 2,298 → 1,448 | 32,220 → 12,547 | 61.1% |
| Immediate arithmetic | 1,172 → 690 | 86,190 → 40,525 | 53.0% |
| Struct-array table | 1,771 → 1,495 | 32,550 → 15,950 | 51.0% |
| For loops | 2,243 → 1,770 | 11,052 → 5,586 | 49.5% |

The original 239-artifact cohort totals 296,968 → 269,608 PRG bytes: 27,360 fewer
bytes / 9.2%. 122 shrink, 110 are unchanged and seven grow. Of 233 timed cases,
124 are faster, 109 unchanged and none slower. Do not sum unrelated case cycles
into a single application speed score. Source/transitive input hashes are kept.

The default core is 36.4% smaller and uses 41.9% fewer stepped CPU cycles
(approximately 1.721× throughput at fixed clock). Whole application size-only
results remain Tic Tac Toe9,866→7,518B, idiomatic9,890→7,677B, high-level buffered
greeting2,247→1,906B. Its fixed display buffers dilute the total owned RAM saving
to6.5%; see overall-memory-through-round38.md for current memory accounting.
Current core PRG4304B means4302 loaded bytes; with four fixed ZP pointer bytes,
4306 image-plus-ZP bytes. Scalar configuration3989B means3987 loaded+46ZP=4033,
including its42-byte snapshot already in the image. This different source policy
saves273 combined bytes relative to current default, not315 physical bytes.
Peak stack/heap improvements remain unmeasured. No broad local placement yet.

R36 typed retained inventory and R37 bounded memory-domain rejection changed no
target output. R38 compact zero-test values shrink9 of288 programs by136B; eight
are faster and none grow/slow. Core default saves28B/1110cycles, scalar28B/974,
scratch28B/1389. All share1356 structural cycles saved; page effects add246 to
default/add382 to scalar/remove33 from scratch. The rejected smaller-but-slower
inverse and casefold control bug remain in the private proof history.

R38 verification:718unit tests, full host173language/546compilefail/7runtimefail/
109smoke,74sections/96demos/8reports. Graph65536native pairs/32768D and separate
actual-CLI-source49152pairs/24576D compare exactCPU/all64K/noRAMmasks. Six source
profiles are reused only after complete integrated PRG/ASM/label identity binding.
All288 full label sequences/parameter-policy arrays and103 saved module/placement
control PRGs are preserved. See round38-build-verification.json and linked proof
manifests for scope; symbolic tests are not additional CPU executions.

Measurement is Peddle steppedCPUcycles excluding intercepted KERNAL/test calls,
not VIC/CIA/ROM or wall-clock timing. Latest real VICE/ROM checkpoint remainsR30.
These are our compiler baselines, not Oscar64/Prog8 parity claims. Earlier
historical core50,811→7,140B and app20,205→9,903B involved source/ABI changes and
are excluded from controlled percentages. Newer reference workloads remain
outside the original239 total. Detailed per-round reports retain regressions.
