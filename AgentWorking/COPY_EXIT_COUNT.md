# Keep the copy count in Y during the fast exit

Round 109 uses TAY to retain the low count byte while the guarded
copy exit computes the last index. TYA restores A before LDY #0 sets
the equal-comparison flags. The rewrite retains the carry restoration,
index stores and scratch publications, and saves one byte at the same
instruction-cycle cost as the original absolute reload.

The matched copy shrinks from 491 to 490 PRG bytes. All 18 inputs
still total 48,800 Peddle cycles. The binary matches the prototype
exactly. Resident working RAM, timed zero-page use and peak stack
depth match Round 108. The other calibration kernels and all 302
corpus PRGs, including all 103 module and placement controls, also
reproduce Round 108. All 296 corpus timings match.

Verification passed 992 compiler and runner tests, 849 host cases,
74 section checks, 96 demos, two sample apps and eight report tests.
The 484 banked Peddle pairs check state and ordered bus accesses across
nine zero-page configurations. VICE ran 82 fresh steps across six
copy inputs, including full-page, partial-tail and overlap fallback
checks. The 97 standard and 53 other focused inputs match saved runs.

[Calibration](optimization/round109-calibration.json) ·
[Banked replay](optimization/round109-native-copy-large.json) ·
[Build verification](optimization/round109-build-verification.json)

The fallback still reloads and publishes the index after the source
read. The raw source can reach device space, so the benchmark's
six-byte and 30-cycle saving still requires a source-domain proof.
The unchanged fallback preserves the original read and write sequence.

Two-byte unrolling of the already-guarded full-page loop adds five
bytes and reduces the benchmark from 48,800 to 46,499 cycles. It
keeps the same order of reads and writes in the prototype. The
production decision needs timing across page counts and layouts.

[Published-index prototype](optimization/round109-copy-published-index-prototype.json) ·
[Full-page unroll prototype](optimization/round109-copy-page-unroll-prototype.json)
