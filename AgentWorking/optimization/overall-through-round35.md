# Overall optimization results through R35

Controlled baseline: fresh same-source R3-before, 2026-11-09. Current accepted compiler1eb9d43cfd93efd39f41b3395331e6773e5202de37cbf7fee8b93826cb7db46d.

| Workload | PRG bytes before → current | CPU cycles before → current | Fewer cycles |
| --- | ---: | ---: | ---: |
| Core game logic | 6,767 → 4,332 | 949,154 → 552,730 | 41.8% |
| Multiplication | 2,298 → 1,448 | 32,220 → 12,547 | 61.1% |
| Immediate arithmetic | 1,172 → 690 | 86,190 → 40,525 | 53.0% |
| Struct-array table | 1,771 → 1,495 | 32,550 → 15,950 | 51.0% |
| For loops | 2,243 → 1,770 | 11,052 → 5,586 | 49.5% |

Original239artifacts:296,968→269,670PRG bytes (−27,298/9.2%);122shrink,110same-size,7grow. Of233timed original cases,124improve,109are unchanged and none regress. Do not sum unrelated case cycles into an application speed score.

Whole application size-only comparisons: Tic Tac Toe9,866→7,518B; idiomatic variant9,890→7,677B; mostly-high-level buffered greeting2,247→1,906B. No raster/ROM wall-clock speed claim.

New reference workloads are outside that original239-source total. Latest pointer-add pass improves page-copy/default707,601→665,859cycles (~5.9%) and wide-index710,742→669,758(~5.8%); source/kernel/harness and page effects are decomposed in round34-layout-profiles.json.

Core same-source CPU total949,154→552,730is41.766%fewer stepped cycles (~1.717×execution throughput at fixedCPUclock); PRG6,767→4,332is35.983%smaller. LatestR35alone saves7,239cycles/28B default,6,500cycles/21B scalar and7,395cycles/28B scratch at the through-pass boundary. Normal-entry timing is separately recorded.

Earlier historical de-bloat core50,811→7,140B and application20,205→9,903B includes pre-R3 language/source/ABI work. Those large historical cuts are NOT folded into controlled compiler-only percentages or CPU timing: comparable stepped-cycle instrumentation began atR3.

Measurement is Peddle steppedCPUcycles, excluding intercepted KERNAL/test-call execution and hardware/VIC/CIA/ROM timing. These are our own compiler baselines, not Oscar64/Prog8 parity claims. Fixed original, prior-round, new/missing and regressions are retained in the per-round reports.

Techniques shipped include helper/reachability pruning, immediate and constant/stride instruction selection, loop/pointer optimization, source-owned ZP profiles and private parameter placement, scalar argument transfer/capture DSE, X/Avalue reuse, boolean/CFG flag cleanup, high-byte compare reduction and write-preserving pointer addition. Broader private-local ZP placement remains unimplemented pending whole-image proof.

Accepted latest verification:678units/fullhost/74sections/96demos/8reporttests, nativegraph5,931,008pairs(including7,552bounded nonterminating controls), source1,504pairs, actualstage/entry/map/rooted proof. R30 remains latest realROM/VICE checkpoint. See round35-build-verification.json and round35-ordinary-cli-SUMMARY.md.
