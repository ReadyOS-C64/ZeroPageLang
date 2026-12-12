# Reuse the guarded copy tail test

Round 106 branches from the existing tail-count test to the destination
page correction when the tail is empty. For a nonempty tail, the final
DEX leaves Z set. BEQ skips the page correction, then both paths use DEY
to recover the last logical byte. The destination pointer, final index,
scratch publications and outgoing flags follow the original calculation.

The matched page-cross copy shrinks from 500 to 498 PRG bytes and
speeds up from 48,869 to 48,839 Peddle cycles across 18 inputs. The
banked replay measures four cycles saved at full-page exits and two
at partial-tail exits, with matching fallback timing in that matrix.
The kernel still uses four timed zero-page bytes, 24 resident working
bytes and six additional stack bytes. The matched multiply, managed
multiply and bounded reduction reproduce R105.

The native oracle checks 472 before/after pairs, including overlap,
page boundaries, mapped ROM, I/O, all-RAM banking and nine zero-page
configurations. It checks ordered memory bus events, final CPU state,
and scratch restoration. The focused VICE case checks both 256- and
257-byte copies and a one-byte overlap fallback. In the first version
of that case, the overlap fallback changed the source of the later
copy. The corrected fixture records the overlapping write before
restoring the source byte for the full-page check.

All 302 corpus PRGs reproduce R105, including the 103 module and
placement controls. All 296 measured corpus timings match. The final
compiler passes 990 compiler and runner tests, 849 host cases,
74 section checks, 96 demos, two sample apps and eight report tests.
VICE ran 40 fresh steps across three copy inputs. The 97 standard
and 53 other focused inputs match saved runs.

[Calibration](optimization/round106-calibration.json) ·
[Native bus replay](optimization/round106-native-copy.json) ·
[Zero-page profiles](optimization/round106-copy-profiles.json) ·
[VICE check](optimization/round106-vice-copy-tail.json) ·
[Build verification](optimization/round106-build-verification.json)

At the fallback loop entry, CPX and CMP leave the loaded index in X
and A. Reusing those registers in the following body saves six bytes
and 21 cycles on the exact R107 baseline. Selection must prove the
body has no alternate entry and that CLC/ADC still overwrite the
flags before any consumer. The removed loads read resident index
slots, and the emitted write and scratch order is identical.

[Fallback index prototype](optimization/round106-copy-index-reload-prototype.json)
