# Stream word results into their existing indexed stores

R79 moves the low-byte store before the high-byte computation
in three emitted forms. It covers paired ADC/SBC, a final
ASL/ROL, and the masked sum that uses arithmetic scratch.
The original Y-indexed stores still use Y=0 and Y=1. The
6510 therefore issues the same dummy reads and writes even
when the high byte crosses a page.

The destination and its dummy-read addresses must be in visible
RAM outside the resident image. Delayed operands must resolve to
ordinary RAM, immediate bytes or existing allocated zero-page
storage. The masked form also proves the arithmetic, result and
pointer cells disjoint before rescheduling their publications.
An exact straight-line packet and closed-image guard rule out
alternate entries. PHA variants require the stack-observer proof.

The low operation still supplies carry to the high operation.
ADC and SBC retain the ORA #0 flag refresh for decimal results.
The result and pointer scratch contents, final A/X/Y/P/SP, and
ordered target bus accesses match the original packet.

| Same-source workload | PRG R78 → R79 | Peddle cycles R78 → R79 |
| --- | ---: | ---: |
| Matched odd multiplication, default | 456 → 429 B | 178,946 → 165,846 |
| Matched odd multiplication, managed | 482 → 462 B | 165,322 → 154,056 |
| New cross-page fixture, paired compilers | 453 → 438 B | 639 → 613 |

All 301 existing corpus PRGs match, including the 103 module and
placement controls. The new cross-page case joins the next baseline
as the 302nd input. Bounded reduction and page-crossing copy retain
their exact calibration binaries. The multiplication profiles
keep their resident working data, zero-page use and peak hardware
stack. The managed image restores the same ten borrowed bytes
in all 262 seeded return checks.

Native Peddle verification reassembles the exact emitted images
with byte-neutral labels. It checks 4,718,592 paired executions
at 18 sites with independent carry and decimal modes. Both actual
cross-page images retain the high-store dummy read at $C100
before writing $C200. The new fixture and managed VICE probe also
verify the products and the original input through the full
program entry.

All 938 build tests, 849 host cases, 74 assembler section
fixtures, 96 demos and both sample apps pass. VICE passes
37 fresh steps across the new probe and six changed prior probes.
Twenty-two other focused inputs and 97 standard inputs match
previously executed binaries.

[Corpus comparison](optimization/round79-comparison.md) ·
[Cross-page fixture](optimization/round79-crossing-fixture.json) ·
[Native verification](optimization/round79-native-verification.json) ·
[Default calibration](optimization/round79-calibration.json) ·
[Managed calibration](optimization/round79-managed-calibration.json) ·
[VICE verification](optimization/round79-vice-verification.json)

## Next measurement

Replacing an eligible terminal JSR/RTS with JMP removes a return
round trip. The prototype covers 69 sites in 19 programs and
saves 69 bytes. The 17 completed pairs save 19,241 cycles.
The constant-byte-multiply fixture accounts for 16,128 of those
cycles. Two pairs require the full runner's string-hook support.
Production needs to prove the callee ABI and stack behavior and
account for the multiply helper's location-dependent page padding.
Keeping the original widths in five padded trial images preserves
their labels and still saves 18,045 cycles combined.
[Tail-call prototype](optimization/round79-tail-call-prototype.json)
