# R263: select word funnels in normal compiler output

The checked compiler now selects unsigned `(left << 1) | (right >> 15)` packets from the original source and final native output. This implements the R261 recipe as a default optimizer, including the Y-normalized forms emitted by existing passes. The 24 exact native forms retain full AXYP/SP, both scratch words and all final hardware-stack bytes. The Y form must leave Y as result-low and hardware bytes as shift-low/high; the push form must preserve Y and leave result-low/high. These are different obligations. The carry-only fault controls prove the test does not just compare expression results.

The consumer runs last, after word recurrence. It does not prevent earlier optimizations, narrow source types, bypass native mismatches or change source statement label numbering. Exact literal fill preserves every old label, call PC, frame and code enclosure. Fill remains loaded bytes; this round makes no loaded size or working RAM saving claim.

## Measured normal source examples

Both new examples import the unmodified `sampleapps/spreadsheet/numbers.zp64` engine, consume runtime full-word inputs at C100/C102 and publish two full-word outputs at C110/C112. Their wrapper takes static or stack parameters; the common divide engine remains static. The wrapper adds one after the engine call, retaining a genuine inner call. Stack word bitwise/shift expressions remain unsupported; this is not an all-stack division engine or ABI parity claim.

| Metric | Static parameters | Stack parameters |
| --- | ---: | ---: |
| Same-input Peddle pairs / independent oracles | 5,879 | 5,879 |
| Before benchmark cycles | 44,630,619 | 45,770,415 |
| After benchmark cycles | 41,808,699 | 42,948,495 |
| Reduction across this case set | 6.322834% | 6.165380% |
| Cycles saved per two-call benchmark | 480 | 480 |
| Loaded PRG bytes before / after | 504 / 504 | 568 / 568 |
| Resident working bytes before / after | 29 / 29 | 23 / 23 |
| Declared software arena / actual high water | 0 / 0 | 256 / 8 |
| Hardware-stack peak before / after | 8 / 8 | 8 / 8 |
| Distinct zero-page bytes before / after | 2 / 2 | 6 / 6 |

Each actual packet is 50 bytes, variant 18, replaced by 45 instruction bytes plus 5 fill bytes. It saves 15 cycles per iteration, 240 per 16-round division. The R261 canonical prototype saved 32 cycles; **do not attribute that larger number to these already-normalized normal CLI examples**. Percentages describe this measured case distribution, not overall Spreadsheet speed or a general compiler score.

`scripts/verify_word_funnel.py` compares saved R262 and current normal CLI emissions. It rejects any moved original label or changed byte outside the selected packet. Per calling convention it checks 376,256 actual packet cuts and 446,804 combined source/packet cuts, 29,395 real JSRs and 58,790 own-return bytes. Cuts include full CPU flags/registers/SP, all owned frames, all ZP, the declared software arena and all 256 hardware stack bytes. Ordered ordinary/compiler writes, every non-code final RAM byte, actual PHA/PLA, JSR/RTS payloads, restored FP/SP, arena canaries/capacity and equal peaks are checked. Each ABI rejects real lost-seed and carry-only opcode faults; the latter can preserve final CPU/results/RAM while failing an internal packet cut. Source arithmetic ABI is D clear; the normal caller sweep retains that contract.

One settled normal-IRQ VICE batch runs both saved/current images for both ABIs: four images, 36 independent input cases and eight plan steps. An external harness retains every original code/data byte, changing only the same-width BASIC SYS launcher, calls the actual original main, and checks independent output words plus restored FP/SP. Peddle supplies timings and memory peaks; VICE wall time does not.

## Scope and other effects

The original all-static consumer context remains unchanged. A separate static-region context admits a mixed application only with the original Program/policies and actual proved private C000-D000 arena/ZP bindings. It supplies no stack rewrite or guard-elision permission. The consumer explicitly excludes stack function bodies. Original source origins, opaque effects, public roots, native entries, physical observers, ownership, branch ranges and all output enclosures still run. Modules/DLLs, placements and explicit zero-page policies retain conservative fallbacks.

Two exact allocation-result comment schemas are now recognized by the shared context: scalar `elided_static_local` with all four unique owner/binding/label/width fields and the zero-field closing marker. They grant no value facts. Unknown fields, duplicate/missing keys, wrong label, noncanonical width and elided-parameter notes remain barriers. This also makes existing optimizers applicable to five small host fixtures. Attribute their improvements separately from funnel selection.

All 356 prior source/input digests remain fixed. Seven images change; six timing rows improve, with no size regressions or gains. Spreadsheet arithmetic fixture cycles fall 16,114 to 14,697; five smaller fixtures save 3, 6, 9, 3 and 3 cycles. One bool fixture changes untimed code but retains its measured cycles. Total prior-corpus round delta is 0 bytes / -1,441 host cycles. Original 321-input history is -6,662 bytes / -126,202 host cycles; the prior/additive tiers and every regression remain separate. The new paired examples are additional measured controls and do not replace the original corpus.

All 34 previous ABI/profile/paired controls, 117 source archives, 103 module PRGs and 818 module sidecars remain exact. Spreadsheet and both complete Tic-tac-toe images are unchanged. Their accepted native and 46-step interactive VICE evidence transfers by exact image identity; no new application speedup is claimed. The original affine and mixed-comparison static/stack families remain in the analysis.

Verification: 1,679 checked root tests, 15 checked runner tests, nine targeted Debug tests (six substantive), full host outcomes 241 language pass / 571 compile-fail / 9 runtime-fail / 109 smoke, 74 assembler/section checks, both new Peddle suites and four adverse opcode controls, and the settled VICE batch. Host compile costs are recorded separately in `build/opt-after/round263/compile-time.json`.

## Next focus

Rank candidates by repeated dynamic benefit, reuse across kernels/applications and proof effort. Broader recurrence/loop transforms, software-stack overhead and safe application coverage have priority over new language features or another isolated spill cleanup. Full Spreadsheet is still declined by actual pointer/int round trips, computed `expression.slot` pointers and opaque assembly effects; native bounds alone are no longer the issue. Bind existing source facts to actual native carrier publications/reads and lifetimes, preserving unknown barriers. Do not strip configuration or assembly from a copied Program. Loaded helper-body/fill compaction also remains a real size opportunity, requiring complete observation/root/relocation proof.
