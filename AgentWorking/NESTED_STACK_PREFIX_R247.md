# R247: retained nested stack call trees

Baseline is installed R246 `4a93dc6e…`. Final checked normal CLI is `3f71768c…`; measured development CLI `549441bf…` differs only by isolation of an older unit test. All 34 measured profile/paired PRG, assembly, label and full normalized-map outputs are independently re-emitted exact by final CLI. No source feature, flag, source rewrite, smaller declaration, ABI or arena policy change. Main thread only; goal remains active.

## Extension and safety proof

The unchanged source recurrence algebra already follows acyclic private full-word helpers and proves `s' = 2*s + 9*i + 0x305` in the original nested benchmark. The existing retained-prefix consumer now also uses the shared doubling summary, with a new native closure certificate. The first `n-1` iterations can be summarized in binary mode, retaining the entire last actual original top-helper/descendant call tree. Count0..3 and decimal mode retain all original calls; the original full source helper code, typed formals, frames, real JSR/RTS and parent/control protocol remain. This is a loop algorithm improvement, not a per-call ABI cost reduction.

The new certificate admits only the original helper closure, acyclic forward native CFGs, exact complete disjoint all-context-known source stack frames and original SP/FP writes. Every actual read must have a fresh definition in this iteration; top-level complete parameters are proved staged by the existing consumer, and child calls require their full parameters defined. Calls recursively propagate definitions and possible writes. A must-definition meet at EVERY return requires every possibly written arena byte to be fresh on every returning path: skipping prior iterations cannot leave stale conditional local writes in final memory. Child/parent values, allocated frame gaps and unused declarations are not fabricated. Unknown/inherited reads, control-byte reads, hidden effects, callbacks, HW stack effects, cycles, overlapping sibling frames, interior entries and unknown source notes decline. Existing whole-source image/observer/arena/capacity/trap guards remain, and all original source entries/RTS FP AND SP facts are re-proved after bounded growth.

The independent native checker aligns only the old final selected top-helper invocation AND its actual descendants with the retained actual final call tree. It checks every retained entry/return raw AXYP/HWSP, FP/SP and full typed formal bytes; real calls validate their own actual PC+2/high-low return payloads before static-call-site/SP/byte-role correspondence. All other source boundaries remain ordered. Complete final mapped source data, physical arena/ZP/outside-image RAM and hardware roles match. No CPU, argument or memory value is substituted. Removed pure call trees and private intermediate write journals are explicitly unavailable, not manufactured or claimed identical. Every original/retained call is counted; decimal/small contexts must have all original calls.

## Performance, size and memory

Each of the original explicit-stack, default-stack and real-call-stack nested profiles changes identically:

| Measurement | R246 | R247 |
| --- | ---: | ---: |
| Original binary protocol, 256 cases | 2,650,193 cycles | 151,484 cycles |
| PRG bytes | 345 | 499 |
| Loaded bytes | 343 | 497 |
| Resident working bytes | 13 | 13 |
| Declared software arena | 256 B | 256 B |
| Observed arena write high-water | 17 B | 17 B |
| Additional timed hardware stack | 8 B | 8 B |
| Distinct used ZP bytes | 6 | 6 |

This is 94.284% fewer sampled protocol cycles with154B more code. Keep48 count1..3 regressions of9cycles per profile (144 total); count0 stays. Full native adverse grids retain decimal fallback costs up to30cycles, not hidden by binary profile averages. All 27 other profiles are unchanged, including static siblings. In particular configured real-call-static nested remains332B/2,973,917cycles; ordinary static nested260B/73,311cycles already has a different closed lowering. These are original complete source/ABI comparisons, not pure calling overhead or competitor parity.

All30profiles freshly measured both compilers,7,070cases each. Four original first-class static/stack addition/comparison source artifacts also freshly measured:2,048 total cases, unchanged1049/1023B and685056/702112cycles,637/669B and254294/268504cycles. Full declared types, widths, capacities and layouts stay.

183,948 additional full-source native pairs cover original protocols, all64 flag contexts including decimal, all256counts, carry/word edges and all65536seed values at active counts4/5 for the primary profile. Original/retained actual source boundaries16,412,232/6,934,520; full physical parameter bytes62,337,864/24,427,016; real JSRs8,206,116/3,467,260, with own actual return bytes16,412,232/6,934,520. All6,934,520 retained boundaries compare raw, including descendant functions. Full-main additional HW peak10 matches (scope includes harness/main callers, distinct from timed benchmark peak8). All positive timing deltas remain in native case files. The native mixed-mode totals are a separate workload distribution, not the94.284% binary protocol claim.

Three complete applications are byte-exact at35058/7518/7677B. All356corpus inputs/350fresh host timings,117source archives,103module PRGs/818sidecars remain exact. Original321history remains−6654B/−124290hostcycles;35additive inputs stay separate. No application improvement or RAM saving is credited in this round. All prior short-case regressions and rejected prototypes stay in history.

## Verification and provenance

Nine targeted Debug stack-prefix tests pass, including native uninitialized formals/locals, partial writes, callbacks/control reads/interior entries/unknown events. Seven complete-source public/SP/FP/arena/HW/code/opaque controls decline byte-exact. Four actual code faults (wrong decimal mask, unbalanced status pull, missing count restoration, wrong formal high byte) fail independent native execution. Final full unit/report suite, full241/571/9/109host suite,74sections and one settled before/after normal-IRQ VICE batch of36binary/decimal cases verify behavior. VICE wrapper changes only same-width BASIC SYS digits and adds external checks; original code/data remains exact. No repeated full-app VICE run is needed for byte-exact apps.

The full suite initially found one old transient-store test comparing its early input with FINAL output and assuming it always shrinks. It now invokes the actual store-removal pass in isolation and retains its exact store-count/call/frame checks. The initial failing log and development build are retained. Final source-bound compiler re-emits all34measured outputs exact; full host and unit/section checks run final compiler. No production guard was relaxed to satisfy the test.

Next choose a reusable retained-call consumer for configured static closures (measured large gap above) versus broader application recurrence/address loops. Reuse the closure must-definition/final-write proof, but prove actual static storage origins, full final locals and continuation/observer behavior rather than clearing stack/source configuration. Continue relative-stack and code compaction only with measured benefit/proof effort; preserve all declared/public/module semantics and size/memory histories.
