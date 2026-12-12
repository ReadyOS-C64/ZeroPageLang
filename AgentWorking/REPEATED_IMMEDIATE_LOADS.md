# Repeated immediate register loads

R97 tracks byte constants in A, X and Y across straight-line instructions in
the late CFG pass. An immediate load can disappear when its destination
already contains the constant and each N/Z flag that may change is dead.
Stores and reads retain their original memory effects. Labels, calls,
unsupported instructions and section boundaries clear the reaching facts.
The forward scan uses the instructions that survived backward deletion. It
also excludes the candidate from its own liveness proof when a backedge can
reach it. The existing standalone image guard still applies.

| Same-source workload | R96 PRG bytes | R97 PRG bytes | R96 Peddle cycles | R97 Peddle cycles |
| --- | ---: | ---: | ---: | ---: |
| Default tic-tac-toe core | 3,970 | 3,882 | 470,566 | 468,418 |
| Scalar tic-tac-toe core | 3,655 | 3,567 | 456,879 | 453,554 |
| Scratch tic-tac-toe core | 3,981 | 3,893 | 469,271 | 465,298 |
| Counted struct copy | 441 | 407 | 3,197 | 3,129 |
| Default multiply, 262 inputs | 321 | 319 | 120,913 | 120,389 |
| Managed multiply, 262 inputs | 357 | 355 | 107,813 | 107,289 |
| Bounded reduction, 33 inputs | 639 | 635 | 128,493 | 128,592 |
| Bitwise shifts | 1,403 | 1,397 | 2,676 | 2,696 |

Across 302 builds, 73 PRGs shrink and 229 match. Total PRG size falls from
339,337 to 337,854 bytes. Of 296 timed cases, 72 get faster, 223 match and one
slows. The net reduction is 14,544 Peddle cycles. All 103 module and placement
controls retain identical PRG hashes. All 302 builds retain their label
sequences, non-code section sizes and physical zero-page allocations. The
managed multiply uses the same 12 resident working bytes, restores the same
10 zero-page bytes and peaks at the same six additional stack bytes.

The shift fixture saves six executed cycles from three immediate loads, but
the relocated `zeropage_shl16_loop` crosses a page on 26 taken backedges.
The bounded reduction calibration shrinks by four bytes and adds 99 cycles.
The dynamic copy wrapper accepts addresses that can overlap the image and
exposes numeric pointer values. The whole-image guard retains its original
505-byte code and 48,941-cycle timing. The R96 hand-assembled 501-byte copy
remains experimental.

The 97 standard VICE plans and PRGs match prior executed inputs. Of 47 focused
profiles, 17 PRGs match prior executions and 30 pass fresh VICE runs covering
243 steps. The full host suite runs 849 cases. The unit and assembler gates
cover 979 tests, 74 section-marker checks, 96 demos and both sample apps.

[Per-program deltas](optimization/round97-comparison.md) ·
[Original baseline](optimization/round3-before-to-round97.md) ·
[Corpus checks](optimization/round97-corpus-invariants.json) ·
[Shift trace](optimization/round97-shift-layout.json) ·
[VICE results](optimization/round97-vice-verification.json)

## Next measured target

The surviving tic-tac-toe constructor writes 40 constant zero bytes to two
word arrays. It still recreates the same word scratch and transfers X into A
for each element. A hand-assembled straight-line fill retains one scratch
write per byte of the scratch word and saves 134–172 PRG bytes and 1,535–3,995
cycles across the three layouts. A shared indexed fill saves 241–279 PRG bytes
and 236–2,486 cycles. Both prototypes pass all 42 assertions per image. Use
typed aggregate initializers to prove the byte values and storage extent,
then choose unrolled stores or an indexed fill using both costs. Preserve
element validation and the ordinary path for values with runtime effects.

[Aggregate fill prototype](optimization/round97-zero-fill-prototype.json)
