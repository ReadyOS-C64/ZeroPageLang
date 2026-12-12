# Select proven absolute frame arithmetic operands

R148 extends R145's complete-frame context proof from loads/stores to selected
ALU operands. Byte RHS slots and both bytes of word RHS slots use absolute
ADC/SBC when FP is known. Page-literal arithmetic can load the high byte
directly. General staged word arithmetic also uses absolute scratch operands,
while retaining its low-result scratch write and final low-byte load.

The operand-byte helper is shared with R147 comparisons and checks each byte
against the actual typed slot and complete frame. Nothing changes in frame
planning, parameter offsets, argument order, guards or links. Unknown,
recursive/conflicting, public and observable contexts keep relative addressing.
The entire conflicting-FP and observer arithmetic probe images are identical
across pins. Public arithmetic images and complete export metadata also match.

Every sequence preserves low-to-high carry/borrow, A/X and final low-result
N/Z. Absolute scratch stores no longer establish the indirect path's Y offset;
the closed-frame proof excludes observers, and subsequent consumers initialize
their own Y. Generic pointer/SP helpers are unchanged. Arithmetic retains the
existing binary-mode source ABI. Native differential tests additionally check
exact A, word X and full P in both decimal modes, including non-BCD bytes;
this is equivalence evidence, not a new source-level BCD contract.

| Matched workload | Stack PRG bytes | Stack Peddle cycles | Fewer cycles | Static PRG / cycles |
| --- | ---: | ---: | ---: | ---: |
| Branching | 192 → 190 | 10,914 → 10,737 | 1.6% | 170 / 9,412 |
| Leaf | 195 → 192 | 12,237 → 11,661 | 4.7% | 168 / 10,045 |
| Nested | 457 → 447 | 27,725 → 26,285 | 5.2% | 290 / 16,046 |

Static counterparts match R147. Stack live/written peaks remain 4/7/20 bytes,
capacity 256, and hardware peaks 4/4/6. Static variants use no software stack
and hardware peaks 5/3/5. Static frame storage and non-code sections match.
The tight nested 20-byte application saves ten PRG bytes and 1,440 stepped
cycles, 487 → 477 and 28,042 → 26,602. Capacity 22 keeps the 96-cycle guard
cost, 28,138 → 26,698. Capacity 19 still traps, now after 264 rather than 282
cycles; it retains general bodies where the complete frame cannot fit.

Twenty of 335 paired builds run faster; 19 shrink. Aggregate savings are
80 PRG bytes and 2,625 Peddle cycles across separate programs, with no measured
regression. All input/import hashes, retained labels and measured memory fields
match. The 103 module/placement PRGs and 818 module sidecars/disk payloads are
identical. Physical ZP checks parse actual 64tass labels as well as declared
maps. The new ALU fixture is excluded from this corpus delta; its separately
successful old/new main replay saves 957 → 939 bytes and 1,652 → 1,529 stepped
cycles, keeping live/written/hardware peaks 8/8/4 and a 128-byte reservation.

R137–148 save 2,107 PRG bytes and 28,852 cycles over the same 321 original
programs. Fifteen later fixtures are excluded. This keeps newer targeted gains
separate from the original corpus. [Paired report](optimization/round148-comparison.md),
[cumulative report](optimization/rounds137-148-comparison.md),
[main traces](optimization/round148-native-main-applications.json).

Verification passes: 1,058 Zig tests, 14 report tests, 221 host language-pass,
571 compile-fail, nine runtime-fail, 109 smoke cases and 74 section round
trips. Two changed standard demos and three focused programs pass five VICE
plans / ten steps, including a five-byte word-pair frame ending at $CFFF.

Targeted Peddle proof covers 1,988,056 cases: 1,397,184 ALU cases, 590,848
recursive/mixed/call expression cases and 24 full-program boundary cases.
Known frames exercise complete byte pairs, complete word inputs with mapped
partners and boundary pairs. Conflicting contexts sample the full word domain
at variable FP offsets. Binary arithmetic uses independent oracles; both
decimal modes compare registers/flags exactly. Tests check pointer balance,
active frame prefixes and canaries. The 24 boundary cases cover undersized,
exact and spare-byte regions for pair/page/byte/widened arithmetic with both
ZP pointer configurations. Public arithmetic exports retain names, ordinals,
types, offsets and full frames. [ALU proof](optimization/round148-native-alu.json),
[boundaries and public ABI](optimization/round148-native-boundaries-public.json).

Indicative Debug host `asm` medians over twenty alternating pairs are
47.084 → 47.047 ms (branch), 44.538 → 43.465 (leaf), 51.868 → 51.461 (nested),
and 131.366 → 129.675 (new ALU fixture). Raw dispersion is retained. These
subprocess times include startup/parsing/emission and exclude 64tass; they do
not isolate the pass. Canonical Peddle timing excludes intercepted test/KERNAL
calls; whole-main traces include assertion JSR/RTS stubs and VIC/ROM time is
not modeled. No competitor performance claim is made.

The reference lessons remain target-specific operand identity and conservative
invalidation: Oscar64's pinned `NativeRegisterData::SameData`, `FindAbsolute`
and `ResetAbsolute` distinguish symbolic address modes and invalidate uncertain
indirect state; Prog8's pinned `optimizeUnneededTempvarInAdd` uses a direct
ALU operand instead of redundant staging. R148 applies those families through
existing typed ZeroPage frame facts, with no upstream code copied. Exact pins,
cache hashes, source delta and replay evidence are recorded in
[the round report](optimization/round148-absolute-frame-arithmetic.json) and
[implementation patch](optimization/round148-implementation.patch).

Next use Y to retain the low result only when the pending high ALU operation
cannot consume Y: an immediate operand or a proven absolute operand. Replace
the low STA/LDA pair with TAY/TYA under the closed private proof. First keep
frame planning unchanged, prove the four-byte/four-cycle local saving and
whole-application impact, then separately consider removing unused private
scratch slots. Relative operands need Y and retain scratch. Check every
continuation, carry/borrow, final low N/Z, observer fallback, exact frame and
public ABI before accepting the pass. Word-condition flag fusion remains a
subsequent opportunity.
