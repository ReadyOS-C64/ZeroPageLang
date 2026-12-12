# R158: immediate literal arithmetic after stack expressions

General software-stack add/subtract expressions now use a literal ALU operand
without publishing it through compiler math scratch. The ordinary expression
is evaluated once. Pure literal-LHS addition can commute; literal-LHS subtraction
and nonliteral operands retain their fallback. This covers returned call values,
byte results, widening, nested expressions and recursion. No syntax or compiler
flag is added. New examples use first-class `memory` and `callconv` artifacts.

This extends the direct-operand lesson already recorded from Oscar64's native
operand tracking and Prog8's `optimizeUnneededTempvarInAdd` in
[the R148 reference notes](SOFTWARE_STACK_ABSOLUTE_ARITHMETIC.md). The target
technique is to avoid a known operand's store/load path and pending saves,
using ZeroPage's own typed ownership proofs. No upstream code was copied and
no new competitor ranking is claimed.

Selection requires the existing private software-frame/image proof and physical
stack no-observer proof together. Page-one reads matter because omitted pending
PHA/PLA traffic changes inactive hardware-stack bytes. Module, placement, code,
software-frame, ZP and ASM observer cases retain staging. The old direct
slot/literal path runs first. Explicit static roots remain in the program.

Word absolute arithmetic retains its low result in Y, matching the old recipe.
Relative arithmetic retains the low scratch offset in Y with a
PHA/TXA/LDY/immediate/TAX/PLA packet. Byte relative arithmetic restores that
offset too. Low-zero word arithmetic retains R157's D-clear specialization.
The final A/X/Y/P/SP state matches; arbitrary decimal-mode equivalence is not
promised. Frame sizes, all slots, source parameter/local stores and arena
reservations remain. Only private compiler scratch contents and pending saves
are omitted. No structural labels or label counters change.

| Expression-chain profile, 225 calls each | R157 → R158 PRG bytes | Cycles | Hardware peak | Software written high-water |
| --- | ---: | ---: | ---: | ---: |
| Static | 247 → 247 | 1,127,045 → 1,127,045 | 4 → 4 | 0 → 0 |
| Stack | 328 → 310 | 2,071,385 → 1,706,905 | 8 → 6 | 6 → 4 |

The stack profile saves **17.60% cycles and 5.49% PRG bytes**. Its helper still
allocates a six-byte frame, including two scratch bytes; resident working RAM
stays 19 bytes and the arena stays 256 bytes at $C800. Static working RAM stays
23 bytes. Timed ZP touches stay two/six bytes for static/stack. These CPU costs
exclude VIC/CIA/ROM timing. Hardware peaks include normal lifecycle call depth;
the bare benchmark native proof observes the corresponding 6 → 4-byte peak.

This is a separately named source family, not a replacement for the old leaf
benchmark. Both implement the same recurrence and use the existing independent
leaf oracle, but their expression shapes differ. The old twelve primary/default
profiles are byte-identical to R157, including all per-case costs and footprints.
Primary static branch/leaf/nested stay 329/263/377 bytes and
1,520,053/1,362,885/3,030,741 cycles. Stack stays 363/326/561 bytes and
1,699,697/1,974,905/5,664,921 cycles. The three older arithmetic/reduction/copy
calibrations also reproduce their previous images and costs across 626 calls.

The 340 pre-existing corpus pairs save 136 bytes / 472 cycles across three
fixtures; none regress. The separately baselined new regression saves
120 bytes / 396 cycles. Combined, four of 341 pairs shrink 256 bytes and save
868 cycles. Allocated storage shapes, low symbols, structural labels and ZP
maps match. All 103 saved module/placement PRGs and 818 sidecars match.
The original 321-program R137 baseline does not include the affected later
fixtures, so its cumulative result remains 2,903 fewer PRG bytes and 46,916
fewer cycles. Do not add different corpus or benchmark totals together.

Verification passed:

- 1,095 Zig tests, 14 report tests and formatter checks. Five new units cover
  selection, allocated frames, recursive relative Y, fallback and observers.
  The disabled first run has the expected positive failures; final target and
  whole-suite logs are retained. Earlier emission tests retain an explicit
  observer when isolating R157's scratch-publication contract.
- Full Peddle host suite: 226 language passes, 571 compile failures,
  nine runtime failures and 109 smoke cases; 74 section-marker round trips.
  The new fixture also counts operand calls, testing evaluation once.
- All 2,828 original primary/default calls plus 450 new expression calls.
  The new repo-owned runner separately builds its own native library from a
  clean output directory and reproduces all 450 observations.
- 974,848 native old/new benchmark pairs across all fourteen profiles and
  2,949,120 expression wrapper pairs: 3,923,968 paired calls total. Each has an
  independent binary arithmetic oracle. Seven word wrappers exhaust every
  word argument in five contexts; two byte wrappers exhaust every byte with
  varied seeded register/canary state. This is not a claim of 65,536 distinct
  byte values. Four hardware SP contexts, recursion, known/ambiguous FP,
  page-crossing C8F9 arena and live software-prefix lengths 0/7/127/193 apply.
- Two focused VICE plans / four steps: all original static workloads together,
  and complex add/subtract plus recursive stack results under normal interrupts.
  VICE remains optional/environment-dependent; fast Peddle does the broad work.

Native proofs compare exact return registers/flags/SP, ordered RAM-port events,
owner-relative resident storage, live caller hardware/software canaries and
ordinary RAM, with software SP/FP restoration and nonincreasing hardware peaks.
Executable images and inactive hardware-stack bytes are excluded. Software
scratch exceptions are much narrower: independent unchanged source frame plans
bind each selected marker to a compiler-scratch slot, offset and width. Actual
entry activations track ownership and reuse; parameters, locals and saved-FP
links never inherit an old scratch classification. Only selected final dead
scratch bytes may differ after pop, at most two in the benchmark and six in the
three-level recursive probe. The entire software arena is never masked.

The first native prefix setup put FP at the arena base while SP was above its
active prefix. Bare compact static wrappers leave FP at entry SP, so that test
context incorrectly required extra restoration. Final runs put both at the
prefix top with a zero-sized current frame and protect all earlier bytes.
The failed harness log remains. The initial source's u16-to-u8 `@as` narrowing
was rejected by the existing language; byte wrappers now take u8 directly.
Neither issue changed the compiler or its supported syntax.

A final [native supplement](optimization/round158-native-strict.json) tightens
byte-wrapper input setup to write exactly one parameter byte. The generic
two-byte preamble had also initialized an adjacent, unexecuted image byte.
Every wrapper and all fourteen benchmark profiles were rerun with the stricter
setup, reproducing all costs, state checks and exception counts. Original
evidence stays immutable. Count the final 3,923,968 calls once, rather than
adding duplicate runs to the headline proof count.

Indicative alternating Debug host `asm` medians are 93.485 → 93.486 ms,
87.688 → 87.442 ms and 105.265 → 105.099 ms for the small static controls;
spreadsheet 7,262.101 → 7,207.467 ms, tic-tac-toe 5,325.277 → 5,337.866 ms,
and older nested stack 50.390 → 50.258 ms. Raw dispersion is saved. These local
subprocess samples are separate from target speed and show no material new
compile cost in this set; they are not a statistical performance guarantee.

The compiler pins are R157 `0d9e721055b7446621636b9f7140cc0dae33cf187dfbe784d9e4abcfc20a33b0`
and R158 `6ccdd22490b2950eb2ef68419ad49d93a0153e49d470f97ba7d6893353f15ee1`.
[Complete report](optimization/round158-stack-literal-expressions.json),
[corpus comparison](optimization/round158-comparison.md),
[implementation patch](optimization/round158-implementation.patch),
[benchmark proof](optimization/round158-native.json),
[expression proof](optimization/round158-native-words.json) and
[runner self-build proof](optimization/round158-expression-runner.json) retain
source/artifact/tool hashes and the before/after measurements.

Next measure and remove newly unused private math-scratch allocations with a
shared planner/emitter selection proof. Scratch absence must not make the
emitter fall back to missing storage. Known frame addresses must be recomputed;
relative Y conventions, other scratch users, recursion, tight fits and overflow
need fresh checks. Public/observer layouts remain protected. See
[NEXT_FEATURE_PLAN](NEXT_FEATURE_PLAN.md).
