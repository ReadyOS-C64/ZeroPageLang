# R269: replay-bound word-recurrence continuation foundation

The accepted baseline is R268 (`e53dd4b4a32edf77ede8d4384e53d9d9017676e052fefdbc3a1061976f319121`). R269's checked foundation compiler is `604234566426681aca44d01f1e5f66a7d58c314549332fc98e7fb41fe45416d7`; final installation is recorded in `optimization/round269-recurrence-continuation-foundation.json`. This increment adds a tested host-side certificate, not a production target rewrite. No new speed, loaded-size, allocation or application-competitiveness gain is claimed.

## Current application evidence and selection

Fresh normal CLI renderer images are byte exact to accepted R266/R268. The complete original 4,608-case domain per application measures 86,316,440 cycles original and 86,938,520 idiomatic. Both actual CPUs, complete source/formals, retained reads/writes/MMIO, own JSR/RTS payloads, all 256 hardware bytes and independent board oracles are checked. Profiling includes 12 external caller cycles per case; reported target totals exclude those 55,296 cycles. See `build/opt-after/round269/current-profiles.json`.

Measured gross opportunities per application:

| Work | Gross cycles over original renderer domain |
|---|---:|
| drawCell invariant high-byte load/publication | 2,985,984 |
| Word-recurrence JSR/RTS | 4,478,976 |
| Repeated decimal-mode check in that entry | 3,732,480 |

These are overlapping budgets/ceilings, not implemented or additive savings. Account for preheader work, branches/alignment, code extent, fallback/status/SP coverage, ownership and proof effort. Scope the high packet to `function:drawCell`: drawBoard also writes the same compiler-argument name, and its additional165,888cycles must not be charged to this packet.

The highest-value next consumer is invariant word-component argument publication, using the existing R266 positive-loop, all-path publication, stable-value/target and early-observer proofs. Broader recurrence entry/call work becomes possible with the same continuation foundation. Original 16-bit base/8-bit selector and all source bodies stay. Direct/helper/whole-application status/SP matrices stay; supplemental decimal tests must not be silently removed.

## Certificate

`src/codegen/tass64/word_recurrence_continuations.zig` derives the caller, helper, count, loop ID, state and strides from the complete actual Program. It binds the entire existing53-byte generated recipe, exact readonly stride table, call annotation, real JSR, named entry and cold JMP. Names and comments alone grant nothing.

It reconstructs retired fill and the original producer call solely for re-running the existing complete source/native producer proof. Current pointer-store reuse omits three operations from consecutive source-derived address packets; the proof reconstructs only that exact packet and removes the matching tail fill. The original producer must independently prove these deletions again and reproduce every current instruction, source note, label, directive, stride byte and fill. Outer whitespace/empty lines are immaterial; native text and operands remain exact. No compiler-side brute-force simulation, fabricated source function, fake after entry, source trimming or ordinary-JSR interpretation of the cold JMP is used.

The certificate exposes the actual raw JSR and cold-JMP rows, code/table bounds and original source names. Names owned by the certificate have explicit deinit/error cleanup; source names borrow the Program lifetime. Generic regional, lookup-isolation, source-call and observer gates remain unchanged. No production consumer uses this API yet. It is not an index-bound or relocation licence for arbitrary subsequent edits: a consumer must bind/reprove its own current actual input and source/effect/physical obligations.

Initial replay correctly declined optimized pointer stores until their exact producer recipe was reconstructed. Preserve that diagnostic (`unit-diagnostic.log` / `producer-diagnostic.log`), rather than allowing arbitrary missing address effects. A negative test initially expected a legitimate different residual fill amount to be rejected; that is not a valid obligation of this certificate. The final test rejects invalid negative padding instead. Certification of an already supplied valid layout does not license moving bytes between two images. R265 compaction remains unaccepted.

## Tests and current limitations

Three substantive tests cover both actual complete applications, a renamed eight-trip source and native/source faults. Faults cover wrong JMP/JSR/target, decimal guard, stride, forced-byte lookup, cache destination, counter, invalid fill, reuse accounting, first-store Y, pointer high literal, extra cache write, extra private/cold/interior/source entries, missing annotation, exported helper, changed source arithmetic/trip count and hardware observer. Full original source serialization must remain unchanged. The safe filtered test set has six entries. All1,696root tests pass. A fresh checked full host run passes241language/571compile-fail/9runtime-fail/109smoke cases with all350timing rows exact; all356corpus PRG/ASM/labels/full normalized maps,103module PRGs/818sidecars and117source archives stay exactR268.41freshcandidate CLI controls cover both ABI families, division/guards and all3applications; final41installed emissions are checked again. See the round proof for source/compiler/artifact hashes.

No new VICE run is justified for this unused host-only API. Transfer prior target timing/resources/VICE only after exact normal images are checked. No agents, git mutation, compiler flags, new source features or public/module ABI changes. Goal active.

## Next integration

1. Add an explicit continuation-aware regional preparation path. Original defaults remain fail-closed. The existing selector lookup may admit only the certified exact cold JMP row/target. Caller control may admit only the certified real generated JSR row/target. Do not manufacture an ordinary Program function for the entry.
2. Bind the generated stride load to the original finite caller/capture/native entry/table proof before projecting its origin or using its index bound. Keep actual native code for all control/effect/layout checks.
3. Extend transitive read/write queries through that exact callable packet and real tail continuation. Scan its actual fast path and original helper; do not infer a general call-preserves summary from the marker. The source/count/native proof and scratch disjointness still run.
4. Extend invariant argument packets to the high component of an original full u16 argument. Preserve low-byte publications and full typed parameters. Prove X/NZ death through the actual entry's first real kill on every binary/decimal path. Prefix observers, CFG must-publication, source/target stability and fixed code/data extent remain required. Measure actual normal output; keep all inputs and regressions.
5. Reuse actual native instruction identity, source/full-parameter checks, ordered journals and raw hardware provenance for moved high packets. Any transient X difference needs a scoped actual kill proof, not a blanket register mask or CPU repair. Run Peddle first, settled VICE once a real candidate passes the full checks.
