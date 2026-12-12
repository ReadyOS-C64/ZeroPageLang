# Recheck liveness after absolute stores

Round 105 reruns the existing late CFG pass after a successful
fixed-index store rewrite. The resulting absolute stores do not consume
Y. The CFG removes an immediate load only when its register and physical
N/Z effects are dead, or their reaching values already match. The same
layout and public-entry guards apply to the cleanup.

| Workload | R104 PRG bytes | R105 PRG bytes | R104 Peddle cycles | R105 Peddle cycles |
| --- | ---: | ---: | ---: | ---: |
| Odd-constant multiply, 262 inputs | 317 | 313 | 116,721 | 115,673 |
| Managed-scratch multiply, 262 inputs | 353 | 351 | 103,621 | 103,097 |

The default multiply matches the hand-assembled prototype byte for byte.
The managed version removes one load and restores all ten claimed
zero-page bytes in every input case. Working storage and peak stack
usage match the baseline. Bounded reduction and page-cross copy retain
their previous binaries and timing.

Three of 302 corpus builds shrink by eight bytes and save eight cycles
in total. The other 299 are byte-identical, including all 103 module
and placement controls and all three tic-tac-toe layouts. Every build
keeps its label sequence, non-code section sizes and zero-page allocation.
The dead-scratch assembly test now checks the two ordered target writes
without the obsolete Y load. The existing terminal publication checks
still pass.

Verification passed 990 compiler and runner tests, 849 host cases,
74 section checks, 96 demos, two sample apps and eight report tests.
VICE ran 241 fresh steps across the multiply check and 29 changed
prior focused inputs. The 97 standard and 25 other focused inputs
matched saved runs.

[Build verification](optimization/round105-build-verification.json) ·
[Per-program deltas](optimization/round105-comparison.md) ·
[Calibration](optimization/round105-calibration.json)

## Copy candidates on the exact Round 106 baseline

The wrapper reads three fixed input words using indirect loads with a
stack bridge. A direct-read prototype retains the pointer publications
and the order of both reads. Removing the bridge as well gives 497
bytes and 48,275 cycles, down from 500 bytes and 48,869 cycles across
18 inputs. Production selection needs a literal-pointer and stack
observer proof. The final LDX supplies N/Z from the high byte, while
the old PLA supplied N/Z from the low byte. The following LDX must kill
those flags before an observer.

The two prior copy prototypes still compose on this baseline. Together
they save ten bytes and 96 cycles. The omitted fallback scratch writes
need a proof covering source-side aliases and device effects. Shortening
the wrapper needs a proof covering the copy guard's image-page threshold
and raw pointers into the image.

[Direct word-read prototypes](optimization/round105-copy-literal-read-prototype.json) ·
[Wrapper and fallback prototypes](optimization/round105-copy-prototypes.json)
