# R248: configured-static retained-call recurrences

Accepted R247 `3f71768c…` is baseline; final checked normal CLI `027708cf…` supplies the measured outputs. No new syntax, flag, source rewrite, smaller declaration, cleared ABI policy or interface pruning. Original complete first-class static/stack examples, source/import hashes and memory artifacts stay. Goal active; main thread only.

## Shared proof and static consumer

R247's native all-path fresh-definition/final-write analysis is extracted into `fresh_call_tree.zig`. The stack wrapper retains its exact all-context source frame/FP/SP/domain guards and disjoint full allocations. Its emitted images and measurements remain exact. The core takes independently bound real function entries, full typed parameter requirements and actual byte identities; it does not manufacture a stack arena for static code.

The new late static consumer uses the unchanged original private acyclic helper algebra and existing binary linear/doubling recipes. It summarizes the first n−1 pure iterations and keeps the complete last original top-helper/descendant call tree. Actual helper code, full u16 formals, frame/data layouts, real JSR/RTS, all original source labels/notes and declared interfaces remain. Small counts0..3 and decimal mode retain all old calls. This is algorithmic loop optimization, not a per-call ABI cost claim.

Static ownership is proved against actual complete ordinary source frames and compiler argument words, with model disjointness and physical bounds. Only the full inherited state/index words start fresh. Every other actual read requires a definition in the current iteration; child calls require all their complete typed parameter bytes. Every possibly written byte must be freshly defined on EVERY returning path, preventing skipped iterations from leaking old final locals/scratch. Calls are acyclic, native branches forward, and a must-call meet proves every staging path executes the required top call. Exact PHA/PLA depth meets and zero local depth on every return admit balanced hardware spills; all other SP effects/observers decline.

The nested static tree preserves Y. The leaf tree overwrites Y, but actual caller staging proves incoming Y dead before any read or call. Admission requires either this proof or full body/tree Y preservation. The original counter-zero definition, header/latch, all-entry seals, source/native/physical-image/hardware observers, bounded growth and exact branch range checks remain. Growth repeats full image/origin admission; it does not clear source options to reuse a stack certificate.

## Measured performance, size and memory

| Original configured-static profile | R247 cycles | R248 cycles | Fewer cycles | PRG bytes | Working bytes |
| --- | ---: | ---: | ---: | ---: | ---: |
| Real-call leaf, 256 binary protocol cases | 1,604,077 | 130,663 | 91.8543% | 250 → 378 | 17 → 17 |
| Real-call nested, 256 binary protocol cases | 2,973,917 | 151,029 | 94.9215% | 332 → 484 | 23 → 23 |

Loaded bytes248→376 /330→482; growth128/152B is real code growth, not a size saving. Both static profiles have no software arena, use2distinct ZP bytes, and retain their original HW peak. Each keeps48nine-cycle count1..3 regressions (96total). Native mixed-mode grids retain decimal fallback costs up to30cycles. Every positive delta remains in case histories. Count0 stays.

Original configured-stack siblings remain384B/131889cycles leaf and499B/151484cycles nested. Their software reserve, full frames,17B nested arena write high-water, HW and ZP footprints stay. These are comparisons of complete source/ABI lowerings with algorithmic reductions in both conventions; they are not pure call overhead. All28other profiles are byte/cycle exact, including the R247 stack targets after core extraction.

All30profiles freshly measured both compilers,7070cases each. Four original static/stack additions/comparison sources freshly measured over2048totalcases stay1049/1023B and685056/702112cycles,637/669B and254294/268504cycles. Their full types, first-class ABI/arena artifacts and capacities remain.

302856additional full-source native pairs include all65536word seeds at active counts4/5 for BOTH changed profiles, all256counts, all64flag contexts with decimal fallback and original protocol/word/carry edges. Raw CPU and complete typed formal bytes at all5273352retained source boundaries match, including actual descendants; all other source boundaries remain ordered. Original/retained actual source boundaries13919792/5273352, physical parameter-byte observations50227760/15642000, JSRs6959896/2636676 and checked own actual return bytes13919792/5273352. Full-main HW peak8/11 matches respectively (scope includes harness/main callers, distinct from timed protocol). Static plans have capacity0 and absent software FP/SP: metadata0 records absence, not an invented emulated register value. Hardware SP is always actual and checked.

Actual main/JSR/RTS/PHA/PHP/PLA execution, own PC+2/high-low return payloads and complete final mapped source data, actual ZP/outside RAM/output writes and hardware roles are checked. Only the old last complete call tree aligns with the retained tree. Removed private call trees/write journals are unavailable; no identical dynamic call-count/intermediate event claim, CPU/argument substitution or arbitrary data masking. Independent binary numeric oracles and required input reads remain.

Three complete apps are byte-exact35058/7518/7677B; all356corpus images/350freshhostmetrics,117source archives,103modulePRGs/818sidecars stay exact. Original321history remains−6654B/−124290hostcycles and35additive inputs separate. No new application speedup, RAM saving or competitor parity claim.

## Validation and retained diagnostics

1618full ReleaseSafe unit/report tests; six targeted Debug static tests; nine earlier shared-stack Debug tests; full241language-pass/571compile-fail/9runtime-fail/109smoke host suite;74section checks;302856native pairs and one settled four-image normal-IRQ/KERNAL VICE batch72binary/decimal cases pass. Thirty-four final normal outputs are byte/asm/label/full-map bound;15fresh installed checks follow the frozen audit. Unit log5Gexecution/2Gcompiler peak RSS is an uncontrolled sample with a different test set, not a memory improvement claim.

Native negatives reject stale full formals/locals, partial final writes, skipped top calls, unbalanced spill joins, callbacks, interior entries, Y clobber and unknown source notes. Seven complete-source public/formal/scratch/HW/code/opaque/public-helper controls decline exact; four actual binary faults (decimal mask/status pull/count restoration/formal high) fail the independent checker.

Initial static admission failed a scratch owner spelling (`compiler` versus the model's actual `compiler:scratch`); guard identity corrected, no constraint weakened. The leaf staging also required the explicit incoming-Y-death and all-path-call proof before admission. Temporary diagnostics are removed; failing logs retained. The old all-iterations real-call checker correctly rejects the transformed leaf's first retained call as the old LAST call; it remains unchanged. Matrix routing now requires dedicated full-source prefix proof for both static and stack transformations, with the old rejection saved. The before matrix's actual loaded runner snapshot/hash is preserved; adding static routing affects only new static outputs.

Copied stack-specific negative fixtures observing$f7/$f9/$c800 were inapplicable to a static ABI that allocates none of those controls. Replace with actual bound formal/scratch addresses and exported helper, not a false blanket rejection of unrelated RAM. The production guard was not relaxed. Source/stage inventory also corrected an audit-script34-versus24 count typo. These attempts are retained, never installed.

Next focus actual complete-app pure helper costs inside renderer loops versus size reclamation of existing fixed-extent padding. Measure real call/staging frequency and live consumer flags/registers before choosing reuse of existing leaf recipes, invariants or specialization; keep all screen/color writes and source/public/module contracts. The large application gaps still justify work; avoid interpreting this specialized recurrence gain as general app or competitor performance.
