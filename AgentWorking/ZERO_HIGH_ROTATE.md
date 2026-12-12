# Rotate carry into a known-zero high byte

R94 replaces the five-instruction register bridge after ASL
with BCC over INX when a reaching immediate load proves X=0.
The low byte stays in A. The pass resets the fact at labels,
calls and X writes. It checks that carry, N/Z and Y are dead
after the original bridge. Each replacement uses a private
label and keeps the existing standalone image and ABI guards.

| Matched odd constant multiply | R93 PRG bytes | R94 PRG bytes | R93 Peddle cycles | R94 Peddle cycles |
| --- | ---: | ---: | ---: | ---: |
| Default | 326 | 322 | 126,022 | 122,616 |
| Managed scratch | 362 | 358 | 112,922 | 109,516 |

Both emitted binaries match their earlier prototypes exactly.
The bounded reduction and page-crossing copy calibrations
reproduce R93. The multiply profiles keep their resident
working RAM, zero-page use and peak hardware stack. All 262
managed cases restore the same ten borrowed bytes.

The 64tass matrix verifies the local branch at all 256 page
offsets. The taken branch crosses a page at one offset. Each
site still saves at least six cycles. The three exact emitted
profiles pass 393,216 paired native runs across every word
input and both decimal settings. Each measured call saves
12–14 cycles with matching registers, RAM and ordered
external accesses. The managed VICE probe exercises both
carry paths and preserves the first result for inspection.

The 975 build tests, 849 host cases, 74 section checks, 96 demos
and both sample apps pass. All 302 corpus binaries match R93,
including the 103 module and placement controls. VICE passes
118 fresh steps. The 97 standard plans and 30 other focused
inputs match prior executions.

[Calibration](optimization/round94-calibration.json) ·
[Native checks](optimization/round94-native-verification.json) ·
[Branch placement](optimization/round94-branch-matrix.json) ·
[VICE checks](optimization/round94-vice-verification.json) ·
[Build verification](optimization/round94-build-verification.json)

## Two consecutive carries

A neighboring shift still uses a register bridge when X is
known to hold one bit. A hand-assembled alternative forms the
two-bit high byte directly. It uses the first low carry to
select bit 1 in X and the next low carry to set bit 0. The
default profile drops from 322 to 321 bytes and from 122,616
to 120,913 cycles. The managed profile drops from 358 to 357
bytes and from 109,516 to 107,813 cycles. Both prototypes
pass 262 calibration cases and 131,072 paired native calls.
[Prototype results](optimization/round94-two-carry-prototype.json)
