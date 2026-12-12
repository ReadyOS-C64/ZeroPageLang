# Load the index register directly

Round 100 folds `LDA` followed by `TAY` into `LDY` when the next
load replaces A and N/Z before either can be observed. The fold uses
addressing modes with identical effective addresses and read timing.
When X already holds the index for an absolute table-load run, it
also removes `TXA` and `TAY` if Y is dead after the run. Both forms
preserve the original memory reads and writes in order. In particular,
the winner loop still reads all three cells even when the first is
empty or a pair differs.

| Core layout | R99 PRG bytes | R100 PRG bytes | R99 Peddle cycles | R100 Peddle cycles |
| --- | ---: | ---: | ---: | ---: |
| Default | 3,582 | 3,572 | 449,210 | 433,176 |
| Scalar | 3,305 | 3,295 | 436,650 | 419,567 |
| Scratch | 3,631 | 3,621 | 448,298 | 432,305 |

Nineteen of 302 PRGs shrink by 58 bytes and save 49,583 cycles in total.
All 19 changed PRGs run faster. The other 283 are byte-identical, including
all 103 module and placement controls. Zero-page allocations, non-code
section sizes and label sequences match across the corpus. Across the 239
artifacts that also appear in the original Round 3 baseline, the compiler
has cut 31,736 PRG bytes.

The banked Peddle replay checks 160 original/optimized pairs, 260
indirect bus events, and 60 device accesses. It compares the final CPU
state and exact ordered indirect bus traces, including page crossings.
The three matched calibration PRGs and the managed multiply reproduce
R99. The standard VICE plans match their executed inputs. The changed
tic-tac-toe PRG passes a fresh five-step VICE run, including checks on
the outcome, move count and both histories. The prior changed focused
input also passes five freshly executed VICE steps. The final compiler
passes 982 compiler and runner tests, 849 host cases, 74 section-marker
checks, 96 demos and both sample apps.

[Per-program deltas](optimization/round100-comparison.md) ·
[Original baseline](optimization/round3-before-to-round100.md) ·
[Banked Peddle replay](optimization/round100-bus-proof.json) ·
[VICE verification](optimization/round100-vice-verification.json)

The saved matched kernels locate the remaining gaps. Each column gives PRG
bytes and total Peddle cycles across the same input cases. Oscar64 uses `-Os`
and Prog8 uses its `no_sysinit` configuration.

| Kernel | ZeroPage R100 | Oscar64 | Prog8 |
| --- | ---: | ---: | ---: |
| Odd constant multiply, 262 inputs | 319 / 120,389 | 349 / 91,383 | 449 / 183,662 |
| Bounded reduction, 33 inputs | 635 / 128,592 | 463 / 138,045 | 670 / 396,345 |
| Page-crossing copy, 18 inputs | 505 / 48,941 | 226 / 105,630 | 300 / 203,431 |

The multiply still trails Oscar64 in cycles. The reduction and copy still
trail it in size. The copy also exceeds Prog8 in size. These are three
matched kernels with fixed compiler configurations and an independent
input/output oracle. [Matched kernel records](optimization/round100-matched-calibration.json)

## Next measured target

An eager prototype fuses the three constant table lookups with the
three indirect cell reads. It keeps all cell reads in order and avoids
spilling the table indices. Across the three core layouts, it saves
18 bytes and 33,672–34,941 cycles and passes all 42 Peddle assertions
per image. Production selection needs to prove that the table reads
can move past the cell operations and that the removed writes cannot
alias any observed address. The short-circuit prototype still needs a
proof that the skipped reads cannot observe I/O or other side effects.

[Eager table-load prototype](optimization/round100-table-load-prototype.json)

The R117 rebase reproduces the 18-byte reduction in each layout and
saves 34,680 cycles in default, 33,672 in scalar and 34,808 in scratch.
All three images pass their 42 Peddle assertions. For the production
proof, combine the existing movable-image audit with explicit object
identities. Prove the table and cell result slots are disjoint, bound X
to the table length, and trace the indirect bases to typed caller
objects that exclude the removed index slots. Keeping the indirect
reads ordered still requires proving that any moved table read is
ordinary RAM and cannot observe a preceding result store.

[R117 prototype measurements](optimization/round117-table-load-prototype.json)

## Round 118 keeps the first index in Y

The compiler forwards the first absolute,X table load into Y and
publishes its value with STY. It checks that intervening stores cannot
replace that slot and that nothing consumes Y before the indirect read.
The table loads and stores stay in their original order. The indirect
LDA replaces A and N/Z, and Y already holds the value the old reload
would produce. The pass reads the earlier index rewrites when matching
this packet, so it can use the X loop counter already selected.

| Core layout | R117 → R118 PRG bytes | R117 → R118 Peddle cycles |
| --- | ---: | ---: |
| Default | 3,570 → 3,567 | 432,897 → 427,117 |
| Scalar | 3,293 → 3,290 | 419,549 → 413,786 |
| Scratch | 3,619 → 3,616 | 432,287 → 426,591 |

All three outputs reproduce the assembled prototype. The banked
Peddle instruction replay checked 180 pairs, 300 ordered indirect bus
events and 60 device accesses. Register state, flags, stack pointer and
the three published slots matched. Each replay saved four cycles.
The corpus retains the 103 module and placement PRGs and all zero-page
allocations, labels and non-code section sizes. The compiler and runner
passed 995 tests, 849 host cases, 74 section checks, 96 demos, both
sample apps and eight report tests. VICE passed 15 fresh steps across
three affected focused inputs. The 97 standard and 62 other focused
inputs matched saved runs.

The remaining eager rewrite needs a stronger proof. In the core
program, the board pointer can come directly from the local trial
board or through the caller's game record. Moving the table reads and
dropping the publications requires proving those origins and bounding
the field reads. The existing movable-image check alone does not prove
that an indirect read cannot observe the index slot.

[Round 118 corpus comparison](optimization/round118-comparison.md) ·
[Peddle bus replay](optimization/round118-native-table-forwarding.json) ·
[Build verification](optimization/round118-build-verification.json)

## Round 119 traces the retained board arguments

The placement audit now records candidate origins for retained record
pointer arguments. It distinguishes a local record address, a forwarded
parameter, and a typed field reached through a parameter. Other argument
expressions are recorded as unknown. The audit does not feed code
selection yet. Its unit test covers these forms and an unreachable
caller.

The winner's two incoming calls pass the trial board directly or pass
the board field of the game argument. Following the game argument
through its callers reaches the game record in main. The measured
assembly in all three layouts matches each source call to the emitted
low/high argument stores, including one tail-call edge. The direct
writes to these parameter slots all belong to those packets. The six assembled
images, three baseline and three prototype, place these board accesses
and the table accesses in RAM clear of the index and result slots.
The address check includes the wrong-page address read on an indexed
page crossing.

The rebased prototype saves 15 bytes per layout and 28,900 cycles in
default, 27,909 in scalar and 29,112 in scratch. Peddle compared all
19,683 possible boards at both actual board locations in each layout.
All 118,098 paired calls matched their expected result, board contents
and register state. Each call saved 20–160 cycles. The compiler
continues to emit the Round 118 body while the proof is connected to
the backend. The next checks must establish that the parameter
and pointer scratch contain the traced values at the use site, and
exclude any other observer of the removed stores.

As an ABI-level rejection control, the replay also points the board
at the first published index byte. In each layout the baseline
returns empty and the prototype returns a win for the same input.
This demonstrates the alias the production proof needs to exclude.

[Round 119 prototype measurements](optimization/round119-table-load-prototype.json) ·
[Retained argument origins](optimization/round119-record-origins.json) ·
[Emitted argument packets](optimization/round119-call-packets.json) ·
[Assembled address checks](optimization/round119-table-layout.json) ·
[Exhaustive Peddle replay](optimization/round119-exhaustive-winner.json) ·
[Aliasing rejection control](optimization/round119-alias-controls.json)

## Round 120 matches the emitted argument setup

The backend now matches retained record arguments against the emitted
low/high stores and the corresponding JSR or tail JMP. It recognizes
resident and claimed zero-page parameter pairs, and checks the scratch
pair used to forward a first-field record address. Every incoming
transfer and source argument must match a packet. The matcher rejects
unexpected named stores and known direct aliases. The transitive trace
rejects incomplete or cyclic forwarding and reports the resident local
origins.

The matcher verified 53 packets per layout in all three tic-tac-toe
images, including the tail call and the scalar layout's managed
parameter. It recovered the main game and trial board in each. The
regression test covers a malformed scratch copy, a changed argument
store, an unclaimed parameter pair, a conditional entry, a direct
numeric write to the managed pair, and a bad upstream address packet.

The trace is available to the optimizer and generated code still
matches Round 119. An incoming argument packet alone cannot establish
that a later indirect write leaves the parameter and pointer scratch
intact. The next step is to prove that lifetime and the read footprint
before removing the staged indices.

[Backend packet replay](optimization/round120-record-call-packets.json)

## Round 121 bounds the indirect stores and reads

The backend recognizes indirect stores whose scratch pair is loaded
from a single record argument in the same straight-line window. The
origin check allows the full 0–255 range of Y for these writes. A
separate relative layout check uses the minimum number of encoded
bytes between resident labels and includes the 6502's wrong-page bus
read when bounding indexed reads. The winner scratch check rejects
alternate entries, calls and intervening writes that could replace
the captured pointer.

In each of the three measured layouts, all 11 indirect stores trace
to the main game. Their write ranges exclude the record parameter
pairs, table bytes and staged index and result slots. Both winner
origins have disjoint indexed read footprints for the observed table
range. The compiler still emits the previous code. The remaining
selection work is the whole-image audit of other memory operands,
the bound on the table index at each load and the layout recheck
after removing the stores.

[Round 121 verification](optimization/round121-pointer-footprints.json)

For the copy size gap, a separate tail-finish prototype grew the PRG by
one byte and saved 30 cycles across 18 inputs. Keep the existing finish
while looking for larger savings in the fallback and wrapper.
