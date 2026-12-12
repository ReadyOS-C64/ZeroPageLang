# Prove zero-page stack pointer instruction widths

Round 135 tightens the encoded byte bound used by final branch shortening
on private software-stack programs. Each stack pointer pair must have a
unique, unsectioned two-digit hexadecimal equate with both bytes in zero
page. The sizer counts canonical direct references, direct high-byte
references, and supported `(pointer),y` instructions as two bytes. It uses
the existing conservative bound for forced widths, duplicate or nonliteral
definitions, and other operands. Other branch-layout consumers use the
existing width rules.

The leaf accumulator stack benchmark matches the Round 134 prototype at
258 PRG bytes and 18,829 Peddle cycles, saving three bytes and 66 cycles.
The other five ABI variants retain their binaries and cycle counts.
[Matched benchmark comparison](optimization/round135-comparison.md)

The other 314 artifacts in the full corpus match Round 134, including
all 103 module and placement controls. All 759 DLL sidecars and disk
payloads match byte for byte. The full Peddle suite, 1,016 Zig tests,
14 report tests, and 74 assembler section checks pass. The standard
demo PRGs match Round 134.
[Corpus and VICE evidence](optimization/round135-stack-pointer-branch-widths.json)

The assembler and the signed-range unit tests cover the final byte of the
branch span, including forced absolute operands and a pointer at the top of
zero page. The pinned assembler accepts 16 exact-range cases and rejects
their 16 one-byte-longer counterparts. Peddle checks 18 paired reservations
around page and exact-fit boundaries, including the overflow paths. A focused VICE program executes
the leaf benchmark loop and checks its checksum through the border color.

The follow-up assembled prototype omits the 16-bit carry-out branch when
the private software stack and maximum reservation are provably far below
`$10000`. It saves 2–4 bytes and 128–192 cycles across the three stack
benchmarks. Integration needs an invariant on live SP for all reservation
sites, including recursive calls, and must retain the configured capacity
check and the general carry path for externally visible stacks.
[Reservation carry prototype](optimization/round135-next-guard-carry-prototype.json)
