# R161: byte-bound induction beside private stack calls

The R155 counter proof now accepts fixed, source-owned software-stack accesses
beside a static loop owner. The original runtime-input stack leaf and separate
expression-chain profiles each save 22 PRG bytes. No source feature, compiler
flag, calling convention or memory declaration was added. Existing first-class
`memory {}` and `callconv(.static/.stack)` artifacts are used as declared.

| Profile | R160 → R161 PRG bytes | Measured Peddle cycles | Cycle reduction |
| --- | ---: | ---: | ---: |
| Primary static branch | 329 → 329 | 1,520,053 → 1,520,053 | 0% |
| Primary static leaf | 263 → 263 | 1,362,885 → 1,362,885 | 0% |
| Primary static nested | 377 → 377 | 3,030,741 → 3,030,741 | 0% |
| Primary stack branch | 363 → 363 | 1,699,697 → 1,699,697 | 0% |
| Primary stack leaf | 326 → 304 | 1,974,905 → 1,694,385 | 14.20% |
| Primary stack nested | 561 → 561 | 5,664,921 → 5,664,921 | 0% |
| Separate expression static | 247 → 247 | 1,127,045 → 1,127,045 | 0% |
| Separate expression stack | 310 → 288 | 1,706,905 → 1,426,385 | 16.44% |

The primary matrix has 1,414 calls, with 225 in the leaf row; expression rows
have 225 each. The six separate default-entry controls retain their original
sources: stack leaf saves the same 22 bytes / 280,520 cycles; other rows match.
The original arithmetic/reduction/copy calibration has 626 calls and remains
308/629/495 bytes and 114,101/128,262/46,499 cycles. No competitors were rebuilt
or re-ranked this round.

Both allocated counter bytes remain, including the high-zero initialization.
Resident working data, source frames, arena reservations, hardware peaks and
zero-page claims are unchanged in all 14 profiles. Primary stack leaf remains
19 working bytes, six timed ZP bytes, a 256-byte arena, six written arena bytes,
and six additional hardware-stack bytes across startup/timing/teardown. Its
actual allocated software-frame peak is seven bytes, not six. Expression stack
remains 19 working bytes, four written bytes, five allocated bytes and the same
hardware peak. Each smaller image also occupies 22 fewer loaded RAM bytes;
this is code savings, not additional reclaimed data or arena capacity.

The old 343-source corpus has one size/time improvement: ABI stack leaf saves
22 bytes / 1,672 cycles. The separately paired new `mixed_induction.zp64` fixture
uses C8F9 and E0/E2 and saves 315 → 293 bytes / 40,938 → 34,198 cycles. Across
344 paired artifacts the total is -44 bytes / -8,412 cycles; no sample grows or
runs slower. The unchanged original 321-source pre-R137 cohort is now down
2,925 bytes / 48,588 measured cycles. Those totals sum heterogeneous fixtures;
they are not an application speedup percentage.

The machine proof admits one-byte numeric operands only within a declared
private C000-D000 arena. SP and FP must have unique emitted equates matching
the application's distinct two-byte ZP fields. The resident counter must fit
in permanently visible 0200-A000 storage. Neither pointer names nor an arena
reservation certify an indirect pointee. Unknown numeric ZP access, SP+2,
indexed/indirect addressing, external trap flow, unknown/recursive calls and
memory aliases retain fallback. Actual effective policies decide eligibility;
only static loop owners are rewritten. Unused arena declarations no longer
exclude otherwise ordinary static code. Other loop-analysis consumers receive
no domain by default and keep their prior behavior.

The existing closed-call and entry/exit proofs still validate the full body.
Image, arena, hardware-stack and ZP pointer observers and public/module roots
retain fallback. Final image shrinking must independently pass its layout and
address-observer audit. Removal-aware register liveness keeps X=0 if the body
reads it. No source/helper label is added or renumbered. The branching example
already uses a byte counter. The nested example retains indirect frame accesses
and an overflow-trap control edge; this round does not weaken those barriers.

This continues Oscar64's range-aware choice of native byte operations. Its
pinned `NativeCodeInstruction::IsWrapping` checks bound information before
considering INC/DEC wrapping behavior. ZeroPage uses an explicit emitted
byte-bound/header/latch proof plus private storage disjointness. This is an
independent implementation, not copied upstream code. Prog8's existing
assembly-value/temp elimination remains a reference for the next measured
fixed-arena load-forwarding step; no new Prog8 performance claim is made here.

Verification passes 1,109 Zig tests and 14 report tests; full host has 229
language passes, 571 compile failures, nine runtime failures and 109 smoke
cases. All 74 section fixtures remain byte-neutral. Fourteen original profiles
have 974,848 native pairs; two separately placed exact-fit seven-byte arenas
have 139,264 more. Every word seed at count one and sixteen edge seeds at every
byte count are checked. The C8FD/E0 and CFF9/F7 placements test a page straddle
and the D000 boundary. The source-role engine checks actual frame entry,
parameters, live writes, returns, stack ownership, caller canaries, ordered
ports, independent integer results and exact final A/X/Y/P/SP. Ordinary RAM
matches; even finally dead frame bytes have zero differences in this round.
The existing binary-mode source ABI applies. R160's raw ALU-flag proof is
historical evidence and is not counted again in the R161 case total.

One focused two-step VICE plan passes the original leaf algorithm at FFFF/FF
in an exact-fit seven-byte page-crossing arena with E0/E2 and normal interrupts.
All 103 module/placement PRGs and 818 module/disk sidecars remain identical.
Frozen compiler SHA-256 is
`6b2aa345ecc9e56b7ba6a740bd9d31ed5bbb5002f57729573bcc7df6ad12f8aa`.
Raw sources, before/after images, commands, hashes and compiler-cost samples are
under `build/opt-after/round161/`; durable manifests and patch are in
`AgentWorking/optimization/round161-*`. No prior-round report is modified.

Alternating Debug compiler subprocess samples, excluding the assembler, show
small static medians changing -0.08% to +0.32%; spreadsheet and game controls
change +0.18% / +0.06%. The small nested-stack control changes 49.390 → 51.178
ms (+3.62%). These local wall times include process noise and have few samples
for the larger controls; raw dispersion is retained, not treated as target CPU
performance or a statistical guarantee.

Retained development failures: the new fixture's first hand-calculated expected
values were corrected using an independent sum formula before measuring either
compiler; a new X-liveness assertion initially omitted the inserted comment
between the header label and instruction; and the first VICE source declared
six bytes based on write high-water rather than the actual seven-byte frame.
Its rewrite-selection assertion rejected that overflow fallback before VICE
was launched. Final sources and assertions use actual allocated size. These
were fixture/proof setup errors, not weakened compiler checks.

Next: extend available byte values to fixed private arena cells. Keep symbolic
resident ownership and numeric arena ownership distinct, prove their domains
disjoint, and flush facts on unknown/indirect writes, calls and control entries.
Start with the original nested stack reload/store packets, retaining stores,
source slots, N/Z demands and the removal-aware proof. Use the same paired
original matrices and source-role harness; do not invent a new favorable
source profile in place of a stubborn original benchmark.
