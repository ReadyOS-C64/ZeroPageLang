# R168: word addition packets and self-doubling

The original static nested workload improves 9.89% and stack nested 6.96%
over frozen R167, saving 22 PRG bytes each. Static/stack leaf save six bytes
and improve 6.29%/5.13%. The pass keeps word values in A/X across an addition
and uses ASL/ROL for suitable self-adds. Every memory store and frame remains.

| Primary profile | R167 → R168 PRG bytes | Peddle cycles |
| --- | ---: | ---: |
| Static branch, 257 cases | 329 → 329 | 1,520,053 → 1,520,053 |
| Static leaf, 225 cases | 263 → 257 | 1,362,885 → 1,277,125 |
| Static nested, 225 cases | 377 → 355 | 3,030,741 → 2,731,029 |
| Stack branch, 257 cases | 352 → 352 | 1,636,113 → 1,636,113 |
| Stack leaf, 225 cases | 295 → 289 | 1,670,695 → 1,584,935 |
| Stack nested, 225 cases | 472 → 450 | 4,301,463 → 4,001,976 |

The separate default-entry static branch/leaf/nested controls now use
268/221/323 bytes and 1,479,919/1,268,125/2,786,253 cycles. Default static
leaf is unchanged; nested saves the two doubling packets (ten bytes / twelve
cycles per iteration). Its pre-existing lowering already avoids the other
reload packets. Their stack rows
have the same sizes and gains as primary stack. The expression-chain pair
retains 247/279 bytes and 1,127,045/1,402,695 cycles. All fourteen profiles,
1,414 primary calls, 1,414 default calls and 450 expression calls remain in
analysis, using unchanged sources. The older three calibrations retain
308/629/495 bytes and 114,101/128,262/46,499 cycles across 626 calls.
No competitors are rebuilt or re-ranked.

Four of 344 corpus images shrink/run faster, saving forty bytes / 1,871 cycles.
They cover the original leaf/nested stack fixtures and two expression/scratch
fixtures. No corpus image grows or runs slower against R167. The original
321-source pre-R137 cohort is cumulatively down 3,628 bytes / 58,417 cycles.
Heterogeneous sums do not represent one application's speedup percentage.

## Byte and memory costs

Loaded image RAM falls with the PRG code reduction. Data, source/scratch slots,
software arena capacity, source frame sizes, zero-page bindings/reservations,
allocated/written software bytes and hardware peaks match. Static primary
branch/leaf/nested retain 27/25/35 resident working bytes and two timed ZP bytes.
Stack rows retain 24/19/19 working bytes, 3/6/19 written software bytes,
3/7/20 allocated bytes and lifecycle hardware peaks 6/6/8. Stack arena capacity
remains 256 bytes at C800. Timed branch/nested ZP coverage remains six bytes;
leaf/expression remains four, with all six lifecycle cells retained.
The corpus record checks exact STA/STX/STY/INC/DEC sequences, frame/storage maps,
source hashes, ZP claims and stable label spelling/order. Code/data addresses
may move with shrinking code; public/module images remain identical.

## Arithmetic proof and reference lessons

A complete word-add packet stores A/X into an adjacent temporary word, loads
another word and then adds the temporary. Binary commutativity permits keeping
the stored word in A/X and adding the other operands directly. Both temporary
stores remain; the two reloads disappear. Low carry is identical, and high ADC
has the same operands plus that carry in either order, preserving high C/V.
Final A/X/Y and low-byte N/Z match. The pass handles ordinary owned static RAM,
proved private arena words and literal source words. Every low/high pair must
have validated adjacent identity. Unknown/indexed operands, ROM, MMIO and
malformed pairs retain fallback.

A self-add packet keeps its stores and transfers but uses ASL on low and ROL on
high. Result, C and final low N/Z match binary doubling. ADC defines V while
shifts preserve it, so this recipe requires a final CFG proof that V is dead.
Every candidate low/high ADC definition is marked removed before any demand
query. Rejected packets are restored in reverse order: a retained later ADC
can kill an earlier packet's V without a disappearing ADC certifying another.
Restoration adds V kills and cannot invalidate accepted proofs. Live V at a
return/branch keeps arithmetic; adjacent doubles with demanded final V retain
the final ADC packet. This uses the documented D-clear source ABI.

Complete packets share one source code scope, with no labels/interior entry or
runtime nodes. Both static and private-stack paths retain existing whole-image,
source observer, public/module/placement and canonical runtime-trap audits.
Full managed frames must fit visible ordinary RAM. Managed frames and the
private arena must be disjoint. All packets shrink, no label is introduced and
no helper/statement numbering changes. No frame, ABI, reservation, syntax or
compiler flag changes.

Prog8's `optimizeUnneededTempvarInAdd` supplies the byte store/load/add lesson.
R168 applies the identity to an A/X word and retains stores, with explicit
memory/flag proof. Oscar64's native register identity/intersection and
instruction effect classification inform keeping register values available
and separating arithmetic result proof from flag demand. This is independent
code; no upstream implementation was copied. Pinned local revisions remain
Oscar64 `443e3232275d43e02928c5f39681ccf4186afeb8` and Prog8
`f5981a9817b8c855ebb82478cee968001b3aa4cd`.

Eight focused units cover private/static words, adjacent aliases, literal source
words, exact flags/stores, dead/live overflow, two consecutive candidates,
malformed pairs, alternate entries, ROM/MMIO/indexed/unknown and observer/public
fallback. Disabled-pass failures remain; no old backend expectations needed
adjustment.

## Timing tradeoff and verification

Shrinking original stack nested code places its exit branch across a page.
Six independent primary/default traces at counts zero/one/255 match actual
saved per-case cycles and the recurrence. Each call adds one branch-page cycle;
arithmetic saves exactly 28 cycles per iteration. Sixteen zero-count cases per
matrix are therefore one cycle slower; all nonzero counts improve. No indexed,
JMP or branch-base cycle category changes. The initial strict native placement
minimum check caught the same -1 case; that failure is retained.

Eighteen further traces cover all six page/ZP/arena placements. Their complete
native count/seed matrices check exact gain ranges and aggregate recurrence:
leaf saves eight cycles per iteration; nested saves 28, with the independently
traced one-cycle page penalty per call. No behavior check was relaxed. The
historical R165/R162 page tradeoffs remain in their original saved rounds.

Final gates pass 1,159 Zig tests plus fourteen report tests; full host has
229 language passes, 571 compile failures, nine runtime failures and 109 smoke
cases. All 74 section-marker fixtures remain byte-neutral. All 103 module/
placement PRGs and 818 module/disk sidecars remain identical.

The unchanged source-role Peddle comparator passes 5,218,304 pairs: fourteen
original profiles, six placements, unchanged word wrappers, source-valid private
caller contexts and the complete arbitrary-prefix exported controls introduced
in R167. It checks raw callee A/X/Y/P/SP, typed parameters, ordered live writes,
initialized locals, activation order, declared returns, saved links, restored
pointers and ordinary RAM. Final dead-frame byte differences remain zero.

A new raw-instruction Peddle suite adds 2,359,296 pairs. The production pass
produces before/after assembly for actual emulation. Every AX word is checked
against sixteen independent source-word edges in both roles; every word is also
checked for dead/live-V doubling, a two-double chain with demanded final V and
a signed-edge literal source. Independent modular-result and C/V/low-NZ oracles,
exact A/X/Y/P/SP, ordered writes and all 256 arena bytes agree. Commute saves
eight cycles, accepted doubling six; demanded-V fallback is unchanged. These
instruction tests complement real source/ABI ownership checks, giving a total
7,577,600 paired Peddle checks.

Eight original-main and twelve exact-fit/overflow pairs also pass. Their state
comparison accounts for moved code/data: resident sections compare by owner and
offset, fixed/private RAM compares physically, and terminal A/X/Y/P/SP plus stop
role and call sequence agree. Every hardware-stack byte is checked; only actual
JSR return-byte cells get call-event identities. PHA/PHP overwrites return those
cells to exact data comparison. No numeric data is guessed to be a code pointer.
Nineteen-byte nonzero programs still trap; twenty-byte exact fits still finish.
Zero/one/255 iterations, both SP/FP placements, independent result/status,
restoration, peaks and canaries pass. A focused two-step VICE plan passes nested
FFFF/FF in the twenty-byte C8FD/E0 arena with normal interrupts.

Alternating Debug subprocess medians show static examples +2.02%/+3.59%/+5.52%;
branch/leaf/nested stack +3.53%/+6.23%/+6.71%; expression stack +4.33%.
The ABI nested fixture costs +7.07%; spreadsheet/game controls -0.35%/+0.14%.
Raw samples and dispersion remain. Runs overlap separate native proofs, exclude
64tass and are indicative local wall time, not target CPU/statistical claims.

Frozen compiler SHA-256:
`c777b02537ceaea82d8b4aa803074c621e85850e6239cceb8782d762d4d773b5`.
Immutable reports and patch: `AgentWorking/optimization/round168-*`.
Raw artifacts, compilers, commands and logs: `build/opt-after/round168/`.

Next target private arena byte constants in actual emitted loads. The original
nested driver's parameter high bytes remain zero, yet update/mix still reload
C803/C810 and argument staging reloads C803. Export per-load byte agreement from
the existing closed-context interpreter and share its immutable input proof
with pointer loads/packets. Unknown/mixed/public/observer paths retain fallback.
Coordinate constant halves with this word matcher: a literal high plus ordinary
low must remain an eligible source word, or forwarding could lose today's
commutation gain. Recheck actual source contexts and exported ABI controls.
Unused canonical trap pruning remains a separate size opportunity.
