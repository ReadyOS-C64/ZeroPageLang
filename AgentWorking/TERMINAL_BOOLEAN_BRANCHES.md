# Branch directly on terminal Boolean NOT conditions

The optimizer recognizes a terminal conjunction of Boolean NOT tests.
Each test originally compared an input with one, materialized the
inverted byte, then compared that result with zero. The replacement
uses the first comparison to branch directly to the existing false
block. The next operand is read only when the preceding operand is
zero. The original literal return sets A and N/Z, and SEC at the
common return restores carry from the eliminated CMP #0.

The pass admits a single closed test as well as a chain. It requires
the exact terminal return, no outside references to the edited
labels, and a conservative bound for every new relative branch.
The original label sequence and operand loads are retained. The
shared image guard protects address observations, placements, and
module and ABI controls.

| Core profile | PRG R71 → R72 | Peddle cycles R71 → R72 |
| --- | ---: | ---: |
| Default | 3,989 → 3,974 B | 479,007 → 478,592 |
| KERNAL / scalars | 3,674 → 3,659 B | 465,453 → 465,065 |
| KERNAL / scratch | 4,000 → 3,985 B | 477,776 → 477,416 |

Six tests across three builds save 45 bytes and 1,163 Peddle cycles.
The other 298 images match, including all 103 saved module and
placement controls. All zero-page layouts and measured core stack
peaks match. The three calibrated binaries remain byte-identical
across 313 timed inputs.

Peddle checks 1,048,576 paired windows, including every combination
of the two input bytes on all four actual emitted pairs. It compares
endpoint registers and flags, verifies ordered direct input and
return-stack accesses, and rejects any writes. Half the cases run
with D set. The harness distinguishes the direct operand reads from
the RTS dummy fetch, which can touch the adjacent static frame.
The VICE probe shrinks from 265 to 250 bytes and passes all six
steps. All 917 build tests and 848 host cases pass.

[Corpus measurements](optimization/round72-comparison.md) ·
[Native proof](optimization/round72-native-verification.json) ·
[VICE proof](optimization/round72-vice-verification.json)
