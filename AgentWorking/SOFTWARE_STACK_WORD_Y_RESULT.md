# Keep pending private word results in Y

R149 replaces a low-result scratch store/load with TAY/TYA when the intervening
high ADC/SBC cannot consume Y. Direct operations require a literal or a proven
absolute word RHS, plus the closed private stack/image proof. A literal works
even with unknown FP. Relative word operands keep scratch because their high
read requires LDY. General staged word arithmetic can also use Y when its
complete two-byte RHS scratch has a proven absolute address.

The lifetime is one straight-line span: TAY, TXA, high ADC/SBC, TAX, TYA.
There is no call, branch or indirect addressing inside it. TYA restores low
N/Z; the high arithmetic supplies the same carry/borrow and overflow. The
staged RHS remains intact instead of being overwritten by the low result.
Source expression ordering and recursive hardware saves are unchanged. Y is
caller-clobbered; raw observers, public entry points and uncertain image/frame
effects retain the old path. No source flag, syntax or target reservation is
added. The complete frame planner is byte-identical to R148.

| Workload | Stack PRG bytes | Stack Peddle cycles | Fewer cycles | Static PRG / cycles |
| --- | ---: | ---: | ---: | ---: |
| Branching | 190 → 186 | 10,737 → 10,653 | 0.8% | 170 / 9,412 |
| Leaf | 192 → 188 | 11,661 → 11,405 | 2.2% | 168 / 10,045 |
| Nested | 447 → 423 | 26,285 → 25,133 | 4.4% | 290 / 16,046 |

Static variants match R148. Software live peaks remain 4/7/20 bytes and
reservations 256. Written high-water marks drop 4/7/20 → 3/6/19; this is one
less byte touched at the tail, not a smaller allocated frame or freed region.
Hardware peaks remain 4/4/6, versus static 5/3/5 with zero software-stack use.
Static-frame storage, non-code sections and physical ZP symbols match.

Tight nested capacity 19 still traps, after 252 rather than 264 cycles. Exact
capacity 20 saves 477 → 453 PRG bytes and 26,602 → 25,450 stepped cycles.
Capacity 22 keeps the 96-cycle guard cost, 26,698 → 25,546. Live peaks and
trap/fit behavior match. [Six ABI measurements](optimization/round149-comparison.md),
[tight regions](optimization/round149-native-tight-nested.json).

Nineteen of 336 paired builds shrink and run faster, saving 262 PRG bytes and
5,938 Peddle cycles across separate programs. All paired inputs/imports and
retained label order match. All 103 saved module/placement PRGs and 818 module
sidecars/disk payloads are identical. A generated public arithmetic image and
its complete export metadata are also identical. The observed arithmetic
probe is byte-identical; conflicting FP can now improve literal operations,
while pure relative word-RHS operations retain memory saves.

The word-type main trace saves 2,057 → 2,033 PRG bytes and 27,594 → 25,522
stepped cycles, keeping live peak 7 and reducing written high-water 7 → 6.
The new Y-result fixture separately passes the old pin: 1,188 → 1,144 bytes,
2,177 → 2,068 cycles, live peak 11 unchanged and written high-water 11 → 10.
Its 12 assertions include real nested calls, variable literal FP contexts,
carry, borrow, return widening, conditions and compound self-addition. This
new fixture is excluded from the paired corpus aggregate. Main traces include
assertion JSR/RTS stubs; canonical host metrics exclude intercepted hooks.
[Whole applications](optimization/round149-native-main-applications.json).

Verification passes: 1,060 Zig tests, 14 report tests, 222 host language-pass,
571 compile-fail, nine runtime-fail, 109 smoke cases and 74 section round trips.
Three focused VICE plans pass six steps, covering arithmetic, nested calls and
an exact frame ending at $CFFF. No standard demo changes in this round.

Independent Peddle oracles cover 2,335,864 inputs: 1,744,992 ALU cases, 590,848
mixed/recursive/call expressions and 24 boundary cases. Complete byte pairs,
full word inputs with mapped partners, boundary pairs, variable unknown FP,
active prefixes, canaries, SP/FP and exact A/word-X/full-P comparisons pass.
Pure operations compare both decimal modes; independent arithmetic oracles
apply in binary mode. Stack-call cases use binary mode because pointer guards
have the existing binary ABI. No new BCD calling convention is claimed.

R137–149 save 2,183 PRG bytes and 30,408 cycles over the original 321 programs.
Sixteen later fixtures are excluded. [Cumulative history](optimization/rounds137-149-comparison.md),
[verification and pins](optimization/round149-word-low-result-y.json),
[source/test patch](optimization/round149-implementation.patch).

Indicative Debug `asm` subprocess medians over twenty alternating pairs are
47.365 → 47.211 ms (branch), 43.770 → 43.957 (leaf), 51.717 → 51.503 (nested),
and 102.764 → 102.507 (new fixture). Raw dispersion is retained. These include
startup/parsing/emission and exclude 64tass; small differences are local timing
noise, not evidence of a faster host pass. [Host timings](optimization/round149-host-compile-cost.json).

The reference lesson is explicit register/flag/memory liveness. Oscar64's
pinned native Y rewrites track live Y, carry and memory; Prog8's transfer and
temporary cleanup is similarly constrained to the matched operand span.
ZeroPage uses its own typed operand/address proof and a bounded Y lifetime,
with no upstream code copied. Source pins and cache hashes are in the report.

Next remove private scratch for selected word/literal arithmetic, whose Y
eligibility is independent of FP. Keep word-slot RHS scratch until a separate
proof guarantees eligibility under the changed layout: numeric FP coincidences
can disappear when caller frames shrink. Recompute all contexts from the final
selected layout, preserve public/observer frames, and measure new exact fits
and overflow. After that increment, begin a small pinned external calibration
matrix alongside the existing compiler baselines; do not replace the original
corpus or claim competitors use an equivalent ABI without measuring it.
