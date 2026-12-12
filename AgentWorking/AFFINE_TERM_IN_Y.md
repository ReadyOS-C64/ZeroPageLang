# Low affine term in Y

R88 holds the low byte of the running affine term in Y in the closed
rolled and grouped reduction kernels. X still counts the remaining
iterations. The original index low slot saves the incoming Y, and
the original index high slot holds the high term. The emitted loop
uses TYA in place of a low-byte RAM load and TAY in place of the
low-byte update store.

The typed match, closed-image check and isolated generated labels
ensure no other code observes the slot during the kernel. The
empty paths skip the save. Every entered path reloads Y before
publishing the original index and rebuilding the original exit
state. The load preserves carry and overflow. The following index
publication and comparison restore N/Z. The rolled kernel still
replays its pending stack byte wherever that replay survives the
existing cleanup. R88 adds no stack instructions and no scratch.

The memory kernel stays in place for an invariant low term. Grouped
loops with an initially zero low byte also retain the memory form.
That form already omits initialization, so adding the Y save and
restore would grow the grouped kernel. The rolled form can initialize
Y to zero without increasing its encoded size.

| Workload | R87 PRG bytes | R88 PRG bytes | R87 Peddle cycles | R88 Peddle cycles |
| --- | ---: | ---: | ---: | ---: |
| Rolled reduction fixture | 382 | 372 | 25,220 | 21,980 |
| Grouped reduction fixture | 680 | 674 | 15,742 | 14,184 |
| Matched bounded reduction, 33 cases | 656 | 648 | 140,724 | 128,910 |

The other 300 corpus PRGs are byte-identical, including all 103
module and placement controls. All 302 label sequences, physical
zero-page layouts and non-code section shapes match. In the
bounded reduction calibration, loaded RAM drops from 654 to 646
bytes. Resident working RAM remains 28 bytes, the timed routine
touches the same two zero-page bytes and peak hardware stack use
remains five bytes beyond the harness caller. The other three
calibrations reproduce the previous binaries and timings.

The pinned Oscar64 build runs the same bounded reduction workload
in 138,045 cycles at 463 PRG bytes. ZeroPage uses 6.6% fewer
cycles and 185 more PRG bytes on that workload. The frozen stock
Prog8 build uses 396,345 cycles at 743 bytes. The same routine
entry-to-return timing and independent output oracle apply to each
compiler. [Frozen comparator measurements](../build/compiler-calibration-agent/competitor-measurements.json)

The exact emitted routines pass 508,000 paired native executions
across nine profiles. The tests cover every count, every incoming
Y and stack-pointer value, zero trips, every group remainder,
wide biases, managed capture and the INC path. They compare
registers, flags, non-code sections and RAM outside the images at
the loop exits and at return. A single entered group costs two
extra cycles. The one-trip rolled case with zero initial low term
costs six extra cycles. The standard rolled calibration ties for
a one-trip call and saves six cycles per subsequent iteration.

All 957 build tests, 849 host cases, 74 assembler section fixtures,
96 demos and both sample apps pass. Fresh VICE runs pass 32 steps
across the new managed probe and both affected prior probes. The
97 standard and 36 other focused VICE inputs match earlier runs.

[Corpus comparison](optimization/round88-comparison.md) ·
[Calibration](optimization/round88-calibration.json) ·
[Native checks](optimization/round88-native-verification.json) ·
[VICE checks](optimization/round88-vice-verification.json) ·
[Build verification](optimization/round88-build-verification.json)

## Exit prototype

Replacing the temporary grouped remainder store and subtract with
`TXA`, `EOR #$ff`, `SEC`, and `ADC count` computes the same
consumed count in binary mode. The low word and the carry and
overflow identities follow from subtracting via the one's
complement. A second edit drops the rolled epilogue's unused TYA
after the stack replay has already been removed. The hand-assembled
pair saves four more bytes and 156 cycles over the same 33 cases.
Test the grouped arithmetic over every byte count and use the
existing late CFG proof for dead register transfers. [Prototype evidence](optimization/round88-reduction-exit-prototype.json)
