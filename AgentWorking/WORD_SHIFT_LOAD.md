# Load the high byte directly during a word shift

When a word shift begins with LDX high and LDA low, the backend
can load the high byte directly into A where the old sequence used
TXA. This saves one byte and two cycles each time the packet runs.
The left shift carries the low ASL bit into ROL. The right shift
carries the high LSR bit through PLA into ROR. The original stack
push and pull leave the same pending byte and stack depth.

The read order changes from high then low to low then high, with
the original stack write between them. Both input bytes must belong
to one proved ordinary resident object or a verified two-byte
zero-page parameter claim. The shared image guard protects relocatable
addresses and the ABI. The VICE probe retains both reads of the
cross-page volatile source used to initialize its local word.

| Workload | PRG R72 → R73 | Peddle cycles R72 → R73 |
| --- | ---: | ---: |
| Standalone odd multiplication | 491 → 486 B | 226,630 → 224,010 |
| Standalone bounded reduction | 676 → 675 B | 141,810 → 141,756 |
| Odd multiplication fixture | 1,582 → 1,577 B | 7,746 → 7,676 |
| Bounded reduction fixture | 1,111 → 1,108 B | 30,861 → 30,623 |

Nine of 301 corpus builds shrink and run faster. They save 28
bytes and 1,000 cycles combined. All other 292 binaries match,
including 103 module and placement controls. The three additional
prototype images were declined by the production proof. Two use
location-dependent assembler padding in a shared multiply helper.
The shift fixture has a dynamic pointer whose range the image
proof cannot bound. The focused VICE image exercises both directions.

The exact machine proof steps every 16-bit input in both decimal
settings at 36 actual sites. All 4,718,592 pairs agree on endpoint
registers, flags, carry, pending stack data and ordered transfers
apart from the intended change in the order of the two RAM reads
and the original stack write. The focused VICE image and three
refreshed probes pass 29 steps. All 920 build tests and 848 host
cases pass.

Both changed calibrations use the same zero page, working storage
and measured stack depth. The page-crossing copy calibration
retains its exact binary and timing.

[Corpus measurements](optimization/round73-comparison.md) ·
[Native proof](optimization/round73-native-verification.json) ·
[Calibration](optimization/round73-calibration.json) ·
[VICE proof](optimization/round73-vice-verification.json)
