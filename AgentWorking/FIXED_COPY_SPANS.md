# Fixed spans for absolute-indexed copies

Round 51 proves fixed source and destination addresses for a private byte copy
whose observed counts fit within one full page and a one-byte tail. It uses
`LDA absolute,Y` and `STA absolute,Y` for the page and scalar absolute operands
for the 257th byte. The replacement uses a short loop for counts below 256.
It keeps the source counter and last-index/last-target scratch values, and
keeps Y and all live CPU state. It relies on the finalized return path killing
the changed A, X and arithmetic flags.

The analysis walks admitted caller statements and tracks known scalar and
pointer values. It checks flattened storage names across both executed and
unexecuted scopes. Unknown values can flow to data stores and assertions,
but every address, loop predicate, and copy count used by the proof must be
known. It checks the source's raw reads and writes against a conservative
bound on the entire finalized PRG, including zero-page lifecycle data. The
same assembler layout model bounds the proposed replacement. The guarded
round 50 loop remains the path for dynamic inputs, unsupported caller effects,
unproved spans, and incompatible layouts. Source declarations pass through
the existing emitter and its diagnostics before the final replacement.

| Fixture | R50 → R51 PRG bytes | R50 → R51 Peddle cycles |
| --- | ---: | ---: |
| Default page-crossing copy | 925 → 761 | 489,598 → 487,407 |
| KERNAL scalar allocation | 962 → 800 | 478,841 → 476,642 |
| KERNAL scratch allocation | 962 → 800 | 478,841 → 476,642 |

These three builds recover 488 of the 491 bytes added by round 50. Each is
one byte larger than round 49 and retains its measured speed gain. The other
288 builds match round 50. The guarded copy calibration is byte-identical at
509 PRG bytes and 48,989 cycles. The two other matched calibration PRGs and
timings also match. Fixed copy instructions no longer borrow the string
pointer for their source. Declared zero-page allocations and restoration
records match round 50.

Independent checks verify 308 paired copy calls and 52 complete paired
program returns across 13 fixed images. The oracle checks both overlap
directions, equal bases, near-bank spans, count boundaries, actual NMOS bus
addresses, remapped pointers, scratch and live stack, and restored zero page.
The representative 257-byte disjoint copy takes 3,949 cycles, down from
4,603. Twelve dynamic, public, volatile and protected-address controls keep
identical assembly and PRGs. A fresh real-ROM VICE run verifies the fixed
257-byte copy with remapped pointers and checks its endpoint and destination
canaries. The 97 standard VICE plans and inputs reproduce previous runs.
All 840 unit tests, 838 host cases, 74 section fixtures, 96 demos, two sample
apps, and eight report tests pass. All 103 module and placement controls match.

[Round comparison](optimization/round51-comparison.md) ·
[Calibration](optimization/round51-calibration.json) ·
[Verification](optimization/round51-build-verification.json)

Round 52 repaired two missed ABI cases in the shared source proof. A
noncanonical Boolean no longer supplies a fixed source, and a byte-sized
copy result carries only the emitted low byte into the caller's next count.
See [typed replay correction](WIDE_INDEX_BASES.md#typed-replay-correction).
