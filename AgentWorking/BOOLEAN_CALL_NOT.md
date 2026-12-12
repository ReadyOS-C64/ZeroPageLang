# Fold Boolean inversion after a proved call result

The backend checks every reachable return in a local forward
control-flow graph. A direct call can feed the fold when A always
holds zero or one at return. The proof admits literal loads and
explicit masks, and merges the A and carry facts at joins. Unknown
control flow, nested calls, stack effects, and memory writes make the
callee ineligible.

The replacement keeps the call and uses EOR #1 to invert A and
reproduce N/Z. For a packet whose original C is always set, it uses
the callee's carry when proved or emits SEC. For a packet whose C
reflects the original A, it can keep CMP #1 before EOR. Either carry
setup can go when all successors overwrite carry before reading it.
The shared movable-image check and a reference check on all three
packet labels protect alternate entries, layout, and the module ABI.

| Same-source core profile | PRG bytes R69 → R70 | Peddle cycles R69 → R70 |
| --- | ---: | ---: |
| Default | 4,009 → 3,989 | 486,032 → 479,007 |
| KERNAL / scalars | 3,694 → 3,674 | 472,585 → 465,453 |
| KERNAL / scratch | 4,020 → 4,000 | 484,905 → 477,776 |

The nine folds save 60 bytes and 21,286 stepped CPU cycles across
three builds. The third site per profile drops CMP #1 after the
carry-dead proof, which accounts for the extra saving over the R69
prototype. The other 298 corpus images match, including the
unproved parameter-fed return in `operator_precedence_extra` and
all 103 saved module and placement controls. The three standalone
calibrations match byte for byte across their 313 timed cases.

Peddle normal-entry replays and 1,024 machine windows cover both
Boolean inputs, including 512 windows with decimal mode set. An
additional 1,536 cases check the successor paths of the three
carry-dead sites. The VICE probe restores carry explicitly and
checks both inversion results. Its image shrinks from 172 to 160
bytes. All 913 build tests and 848 host cases pass.

The three core profiles have the same zero-page claims and measured
hardware-stack peaks. Image plus claimed zero page falls from 4,011
to 3,991 bytes for default, 3,738 to 3,718 bytes for scalars, and
4,026 to 4,006 bytes for scratch.

[Corpus measurements](optimization/round70-comparison.md) ·
[Native replay](optimization/round70-native-verification.json) ·
[VICE proof](optimization/round70-vice-verification.json) ·
[Core RAM and stack](optimization/round70-core-memory.json)
