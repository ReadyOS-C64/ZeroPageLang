# Round 31 independent zero-low word comparison proof

Before compiler `209eb8883c852e44140c566b81a5d20d48383b13095f29c8f032d0270e7d52ed`; after `399fbe175432d40e8c9c2c317eaef2fa3d623560688060f6571307153fe7af1c`. Actual producer `d731954fe18939823d29391c5453abf55133efe2c2da43452d594e1f5f1fb126`, planner `2d3623bf6077eba542c18912529a03ba05fe7c1ec8be3a93e110f705f8c1ae52`, query `0f5b4837e12372ddb0ae2bd7c062193cf03ac3c66bb17bbea3d12f93ad871542`. All coherent graph dependencies exactly match the actual frozen production trace source.

**2,544,512 paired native cases pass, including 1,272,256 D-set pairs.** Each pair executes both binaries: 5,089,024 individual phases. Six complete source entry pairs (12 runs) and three core binary-identity controls are separate.

| Matrix | Paired cases | D-set pairs |
| --- | ---: | ---: |
| 37 actual-pass assembly graphs | 1702784 | 851392 |
| Three actual CLI comparison profiles | 841728 | 420864 |

Twelve graph shapes cover BCC/BCS at H=0/1/2/127/128/255, each exhausting all 65,536 A/X pairs in D=0 and D=1. All 37 graphs additionally cover A/X edges at all 64 physical flag combinations. Independent unsigned comparison/carry and unchanged-A formal-store oracles, exact A/X/Y/P/SP, all 256 ZP and stack bytes, and full C000–C2FF source RAM pass. The fixed-origin primary graphs save exactly three cycles for unequal high bytes and four for equal highs. Fixed C100 data prevents a meaningful synthetic PRG-footprint comparison; real compiler sizes are measured separately.

Negative controls retain complete binary identity for live N/Z/void return/PHP/one-path observations, header and low-entry labels, alias references, nonzero/memory CMP, equality consumer, nonliteral CPX, ASM, unknown/numeric/offset/indirect controls, raw-data targets, code-address exposures, calls, mode barriers and cycles. Unused co-labels remain valid. The independent checker rejects 28 counterfactual unsafe edits and replays all 37 actual graph selections; these text checks are not native pairs.

Three CLI profiles (default/scratch/scalars) exhaust every u16 in D0/D1 for two representative comparisons, then test all sixteen functions at eighteen word boundaries and every flag combination. Independent complete physical-P/AXY/SP oracles, unsigned return values, finite void-loop formal mutations, every source/formal byte, all ZP and stack bytes, and application guards pass. No ADC/SBC appears and no flag, frame, pointer-looking integer or ordinary-word masks are used. Selected edge cases may overlap exhaustive inputs; counts describe executions. Bare `return;` remains rejected; valid void controls use compare-only finite loops with literal assignments, exposing NZ on exit without new syntax.

All six D0 complete entries pass. Wide-index variants validate 3,078 hooks (3,077 assertions and pass) plus independent full 1,280-byte A/B array oracles. Source objects before cleanup, raw endpoint CPU, actual user-callee CPU, BASIC142 restoration, live caller stack and guards match. Typed identity is limited to source pointer parameters. The three core PRGs are wholly identical and reuse their accepted R30 entry proof. Native final top RTS is not executed; its six cycles are excluded.

| Whole entry | Before cycles | After cycles |
| --- | ---: | ---: |
| focused default | 742 | 704 |
| focused scratch | 742 | 704 |
| focused scalars | 2126 | 2084 |
| wide default | 730726 | 710742 |
| wide scalars | 701864 | 681624 |
| wide scratch | 703963 | 682699 |

Actual pre/post-word trace buffers have triple complete-PRG identity against fresh pinned compiles and frozen actual outputs for nine native sources and all 288 corpus images. An independent proof checks CPX/BNE/CMP0 continuity, unique internal join/co-label entries, unobserved code addresses and known control, carry algebra, and fresh all-successor NZ liveness on the final surviving graph. The exact final-to-final audit matches all sixty native and thirty-seven corpus reductions. Only the BNE/CMP0 pairs disappear: every other raw assembly line/comment/instruction/data directive/label and complete ZP policy/claim/parameter/lifecycle plan is identical. All 103 module/placement controls remain binary-identical. No opaque generated-text normalization is used.

The official +132-cycle word-boundaries layout regression remains in `round31-regressions.json`; targeted function cases have no slowdown and are a separate scope. No R31 VICE run; the last actual stock-ROM/SYS/RTS restoration gate is R30.

Evidence: `round31-native-{graphs,words,entry-partitions,provenance}.json`, `round31-word-proof.json`, and `round31-alias-validator.json`. Exact source/compiler/PRG/verifier/stage hashes and private paths are in provenance. Raw artifacts remain under `build/word-zero-qa-agent/` and `build/x-trace-agent/round31/`.
