# Compare stable private words without staging

R147 uses the correct R146 compiler as its baseline. A shared selector
recognizes a word scalar slot compared with another word slot or an integer
literal. Under the existing private stack/image proof, compare high bytes
then low bytes only on equality. Planning removes two RHS scratch bytes.
Fixed absolute and unknown relative FP contexts need no pending hardware
save. Public, observable, effectful and mixed-width operands retain staging.
Validation still rejects unsupported comparisons before selecting code.

Selection does not require a known FP, avoiding a planning/context-analysis
cycle. Typed slot extents must fit the complete frame. The existing proof
keeps effective and wrong-page reads in ordinary RAM and excludes observers
of private frame/image state. CMP is independent of decimal mode. Comparisons
retain their expression IDs and source if/while label numbering. There is no
new source syntax, flag, static storage or ZP reservation.

| Same-source application | PRG bytes | Stepped cycles | Live / written stack peak | Hardware peak |
| --- | ---: | ---: | ---: | ---: |
| R146 word-type fixture | 2,261 → 2,057 | 32,286 → 27,622 | 8 → 7 | 4 → 4 |
| New mixed-depth fixture | 1,092 → 900 | 31,732 → 26,586 | 13 → 11 | 5 → 4 |

These use 14.4% and 16.2% fewer cycles. Both pins pass all 23 and eight
assertions respectively. Reservations remain 128 bytes. Main replay checks
actual complete frames on callee entry, tracks frame writes independently,
checks canaries and reaches normal exit. These cycles include assertion
JSR/RTS stubs. Canonical host metrics exclude intercepted hooks; identical
overhead cancels in the 4,664-cycle word-fixture delta.
[Whole applications](optimization/round147-native-main-applications.json).

Private pair-comparison frames shrink 6 → 4, word/literal frames 4 → 2.
Four bytes ending at $CFFF now fit; three still trap. The old correct pin
needs six for that pair comparison. Over the mapped input sweep, isolated
known-FP equality uses about 49.3% fewer cycles and conflicting-FP equality
65.8% fewer. These operation-specific results are not application speedups.

Of 333 saved pairs, only the word fixture changes: 204 fewer PRG bytes and
4,664 fewer Peddle cycles. There are 335 current builds. The new mixed-depth
fixture has its own successful old/new main replay and is excluded from the
corpus aggregate; the new exact-fit fixture cannot execute in the old frame.
All six canonical calling-convention artifacts remain byte-identical:

| Workload | Stack PRG / cycles | Static PRG / cycles |
| --- | ---: | ---: |
| Branching | 192 / 10,914 | 170 / 9,412 |
| Leaf | 195 / 12,237 | 168 / 10,045 |
| Nested | 457 / 27,725 | 290 / 16,046 |

Their live/written stack peaks remain 4/7/20, capacities 256, hardware peaks
4/4/6. Static variants use no software stack and hardware peaks 5/3/5.
Tight nested capacities 19/20/22 retain their bytes, cycles and boundaries.
Paired non-code sections and physical ZP symbols match, as do all 103 saved
module/placement PRGs and 818 sidecars/disk payloads. Targeted public word
images are byte-identical; export frames remain 6/1/4 with unchanged names,
ordinals, parameters and return types.

Verification passes: 1,056 Zig tests, 14 report tests, 220 host language-pass,
571 compile-fail, nine runtime-fail, 109 smoke cases, 74 section round trips
and three VICE plans/six steps. No standard demo changes. Independent oracles
cover 3,196,466 targeted Peddle inputs: 1,589,248 word comparisons, 786,432
literal comparisons, 809,508 mixed/nested/condition cases and 11,278 boundary /
public cases. Old/new/static results agree. Complete word inputs use mapped
partners, not all 2^32 pairs. Decimal mode varies for comparisons; arithmetic
retains the binary ABI. Unknown contexts include real conflicting call paths,
not only observer-disabled fallbacks.

Indicative Debug `asm` medians over twenty alternating pairs are 46.344 →
46.336 ms (branch), 43.750 → 43.774 (leaf), 51.043 → 50.989 (nested), and
294.350 → 282.964 (word types). These local subprocess timings include
startup/parsing/emission and exclude 64tass; raw dispersion is saved.
[Host timings](optimization/round147-host-compile-cost.json).

R137–147 totals over the original 321 programs remain 2,070 fewer PRG bytes
and 26,569 fewer cycles. R147's changed fixture was introduced later, so it
does not inflate that total. Fourteen added fixtures are excluded. The old
corpus has little stack-word comparison work; arithmetic is the next target
for the canonical workloads. [Paired report](optimization/round147-comparison.md),
[verification](optimization/round147-direct-word-comparisons.json),
[source/test patch](optimization/round147-implementation.patch),
[cumulative history](optimization/rounds137-147-comparison.md).

Next specialize selected ADC/SBC RHS bytes and high-byte page-literal loads
with proven FP addresses. Retain selected scratch and generic fallbacks;
preserve carry/borrow and final low-byte N/Z. Continue measuring both ABIs and
tight nested frames. Word condition flag fusion is a later opportunity;
R147 still materializes boolean results before if/while tests.
