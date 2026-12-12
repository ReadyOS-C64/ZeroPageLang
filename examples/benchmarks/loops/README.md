# Runtime affine-sum benchmark

`affine_sum_static.zp64` computes three wrapping word sums, each twice through separate real call sites. Count is`u8`; seed, induction and accumulator remain`u16`. It uses the default static ABI and source-declared memory regions.

| RAM | Value |
| --- | --- |
| `$C100` | byte count |
| `$C101` | unused input canary |
| `$C102–$C103` | full little-endian word seed |
| `$C110–$C111` | seed + sum of `3*i+7` |
| `$C112–$C113` | seed + sum of `7*i+509` |
| `$C114–$C115` | seed + sum of `256*i+65535` |

Each sum covers`i=0..count-1` and wraps modulo65536. Inputs are volatile runtime reads; each output is written twice.

R225 measures this additive example against the saved R222 compiler using the same256 cases:16 full-word seed edges×16 counts including0/1/254/255. Keep every short-trip regression and PRG growth alongside long-loop savings. This does not replace the existing30-profile calling matrix or whole-application comparisons. Matched static/stack/real-call controls remain under`../calls/` and are measured separately.

An experimental full-stack version encountered existing unsupported stack multiplication and long conditional-branch lowering. It is archived with its assembler failure under`build/opt-after/round225/rejected-benchmark-attempts`; it is not an accepted performance comparison. The plan records that stack-coverage follow-up. See`AgentWorking/CLOSED_AFFINE_REDUCTION_DESIGN_R225.md` for candidate status and proof limits.

## Matched additions pair (R226)

`affine_sum_additions_static.zp64` and `affine_sum_additions_stack.zp64` use identical full-word additions, values, six real helper calls and ports. They differ only in explicit `callconv` declarations and the stack frame arena. The existing multiplication-form example above is retained separately.

Over the same256 input cases, the static pair uses920 PRG bytes/15644288 timed cycles; stack uses1214 bytes/28914688 cycles. Static saved R225/current output and timings agree exactly. Saved R225 cannot assemble the stack pair because two conditional branches exceed range, so the stack measurements are a new executable baseline, not a claimed speedup.

Static:918 loaded RAM bytes including27 working bytes, two distinct ZP bytes, four additional hardware-stack bytes. Stack:1212 loaded bytes including two working bytes, **plus a256-byte declared software-stack arena** at `$C8F9`,11-byte observed arena write high-water, six distinct ZP bytes (including SP/FP) and six additional hardware-stack bytes. Reserved capacity, touched high-water and loaded working storage are different measures. Runtime inputs and complete outputs remain checked independently. See [R226 evidence](../../../AgentWorking/STACK_CONDITION_RANGE_DESIGN_R226.md).

## Mixed-width comparison pair (R227)

`mixed_compare_static.zp64` and `mixed_compare_stack.zp64` produce masks for all six comparisons in both operand orders. Inputs: full little-endian word at `$C100–$C101`, byte at `$C102`. Outputs: word-vs-byte mask at `$C110`, byte-vs-word mask at `$C111`. Bits1/2/4/8/16/32 represent `==`, `!=`, `<`, `<=`, `>`, `>=`. Both helpers run twice through four actual source calls. The files differ only in explicit calling convention and stack arena.

Across256 identical runtime cases per compiler/source, R226→R227 stack size838→693B and cycles389624→276184 (29.1% fewer); static637B/254294cy is exact. Stack loaded836→691B includes two working bytes; the256-byte source arena is unchanged, while observed arena write high-water falls6→4B after two unused compiler scratch bytes disappear. Hardware peak4B and distinct ZP6B stay. Static loaded635B includes14 working bytes, with hardware peak4B/ZP2B. No measured per-case regressions.

R227 also remeasures the unchanged additions pair above: static920B/15644288cy remains exact; stack1214→1178B/28914688→27344896cy (5.4% fewer), with source arena256B/write high-water11B, loaded working2B, ZP6B/HW6B unchanged. The R226 measurements remain the saved baseline. No source width, values or arithmetic were changed to obtain these gains. See [R227 evidence](../../../AgentWorking/MIXED_WIDTH_STACK_COMPARE_DESIGN_R227.md).


R228 retains both calling conventions in every comparison: the additions pair
remains static920B/15,644,288cy versus stack1,178B/27,344,896cy; mixed comparison
remains static637B/254,294cy versus stack693B/276,184cy (256 cases/source). Working
storage, ZP/HW and stack arena reserve/high-water are unchanged. The new round's
gains are in the unchanged complete Tic applications: 5.315% fewer idiomatic
board-renderer cycles and about4% fewer startup/first-render cycles, at unchanged
7,677B/7,518B image sizes. These are separate application/kernel series, not
cross-ABI or competitor scores. [Scope and proof](../../../AgentWorking/APPLICATION_LEAF_REGIONS_DESIGN_R228.md).

## Declared static recurrence coverage (R229)

The same additions sources now measure static920→1037B and15,644,288→6,228,096 cycles over256 identical cases (60.189% fewer cycles), versus unchanged stack1,178B/27,344,896cycles. Six real calls and full original values remain. The static code grows117B; loaded RAM918→1035B, working27B/HW4B/ZP2B stay. Sixteen count-one cases each regress40cycles. The stack arena remains256B reserved/11B observed write high-water, loaded working2B/HW6B/ZP6B.

Both mixed-comparison sources remain static637B/254,294cycles and stack693B/276,184cycles; stack arena256B/4B observed high-water stays. Static/stack timing now includes different loop optimizations, so this gap is not solely parameter-calling overhead. The remaining self-doubling third helper is the next recurrence target. All prior baselines and per-case regressions remain in [R229 evidence](../../../AgentWorking/DECLARED_STATIC_AFFINE_DESIGN_R229.md).

## Self-doubling recurrence coverage (R230)

The unchanged third helper now uses the shared closed reduction. Static additions1037→1049B and6,228,096→685,056cycles over the same256cases:89.0006% fewer cycles, no new per-case regression. Loaded RAM1035→1047B; working27→29B because the full unused word temporary declaration remains. HW4B/ZP2B stay. Against the separately retained original920B/15,644,288cycle baseline, this is95.62% fewer cycles with129B more PRG/loaded RAM and2B more working storage. Prior-round regressions remain recorded against their own baselines.

Stack additions remain1178B/27,344,896cycles,256B arena/11B observed high-water, working2B/HW6B/ZP6B. Both mixed-comparison siblings remain637/693B and254,294/276,184cycles; the stack comparison arena is256B/4B high-water. The static/stack difference includes different loop optimization, not just calling overhead. Other doubling lengths are behavior controls and do not replace these original performance sources. [R230 full proof](../../../AgentWorking/SELF_DOUBLING_AFFINE_DESIGN_R230.md).

## Stack word operand coverage (R231)

The unchanged stack additions source shrinks1178→998B and uses27,344,896→17,687,296cycles over the same256cases (35.3177% fewer), with no per-case regression. Loaded RAM1176→996B, loaded working2B/ZP6B stay. Reserved arena256B and complete9/9/11B frames stay; observed arena write high-water11→7B and additional HW peak6→4B. Full word temporary assignments are independently checked in A/X where existing forwarding removes unread RAM writes.

Static additions remain1049B/685,056cycles (including R230's retained2B static working increase). Mixed comparison remains static637B/254,294cycles and stack693B/276,184cycles; its arena256B/4B observed high-water stays. The ABI pair includes different loop optimization, so the gap is not pure calling overhead. Original R226/R227/R230 baselines and all prior regressions remain separate. [R231 proof/history](../../../AgentWorking/STACK_WORD_OPERANDS_DESIGN_R231.md).

## Closed stack affine coverage (R232)

The unchanged stack additions source now measures998→1063B and17,687,296→714,912cycles across the same256cases:95.9580% fewer cycles for65more PRG/loaded bytes. Loaded996→1061B; working2B, arena256B/full9/9/11B frames, observed high-water7B, HW4B/ZP6B stay. No measured grid or per-helper/count regression; full0..255 actual body curves are retained. Source parameter words/calls remain; no fake intermediate RAM values.

Current pair: static1049B/685,056cycles versus stack1063B/714,912cycles. Static loaded1047B/working29B/no software arena/HW4B/ZP2B; stack loaded1061B/working2B plus256B reserved arena/7B observed write high-water/HW4B/ZP6B. Both share closed arithmetic but differ in exits/caller lowering, so this is not pure call overhead. All original/prior baselines and old regressions stay separate. [R232 proof/history](../../../AgentWorking/STACK_AFFINE_DESIGN_R232.md).
