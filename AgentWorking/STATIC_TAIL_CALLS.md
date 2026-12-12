# Static tail calls

R80 replaces a terminal JSR to a private static function or known
math helper with JMP. The callee returns through the caller's
existing return address. This saves nine cycles per executed site
and avoids a two-byte return address while the callee runs. The
final pass keeps labels, including the executable program exit hook.

The pass requires a closed standalone image with a static ABI.
Module, loader, placed and software-stack images take their existing
paths. Unknown controls, inline assembly, stack-pointer instructions,
physical stack observers and stack assertion hooks also prevent the
rewrite. The return must immediately follow the call in the same code
section, with comments allowed between them.

The generic word multiply helper has a PC-dependent assembler
conditional. The layout proof recognizes its exact emitted shape and
bounds the optional jump and fill at 36 bytes. Sites before this block
retain the now-unreachable RTS byte, so the assembler emits the same
padding at the same address. Sites beyond the block can shrink. The
shift stress fixture still triggers the broad pointer-observer guard.
The nested-call smoke fixture has the separate screen-clear padding
pattern and retains its original image.

| Same-source program | PRG R79 → R80 | Peddle cycles R79 → R80 |
| --- | ---: | ---: |
| Tic Tac Toe core, default | 3,972 → 3,970 B | 470,773 → 470,566 |
| Short scalar calls, default | 483 → 479 B | 1,568 → 1,505 |
| Bitwise shifts | 1,422 → 1,418 B | 2,737 → 2,692 |
| Constant-byte-multiply fixture | 624 → 624 B | 1,487,576 → 1,471,448 |

Thirty-five sites in 17 of the 302 builds save 26 bytes and 18,971
cycles. All 17 run faster and 11 shrink. All 302 label sequences,
non-code section shapes and zero-page layouts match. The 103 module
and placement controls are byte-identical. The three core configurations
each save two peak stack bytes. Default uses 12 B, and the scratch
and scalar policies use 14 B each. All four calibration builds are
byte-identical and their 575 cases reproduce prior timings.

Two VICE probes make nested calls through a private wrapper and the
multiply routine. VICE checks both products, the completion marker and
the input bytes in each image. One probe assembles a seven-byte padding
block with the jump and four fill bytes. Both compiler versions emit
that block at the same address. The 97 standard and 29 prior focused
VICE inputs match previously executed binaries.
The first probe's exact images run 262,144 native Peddle pairs across all
initial stack-pointer values and both decimal modes. At the two tested
entries, the new execution saves nine and 18 cycles respectively.
The nested entry's peak added hardware stack falls from four to two
bytes. Registers, flags, live stack and RAM agree at return, apart
from the two changed code bytes and the inactive stack slots.

All 941 build tests, 849 host cases, 74 assembler section fixtures,
96 demos and both sample apps pass. The exact R81 baseline is frozen.

[Corpus comparison](optimization/round80-comparison.md) ·
[Changed sites](optimization/round80-tail-call-sites.json) ·
[Core memory](optimization/round80-core-memory.json) ·
[Native verification](optimization/round80-native-verification.json) ·
[VICE verification](optimization/round80-vice-verification.json) ·
[Emitted multiply padding](optimization/round80-vice-multiply-padding.json)

## Next measurement

The late dead-value prototype understands the register reads of
literal absolute indexed LDA and STA. Running the existing liveness
pass on final emitted code then removes redundant LDX loads and
ORA #0 refreshes exposed by word-store streaming. On exact assembled
trials, both multiply profiles save 20 bytes and 5,240 timed cycles.
Bounded reduction saves two bytes and 18 cycles. Page-copy is exact.
The production pass still needs image and branch-layout guards,
flag-observer tests and broader corpus verification.
[Calibration prototype](optimization/round80-late-cfg-prototype.json)
