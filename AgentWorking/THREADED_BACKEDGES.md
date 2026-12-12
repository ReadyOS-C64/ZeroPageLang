# Thread short branches through loop backedges

Round 108 retargets a conditional branch whose target falls directly
through labels to an unconditional JMP. It uses the same predicate and
requires the final destination to be earlier in the same code section.
The conservative width bound includes the branch's two bytes and admits
at most a 128-byte backward displacement. The original JMP and entry
labels remain available to the wrap path and any other incoming edge.

The copy benchmark reproduces the assembled prototype exactly. It keeps
its 491-byte PRG and runs in 48,800 Peddle cycles, down from 48,812 across
18 inputs. The banked replay shows four cycles saved per non-wrapping
fallback iteration. Fast-path timing, all target writes, zero-page use,
and stack depth match the baseline.

The implementation also applies to ordinary word increments, including
the Oscar64-derived wide-index regression, which saves 510 cycles.
Four of 302 corpus builds change and save 537 cycles in total. The
other 298 PRGs are byte-identical, including all 103 module and
placement controls. All PRG sizes, label sequences, non-code section
sizes and zero-page allocations match Round 107. The compiler applies the
rewrite only to the validated standalone layout path. Unit coverage
checks the signed range boundary, the original jump entry, and rejection
when an instruction intervenes between the label and JMP.

Verification passed 992 compiler and runner tests, 849 host cases,
74 section checks, 96 demos, two sample apps and eight report tests.
The 484 banked Peddle pairs cover wrap, overlap, ROM and I/O fallback,
and nine zero-page configurations. VICE ran 68 fresh steps across
five copy inputs. The 97 standard and 53 other focused inputs matched
saved runs.

[Calibration](optimization/round108-calibration.json) ·
[Banked replay](optimization/round108-native-copy-large.json) ·
[Per-program deltas](optimization/round108-comparison.md) ·
[Build verification](optimization/round108-build-verification.json)

The next copy prototype reads the index already published to compiler
scratch and drops its second publication. It reduces the image from
491 to 485 bytes and saves 30 cycles. This depends on the intervening
indirect source read being unable to alter either copy of the index.
Treat device effects and scratch aliases as proof obligations. A
separate fast-exit prototype saves one byte at equal timing by retaining
the count low byte in Y until the final publication.

[Published-index prototype](optimization/round108-copy-published-index-prototype.json) ·
[Fast-exit prototype](optimization/round108-copy-index-update-prototype.json)
