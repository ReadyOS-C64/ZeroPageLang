# R272: private call-input dead values

Status: accepted and installed; final checks and all 41 fresh installed CLI emissions match the checked compiler. See `optimization/round272-call-input-dead-values.json` and its final installed audit. Main thread only; no git mutation.

## Change and safety

Remove pure register/flag setup when every output is dead, using the actual private callee prefix as an explicitly proved kill at one real source call. This applies existing source-aware CFG liveness across a proved private edge; the default call/return barriers and public ABI remain intact. Full source ASTs, parameter types and widths, source consumers, ordinary memory reads/writes, stack guards, frame reservations, FP/SP, real calls and return cells remain. No language feature, flag, allocation contract or register-clobber promise was added.

Eligible instructions are byte-immediate LDA/LDX/LDY, canonical register transfers/increments/decrements, CLC/SEC/CLV. All written outputs must be dead, including N/Z/C/V. Mark each candidate removed before proving it; iteratively revalidate all accepted removals against final retained effects. No mutually recursive or obsolete callee summary may authorize deletion. Calls must rebind complete original source edges to actual normal function entries. Whole-image code/HW/address observation, private memory, public/module/placement and inline-assembly gates retain conservative fallback.

The pass runs after saved-frame static bridges and before literal stack guards. It anchors the original entry of later source/runtime code scopes containing conditional control and a backward edge by returning necessary prefix savings as unreachable zero-filled tails. This defers some size savings without executing replacement instructions. Trailing structural labels are eligible only if no actual control reference enters them. Final image gates and branch spans are rechecked. Images below $0200 decline the fixed-width proof. Independent emitted instruction/label/map checks verify the loop anchors.

## Measurements against installed R271

All original 34 profiles and four additional controls were freshly emitted. Changed controls rerun the full original shared protocol; unchanged timings/resources transfer only through exact PRG/ASM/labels/full normalized map identity. Duplicate control rows are preserved, not counted as independent source examples.

| Original profile | Cases | Cycles before → after | Reduction | PRG bytes before → after |
|---|---:|---:|---:|---:|
| zeropage-stack-leaf | 225 | 131,889 → 130,861 | 0.779443% | 384 → 382 |
| zeropage-stack-nested | 225 | 149,942 → 147,372 | 1.713996% | 494 → 494 |
| zeropage-xor-static-xor | 225 | 1,421,845 → 1,356,379 | 4.604299% | 257 → 254 |
| zeropage-xor-stack-xor | 225 | 2,161,882 → 2,009,128 | 7.065788% | 360 → 358 |
| zeropage-masked-stack-leaf | 225 | 1,460,345 → 1,438,905 | 1.468146% | 293 → 291 |
| zeropage-byte-stack-byte_nested | 257 | 2,313,263 → 2,214,549 | 4.267306% | 339 → 337 |
| zeropage-real-call-static-leaf | 225 | 130,663 → 129,635 | 0.786757% | 378 → 376 |
| zeropage-real-call-stack-leaf | 225 | 131,889 → 130,861 | 0.779443% | 384 → 382 |
| zeropage-real-call-stack-nested | 225 | 149,942 → 147,372 | 1.713996% | 494 → 494 |
| Division, stack-parameter wrapper | 5,879 | 42,548,723 → 42,478,175 | 0.165805% | 558 → 553 |
| Division, static-parameter wrapper | 5,879 | 41,808,699 → 41,785,183 | 0.056247% | 504 → 503 |

Division variants share one static arithmetic engine; the stack variant is not an all-stack engine. Original 5,879-case timing/status/SP domains and canonical 5,687-case resource grids remain separate. All allocations, resident working storage, arenas, zero-page reservations and measured HW/software-stack peaks remain unchanged. Loaded-code savings are not working-RAM release. Nested stack, stack XOR and byte nested retain respectively 7, 9 and 4 padding bytes to protect later loop placement.

All three complete applications are byte-for-byte R271 in PRG, assembly, labels and normalized maps. R271 renderer results remain 80,303,000 / 80,925,080 cycles over 4,608 cases per application; there is no new complete-application gain in R272. PRGs remain 7,518 / 7,677 bytes and resident working storage 262 / 250 bytes. Prior full-application native and 46 interactive VICE steps transfer only through these exact identities.

The host corpus has 356 inputs / 350 measured timings: 59 changed images, 297 exact; 311 fewer loaded bytes and 7,986 fewer host-emulated cycles, with no per-case regressions. The original 321-input round delta is −251 bytes / −4,090 host cycles; additive 35-input delta is −60 / −3,896, separately. Cumulative original 321-input savings against saved pre-optimization baseline are 6,933 bytes / 130,532 host cycles. These sums are corpus metrics, not a percentage for a complete program. All 117 source archives, 103 module PRGs and 818 sidecars remain exact.

Scalar game core: 3,277 → 3,277 bytes, 412,661 → 411,781 cycles. Integration game core: 3,521 → 3,520 bytes, 425,731 → 424,852 cycles. Zero-page game core: 3,570 → 3,570 bytes, 424,729 → 423,849 cycles.

## Verification

ReleaseSafe compiler with runtime safety checks: SHA-256 `291761894d300973b14d69d24da23120f8005ebe540c3ada296ca408dfe8ac4c`; all 273 production source files bound by hash. 1,709 root tests, 8 filtered Debug entries (five new substantive tests), full host 241 language-pass / 571 compile-fail / 9 runtime-fail / 109 smoke and 74 section checks pass. Two backend bridge expectations preserve their complete pre-pass ordered checks and additionally assert final real call/parameter/SP/storage behavior. The word-zero final-pipeline test composes this pass while retaining its pass-specific checks.

165,147 actual before/after native pairs across 32 domains pass, with no per-case regressions: original 225/257-case controls, both original 74,240-case full-word XOR grids, both 5,879-case division domains and 128 status/SP supplements per changed control. Supplements cover all 32 D-clear C/Z/I/V/N combinations and SP 0/127/249/253. D-clear arithmetic/address ABI remains unchanged.

Independent opcode effects execute each old-only pure instruction and verify exact old CPU effects. Only its individual outputs become pending, with provenance tied to the named real private callee. Every actual instruction/source consumer rejects pending reads even when raw values happen to coincide; only actual common overwrites clear pending state. RTS and final CPU require all raw state equal. Complete original functions, typed parameters, FP/SP, virtual source/parameter carriers, ordered retained reads/writes/MMIO, output/input/canaries and ordinary final memory remain checked. Each side validates its own actual JSR/RTS payload and independently reconstructs all 256 hardware-stack cells from its actual initial bytes and own bus-journal last writers. No global masks, fake source entries, CPU repair or synthetic after producers.

Six independently assembled real opcode/operand faults reject. Inserting actual PHP/PLP before an entry kill in both images (paid from existing guard fill, same physical extent) rejects a pending flag read while raw CPU values are equal; disabling only that PHP pending-read guard allows the full strict original case to pass. A separate metadata-only last-writer fault preserves raw CPU and HW bytes and fails independent journal derivation. These adverse controls never enter performance totals.

One settled twelve-image before/after normal-IRQ VICE batch passes 108 original source cases / 24 steps: static/stack XOR, static/stack-parameter division and stack nested byte/word calls. The external same-width BASIC SYS harness retains all original native code/data, calls actual original main, checks output oracles and real FP/SP restoration. Five alternating normal CLI+assembler samples keep host compile costs separate; no host-speed claim.

## Rejected iterations and tradeoff

The initial unpadded build passed native correctness but shrank scalar core by 7 bytes and regressed it by 128 cycles (412,661 → 412,789) due to hot branch layout. It was rejected and never installed; full artifacts and recovered checked sources live under `round272/unpadded/REJECTION.json`. The first padded build conservatively rejected unreferenced structural tail labels and missed core-fixture gains; archived separately under `padded-structural-fallback/REVIEW.json`. Final layout protection fixes the observed regression while retaining some unreachable padding. Size proof did not override behavioral/performance evidence.

## Reference lesson and next selection

Pinned Oscar64 `NativeCodeGenerator.cpp` JSR use/preserve liveness and `NeedsLive` read handling informed the call-aware liveness technique; Prog8 optimizer sources remain a second reference. ZeroPage proves actual callee entry effects and original source consumers rather than assuming a generic caller-clobbered ABI. No competitor benchmark rerun or upstream implementation copying.

The next substantial work follows the user’s three priorities: broader recurrence/loop transformations, lower software-stack costs, and safe complete-application coverage. Rank repeated dynamic savings and reusable proof against implementation/validation effort. Do not expand isolated tiny packets merely because they match. R271’s measured repeated D guards (3,732,480 cycles/application-domain) and fast JMPs (1,119,744) are gross overlapping opportunities, not accepted savings. Compare a reusable loop-entry/decimal-context certificate with broader address/induction recurrence coverage and remaining frame/parameter traffic. Keep full original decimal/direct-entry/status/SP and source contracts; substantial application gaps remain.

Canonical 5,687-case division resource refresh: stack wrapper 41,131,187 → 41,062,943 cycles, resident working 23B, arena 256B, allocated high-water 8B, timed written high-water 4B, normal additional HW peak 8B and lifecycle ZP 6B; static wrapper 40,416,699 → 40,393,951 cycles, working 29B, no software arena and lifecycle ZP 2B. All resource values are unchanged. The native checker includes the external caller’s extra two HW bytes in its separate peak field.

Host compile+assemble medians (five alternating samples): spreadsheet 1123.54 → 1126.26 ms, tictactoe_original 1668.15 → 1692.32 ms, tictactoe_idiomatic 2009.37 → 2020.53 ms. The additional pass adds proof work; target gains do not imply host compiler speedups.
