# Dead scratch writes in direct literal word stores

R64 removes redundant scratch publication between direct word stores.
The earlier literal-pointer pass leaves a word packet that captures A/X,
publishes the fixed pointer, then emits two absolute,Y target writes. Only
the captured value's high byte is read within that packet. If all paths to
a retained later packet overwrite the old pointer pair and value low byte
before reading them, the earlier packet can omit those three writes and
the pointer-low load.

The pass scans backwards within one emitted basic block and keeps the
last complete packet as the kill. Other edits cannot serve as kills.
Known straight-line leaves may intervene when their complete machine
body proves disjoint from the three scratch bytes and returns with a
balanced stack. The proof resolves numeric and symbolic zero-page
operands to their actual addresses and resident operands to owned
storage. Branches, labels, unknown calls and unproved memory effects
end the scan. The whole-image check proves code addresses and the moved
resident layout cannot be observed.

The high-byte capture, pointer-high load, Y reset, two target stores and
their exact absolute-indexed operands remain. These instructions preserve
A/X/Y/P/SP at both target writes and at packet exit, including the
page-crossing dummy read. There is no new scratch, storage, or stack
depth. The only byte values that may differ temporarily are the private
scratch bytes proved dead until the retained kill.

| Same-source workload | PRG bytes R63 → R64 | Peddle cycles R63 → R64 |
| --- | ---: | ---: |
| Cross-page store regression | 203 → 194 | 269 → 257 |
| Matched odd constant multiplication | 579 → 534 | 265,930 → 250,210 |

The matched odd multiplication removes four instructions in five of
six word packets. The resulting PRG is byte-identical to the measured
strict counterfactual. It uses the same zero-page bytes and peak
hardware stack. Bounded reduction and page-crossing copy match their
R63 binaries and timings. The managed VICE image shrinks from 205
to 197 bytes with its pointer pair at $24 and value pair at $28. It
passes all six steps, including target bytes at $C1FF and $C200. The
updated R63 private-leaf VICE probe also passes all eight steps.

Three backend tests verify both memory policies, a conditional kill,
an intervening leaf that touches pointer scratch, and raw numeric
aliases to the remapped pointer pair and value low byte.
The 891 build tests and full 845-case host suite passed. The 298-program
comparison has one smaller build and 297 identical binaries, with
matching labels and zero-page layouts in all programs. The 103 saved
module and placement controls retain their exact PRGs.
See [corpus comparison](optimization/round64-comparison.md)
and [VICE verification](optimization/round64-vice-verification.json).
