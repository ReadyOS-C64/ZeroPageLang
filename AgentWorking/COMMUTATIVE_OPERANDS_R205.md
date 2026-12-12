# R205: retain available operands across commutative ALU operations

R205 is verified against installed R204 `72789fda…`; the new Debug compiler is `7d924bd3de95f0cd07714c48203f007f4ab841bce2ae72e612e9c3e4cb1cb496`. Main thread only. Source declarations, APIs, ABI and all98 preserved source/refactor inputs are unchanged. The complete record is [round205-commutative-operands.json](optimization/round205-commutative-operands.json), with original/prior snapshots, code, drivers, source archives and implementation patch beside it. The record replay checks6,146 hashes.

## Measured impact

All24 existing profiles remain in the analysis, including both static and stack conventions. Counts below are aggregate cycles over each unchanged input protocol, not wall-clock compiler speed or a weighted application score.

| Profile | PRG bytes before → after | Protocol cycles before → after | Cycle reduction |
|---|---:|---:|---:|
| Default static leaf control | 200 →197 | 1,072,465 →1,029,585 | 3.998% |
| Default static nested control | 293 →287 | 2,392,237 →2,306,605 | 3.580% |
| Expression static leaf | 234 →228 | 1,017,145 →931,385 | 8.431% |
| Static addition control | 258 →252 | 1,152,085 →1,066,325 | 7.444% |
| Masked static leaf | 265 →259 | 1,194,965 →1,109,205 | 7.177% |
| Byte nested static | 279 →276 | 1,327,290 →1,278,190 | 3.699% |

Other18 profiles are exact PRG/ASM/label/map matches, including every stack counterpart and the three original explicit-static benchmarks. Before timings transfer through exact R204 images. The six changed production profiles have1,382 fresh native calls;18 unchanged after targets reuse4,274 prior calls, maintaining5,656 cases per compiler. Prototype executions are separate repeated evidence, not additional unique input coverage.

Working RAM, zero-page sets, timed/lifecycle distinctions, written/reserved software stack and hardware peaks remain equal. This pass deletes instruction bytes; it reclaims no declared data. Seven of345 full corpus programs save63B and826 cycles;338 images remain exact, with no size/cycle regression. Independent tracing attributes824 cycles to removed loads and2 cycles to a favorable branch-page change in `for_switch_lowering.zp64`; indexed-page cost is unchanged. On the original321 identical-input corpus since R137, cumulative reductions are6,125B/105,112 cycles. These totals are not a universal percentage or a new competitor ranking.

## Implementation and references

`commutative_operands.zig` runs once after the existing late unread-parameter pass. For ordinary owned RAM below `$a000`, it recognizes `LDA left; [CLC/SEC]; ADC/AND/ORA/EOR right` when incoming A is already the exact right byte. It drops the load and reads left instead. A canonical complete AX word form similarly drops both LDX/LDA and swaps both ALU operands. Known immediate RHS bytes are also supported. Memory RHS saves3B/4cycles per deleted load; immediate RHS has a wider new ALU operand, yielding net2B/2cycles per byte.

A narrow `AvailableBytes` wrapper exposes existing owned-byte numbering without changing the prior reload/transfer algorithms. Facts after a match advance through the actual rewritten stream. Complete layout, source-consumer gaps, labels, logical boundaries, bank/stack/control/mode effects, public exports, modules, placements and image observation remain guards. No subtraction/comparison, indexed/MMIO/zero-page operand or unknown effect is commuted. No source policy flags, new labels, publication deletion or CPU/register masks are introduced.

Oscar64's pinned `443e3232…` InterCode.cpp explicitly classifies commutative operations, checks permutations and guards instruction swaps; its adjacent producer/temporary swap informed operand reuse. Prog8's pinned12.3.5 JAR exposes `AstShuffleOperands` in constant folding and separate CPU6502 assembly/IR optimization stages. Those are inspected structural references, not a claim that Prog8 implements this exact accumulator pass. Source/JAR hashes and javap output are retained; no reference code was copied.

## Verification and limits

- 1,409 Zig tests,14 report tests,4 calling-protocol tests;74 section-marker/assembler checks; full production host suite230 language/571 compile-fail/9 runtime-fail/109 smoke. All103 module/placement PRGs and818 module/disk sidecars remain exact.
- 417,792 fresh source pairs over the six changed profiles: every16-bit seed at count1 plus16 edges/all256 counts per profile. Independent wrapping integer oracles, real operand identities/RAM/register values, exact raw A/X/Y/P/SP at every retained instruction and operation-group endpoint, ordered unmodified memory/HW journals and mapped/external RAM agree. D-clear source domain; four rotating SPs. Only independently certified pure operation reads are grouped; all publication/logical-boundary text and actual values remain.
- 9,961,472 separate generated backend pairs over ADC/AND/ORA/EOR, byte/AX and carry-preserving/CLC/SEC/literal forms. Carry-preserving cases cover all65,536 low-byte operand pairs times16 C/D/I/V combinations, including invalid BCD patterns; supplementary families supply all256 status bytes. Word highs are derived permutations, incoming Y is fixed and SP rotates. This is neither a full word-pair/register/SP/status Cartesian grid nor source-language integer-oracle coverage.
- All seven changed fixtures have independent exact-edit/value-fact certificates and golden-host/opcode/page replays. Three additionally have192 coupled native CPU-context replays. Four broader relocation-sensitive fixtures do not claim complete raw-instruction coupled replay; exploratory failures remain outside positive totals. The golden tracer now checks actual string length/pointer/content from explicit assembly-owned pointer equates as well as scalar/memory/hit assertions.
- Six static adverse cases, six per-profile corrupt-input controls and two additional equal-CPU controls detect wrong operand identity with equal-valued bytes and actual extra PHA/PLA hardware activity. No permissive ABI/register/hardware masks.
-20 VICE oracle cases/8steps cover changed expression/byte nested sources and their actual stack counterparts, with normal interrupts enabled.369 PRG/ASM/label/map comparisons bind prototype execution to final production. The corpus binds the combined exploratory prototype only where every byte is exact; profile/source proof binds the commute-only prototype.

The pinned Peddle PLA callback limitation remains; evidence is not a full transistor/bus timing proof. A combined exploratory commute-plus-late-parameter-cleanup prototype saves another8B in the expression profile, but is unshipped in R205. R206 should prove that bounded follow-on cleanup separately, preserving this round as its baseline.
