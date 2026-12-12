# R268: preserve complete AX returns through private bridge cleanup

R267 remains the saved baseline (`f4116bac139191716d0fcf4bf29acb52e6c3973cd7fbe00f8030b04d72ae4897`). R268's installed checked compiler is `e53dd4b4a32edf77ede8d4384e53d9d9017676e052fefdbc3a1061976f319121`. This increment follows the measured 87,288-cycle return-reload budget, preserving source types, calls, both return-cell stores and every frame/reservation/FP/SP publication. No agents, git mutation, new flags, language feature or competitor rerun.

## Change and permission

`stack_register_packets.zig` now recognizes the actual adjacent `STA ret_lo; STX ret_hi; (LDA #byte; STA private)*; LDA ret_lo; LDX ret_hi` packet. It keeps both initial stores and replaces the literal A/store pairs with Y/store pairs. Actual source-aware CFG liveness must prove Y dead after the old final reload. If old N/Z is live, `INX; DEX` recreates exactly the old LDX-high N/Z for all X values while preserving AX/C/V/D/I/SP/memory. This costs four cycles/two bytes, reducing the recipe's gain. If N/Z is dead, both reads disappear with no refresh. No flag mask or CPU repair licenses the compiler transformation.

The existing complete private source/native/image/hardware/arena/overflow/interface gates remain. Return cells must be distinct actual compiler scratch objects in ordinary RAM below A000; independently proved stack destinations are C000–D000 arena bytes or the source-bound ZP pointers. The exact packet allows one to eight immediate-byte/store pairs, with no internal label, comment, call, branch, other load/store or source event. Unknown ownership/liveness, live Y, aliasing, nonliteral or unowned destinations and public/observed programs retain fallback. Reverse planning closes each edited entry so another edit cannot rely on obsolete kills. No source type/range narrowing or stack capacity contract changes.

## Measured results against installed R267

| Original protocol | Cases | Before cycles | After cycles | Reduction | PRG bytes |
|---|---:|---:|---:|---:|---:|
| XOR with stack wrapper | 225 | 2,249,170 | 2,161,882 | 87,288 / 3.880898% | 366 → 360 |
| Division with stack parameters | 5,879 | 42,642,787 | 42,548,723 | 94,064 / 0.220586% | 564 → 558 |

Both actual native recipes choose dead N/Z and save eight cycles per call. XOR executes 10,911 such calls; division executes two calls per case. These are target measurements, not host compilation gains. Division's common arithmetic engine remains static in both ABI variants; it is a stack-parameter wrapper comparison, not an all-stack division engine.

XOR static remains 257B / 1,421,845 cycles over the same 225 cases; its direct-static alternative remains 224B / 980,905 cycles. Static division remains 504B / 29 resident working bytes / 41,808,699 cycles over the same full 5,879-case protocol. Preserve these differences in comparisons; the stack form is still larger/slower. All 33 other original profile images and all four paired affine/mixed-compare controls remain exact. The historical 2,048 paired case executions are executions across saved comparisons, not 2,048 distinct source inputs.

XOR/division resident working bytes stay 20/23, arena capacities 256 each, allocated high-water 9/8, lifecycle ZP 6 each and normal hardware-stack peak 10/8. Both return-cell allocations/writes remain. Written high-water remains four bytes in each; this round releases no allocated RAM. Only six loaded/code bytes disappear per changed benchmark. The canonical5,687-case division resource grid independently measures41,222,179→41,131,187cycles(−90,992),564→558B and written high-water4→4B. Its P24/SPf7 context is separate from the original192status/SP supplement. All recorded footprints are retained.

All 356 corpus images/ASM/labels/normalized maps and 350 host cycle rows remain exact R267. Original 321 cumulative changes therefore remain −6,682 bytes / −126,442 host cycles; additive 35 remain separate. All 117 source archives, 103 module PRGs and 818 interface sidecars remain exact. Three full applications remain exact: Spreadsheet 35,058B, original/idiomatic Tic-Tac-Toe 7,518/7,677B (working 262/250B). R266's 5.79–6.13% renderer gain remains; this round adds no complete-application gain. The unaccepted R265 201B compaction prototype is still not installed.

## Verification

The ten packet tests (three new substantive tests, seven existing tests) run through an explicit root import and actual production pipeline checkpoint; 13 filtered Debug entries pass. The full checked root suite passes 1,693 tests; the checked Peddle runner's 15 tests, full 241 language-pass / 571 compile-fail / 9 runtime-fail / 109 smoke suite, three reporting/protocol modules and 74 section-marker checks pass.

A separate real-instruction Peddle test compares 4,194,304 packet pairs: every 65,536 AX word × 16 C/V/D/I combinations × two initial-Y edges × two N/Z modes. Initial N/Z and hardware SP rotate per case; they are not additional Cartesian dimensions. The live-N/Z mode branches on the actual refreshed result and both branches actually kill Y. The dead-N/Z mode executes actual arithmetic and TAY. Full raw CPU and ordered writes match at the real join; no CPU/memory repair, global masks or fabricated entry. D-set cases are supplemental packet tests, not a widened source arithmetic/address ABI.

The independent full-source/native comparator checks 80,346 actual before/after executions: original XOR225, supplemental XOR74,240, original division5,879 and two quick cases. The supplemental XOR set covers every word seed at count1, 16 edge seeds × all256 counts, and 16 edges × nine count values ×32 D-clear status combinations; hardware SP rotates per case. Division retains the original 192 status/SP executions, including their historical duplicate inputs. No per-case regression occurs.

Fresh full frontend inventories retain original bodies, full typed parameters and layouts. Structural calls reconstruct the actual caller/callee FP/SP at every function entry and return. Annotated independent assembly is byte exact to normal CLI images. All retained native instructions match full raw CPU, reads, writes and MMIO; removed return reads validate the actual word publication. The bounded changed transaction checks exact actual opcodes, cleanup addresses/immediates, ordered memory writes, complete expected CPU on each side and the actual common `CLC; ADC; TAY` kill before full lockstep resumes. Source AX carriers at that join are explicitly bound/checked. Calls use their own real PCs/return bytes; all 256 raw hardware-stack bytes require actual last-writer site/serial/payload attribution. Every other final object and external RAM byte matches. No old-only instruction is given a fake after entry.

Six actual opcode mutants (wrong old return read, wrong new cleanup immediate, changed common CLC, for both programs) are rejected. A separate metadata-only last-writer fault is rejected by final raw hardware attribution; it is not an opcode/timing test.

One settled normal-IRQ VICE batch passes four actual before/after images × nine cases: 36 source cases/eight steps. Only the same-width BASIC launcher and an external harness change; original native code/data are exact. The harness calls actual main and checks independent oracles and restored FP/SP. The 46 prior complete-application VICE steps transfer only by exact image identity. Peddle supplies unwrapped timing and memory peaks.

Five alternating CLI+assembler medians: XOR18.47→18.27ms, division24.29→24.31ms, unchanged byte-nested17.996→18.089ms. Other verification ran concurrently; no host speed claim.

## Next selection

Broaden word/address recurrences and their safe complete-application coverage, ranked by repeated dynamic cost and reusable proof versus effort. Use current native profiles of complete applications and both ABI families. Preserve source/native/interior-entry and address-observation obligations; resolve the exact generated pixel continuation when doing so enables enough loop/address work to justify the certificate. Avoid another isolated micro-pass without a measured budget. Continue software-stack work where broad repeated costs remain, retaining the frame/overflow/public ABI contract. Competitor like-for-like reruns remain deferred until a broader group of improvements lands.
