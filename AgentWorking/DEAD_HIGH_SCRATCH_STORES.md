# Overwritten pointer-value scratch stores

R83 removes writes to the high byte of `zeropage_ptr_value` when
another store overwrites that byte on the same straight-line path.
The pass resolves the actual compiler-owned resident object or a
two-byte managed zero-page claim. It tracks the last write in each
block and clears that proof at branches, labels, calls, uncertain
aliases and indirect accesses. The final write stays available to
later code.

The intervening reads and writes must be disjoint from the tracked
byte. Fixed absolute indexed accesses account for the whole index
range and the uncorrected page. The original target stores, including
the page-crossing dummy reads, stay in order. The pass uses the existing
closed-image proof before shortening code.

| Matched calibration | PRG R82 → R83 | Peddle cycles R82 → R83 |
| --- | ---: | ---: |
| Odd multiplication, default | 403 → 388 B | 157,200 → 151,960 |
| Odd multiplication, managed scratch | 436 → 426 B | 145,410 → 141,480 |
| Bounded reduction | 664 → 664 B | 141,054 → 141,054 |
| Page-crossing copy | 509 → 509 B | 48,989 → 48,989 |

Each multiplier loses five writes. The matched runs keep their
resident working data, timed zero-page addresses and peak stack.
The managed multiplier restores the same ten borrowed bytes in
all 262 seeded return checks.

The streamed word-store fixture removes two writes and saves six
bytes and eight cycles. The other 301 corpus images match, including
all 103 module and placement controls. All 302 non-code section
shapes and physical zero-page layouts match.

Native Peddle verifies 393,216 paired full benchmark calls. The
original and optimized images agree on registers, flags, relocated
working storage, RAM outside the image and ordered external bus
accesses. Half of the calls use decimal mode. The crossing probe
retains both the input and output dummy reads. Its VICE run verifies
all six products and the preserved input. Seven prior focused probes
pass 31 fresh steps. The other 26 and all 97 standard VICE inputs
match previously executed binaries. All 949 build tests, 849 host
cases, 74 assembler section fixtures, 96 demos and both sample apps
pass.

[Corpus comparison](optimization/round83-comparison.md) ·
[Removed writes](optimization/round83-dead-high-sites.json) ·
[Native verification](optimization/round83-native-verification.json) ·
[VICE verification](optimization/round83-vice-verification.json)

## Next measurement

The next prototype tracks both bytes of pointer scratch and the
high byte of multiply-input scratch. It removes writes proved
dead at a later overwrite and reruns register liveness for the
initializers. The replay models LDX absolute,Y as reading Y and
writing X and N/Z. The default multiplier saves 14 bytes and
4,716 cycles, the managed multiplier saves 12 bytes and 4,192
cycles, and bounded reduction saves eight bytes and 330 cycles.
All 393,216 paired native multiplication calls agree.
[Prototype evidence](optimization/round83-scratch-pair-prototype.json)
