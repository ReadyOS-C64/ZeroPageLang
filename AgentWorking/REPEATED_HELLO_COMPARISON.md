# Repeated greeting: nine local builds and two reference results

Updated 2026-10-21. Compile and static inspection only. No target programs, emulators,
VICE sessions, or runtime/cycle measurements were executed.

## Results

All sizes are bytes. The PRG size includes the two-byte load header. Resident
RAM includes the loaded image, BSS outside that image, compiler/application
zero-page scratch, and display buffers. Stack capacity is shown separately.

| Version | PRG file | Resident RAM | Software-stack budget | RAM including stack budget |
| --- | ---: | ---: | ---: | ---: |
| Oscar64, `-n -Os` | 446 | 1,454 | 4,096 | 5,550 |
| ZeroPage console | 687 | 1,689 | 0 | 1,689 |
| cc65, `-O --codesize 100` | 1,234 | 2,258 | 2,048 | 4,306 |
| Handwritten ASM, reference | 522 | 3,563 (reconstructed) | 0 | 3,563 |
| ZeroPage buffered micromodule | 592 | 3,628 | 0 | 3,628 |
| ZeroPage mostly high-level micromodule | 2,247 | 5,275 | 0 | 5,275 |
| ZeroPage balanced micromodule | 1,836 | 4,865 | 0 | 4,865 |
| cc65 portable buffered, `-O` | 1,249 | 4,297 | 2,048 | 6,345 |
| Oscar64 portable buffered, `-n -Os` | 593 | 3,632 | 4,096 | 7,728 |
| Oscar64 idiomatic buffered, `-n -Os` | 656 | 3,702 | 4,096 | 7,798 |
| Adder, reference | 2,895 (reported) | 5,083 (reported, unverified accounting) | Unknown | Unknown |

Resident RAM excludes shared KERNAL/BASIC workspace, the shared hardware stack,
and the 1,000 four-bit color RAM cells at `$d800-$dbe7`. Software-stack budgets
are configured capacities, not measured usage. Oscar64's optimized native
listing has no application software-stack frame; its stock linker still
provides a 4 KB stack region. No example allocates from a heap or uses an REU.
Unused heap capacity is not counted. Including color cells adds 1,000 addressed
cells to the locally derived totals, not 1,000 bytes of ordinary eight-bit RAM.
The reference Adder accounting cannot be normalized without its binary/map.

The new ZeroPage module saves 95 PRG bytes against the console example while
using 1,939 more resident RAM bytes. It is 70 PRG bytes larger than the reported
hand assembly (13.4%). These are size observations, not performance findings.

## Source files and implementation scope

- `examples/repeated_hello.zp64`: original ZeroPage console version.
- `examples/comparison/repeated_hello.c`: identical C source compiled by cc65
  and Oscar64; a direct-screen console port, not `printf` or a ROM printer.
- `examples/repeated_hello_buffered.zp64`: driver for the new micromodule.
- `examples/micromodules/repeated_hello_display.zp64`: ring, screen flip,
  greeting, frame-counter, and RUN/STOP functions using ZeroPage inline asm.
- `examples/repeated_hello_buffered_highlevel.zp64` and
  `examples/micromodules/repeated_hello_display_highlevel.zp64`: an alternative
  driver/module pair with ordinary ZeroPage handling display state and loops.
- `examples/repeated_hello_buffered_balanced.zp64` and
  `examples/micromodules/repeated_hello_display_balanced.zp64`: a third buffered
  pair combining typed state with assembly for bulk fill, row clear, and copy.

The C console follows the ZeroPage runtime: the same visible-screen clear,
four row-address tables, PETSCII conversion, direct white character output,
screen/color scroll, and last-row clear. The main loop polls the ninth raster
bit and defers the newline until the next greeting, just like the ZeroPage
source. Numeric PETSCII greeting bytes avoid compiler character-map differences.
The C source sets `$d018 = $14` because cc65's standard startup selects a
lowercase character set; this restores the normal uppercase BASIC display to
match the original ZeroPage console. Standard compiler startup remains linked.

Oscar64 performs whole-program specialization on this source. Its native listing
merges identical screen/color low-byte tables, inlines small functions, narrows
the PETSCII conversion using the fixed greeting, and generates `BIT`/sign-branch
raster waits. These are compiler results; the C source is shared unchanged.
ZeroPage retains its existing general console runtime. This is a comparison of
these programs and their runtime choices, not an isolated compiler benchmark.

All three buffered ZeroPage modules and the buffered C versions follow the reference presentation architecture:

1. Wait for the low-to-high ninth-raster-bit transition.
2. Flip a pending completed screen on the following frame boundary.
3. Start with a count of ten frame events, then print every nine frame events.
4. Print mixed-case screen-code `Hello, World!` into a 25-row text ring.
5. Advance the ring head and clear the recycled row when scrolling.
6. Copy the rotated ring into the hidden screen, then mark it pending.
7. Poll RUN/STOP and warm-start after release.

### Mostly high-level alternative

The original micromodule has 202 handwritten assembly instructions. The
alternative has ten: one KERNAL screen-clear call, four raster-wait instructions,
and a five-instruction 40-byte copy kernel. Each driver has one additional
terminal warm-start jump. These are source mnemonic counts, excluding labels
and the compiler's register/status preservation wrappers.

The alternative uses a typed `RepeatedHelloState` struct, bool fields, pointer
field access, ordinary arithmetic/conditionals, a greeting array, and loops for
ring initialization, row clearing, glyph output, and page-copy orchestration.
The state is a singleton stored in `init`'s normal static frame. Returning its
address follows ZeroPage's documented static-lifetime ABI; it is not a software
stack local. Another call to `init` resets the same state object.

Only the copy kernel requires fixed application ZP pairs `$20/$21` and `$22/$23`.
The compiler additionally uses `$fb/$fc` for pointer access, giving six ZP bytes
outside the image. The old 14-byte fixed display-state reservation is not used.
The eight-byte state, pointer slots, greeting, and arithmetic scratch are all
already included in the new 2,245-byte loaded image.

This costs 1,655 extra PRG bytes and 1,647 extra resident RAM bytes compared with
the assembly-heavy buffered program. It reduces handwritten module assembly by
95%, but is not a binary-size or speed optimization. The retained row kernel
copies each 40-cell row in assembly while row selection and pointer setup are
ordinary ZeroPage. The general pointer/struct/arithmetic lowering generates much
more code than the hand-specialized module. The greeting is a local constant
array, including initialization code and static storage, to avoid the current
unqualified imported-constant lookup limitation.

The buffered programs were only compiled. No equivalence, frame budget, or
performance validation is claimed. The comparison checks both import aliases
and verifies the previous four PRG files remain byte-for-byte unchanged.

### Balanced alternative

The balanced module retains the typed singleton state, high-level frame flip
and countdown logic, high-level ring/cursor decisions, an ordinary glyph array
and loop, and high-level keyboard polling. Assembly performs the four-page
ring fill, cleared-row fill, and complete rotated-page copy. The original and
mostly high-level modules remain separate unchanged files.

Its module has 66 handwritten assembly instructions, compared with 202 in the
assembly-heavy version and ten in the mostly high-level version; each driver
still has a one-instruction terminal warm-start jump. The resulting PRG is
1,836 bytes, 411 bytes (18.3%) smaller than the mostly high-level alternative.
Resident RAM is 4,865 bytes, 410 fewer. This is a source/binary-size tradeoff,
not a timing or behavior-equivalence result.

The hidden-screen selection is represented as `back_page: u8`, the high address
byte of one of the two fixed screen matrices, rather than an ordinary arbitrary
pointer. Its values are `$04` and `$24`, toggled with `$20`; the VIC selection
byte is toggled independently with `$80`. This narrower field is intentional
because it encodes a fixed C64 screen placement, not an unrestricted address.
State is seven bytes in the ordinary static image. Application scratch is
`$20-$23` plus `$30` (five bytes), and compiler pointer scratch is `$fb/$fc`.

Its copy is row-wise through indirect pointers. It does not reproduce the
reference's self-modifying four-quarter copy. The module uses immediate glyph
stores and arithmetic row addressing rather than embedded row/text tables.
ZeroPage automatically preserves registers/status around inline asm; the size
includes those wrappers and the normal function ABI. The reference disables
CPU IRQs with `SEI`; this module persistently masks CIA1/VIC interrupt sources
instead, since a standalone ZeroPage asm block restores its saved status.

The same presentation architecture does not establish matching frame timing.
The indirect copy might cross a frame boundary, and none of the generated
programs were executed. Direct-console variants render uppercase text in place;
the buffered module selects the lowercase character set and writes the original
mixed-case screen codes. The direct variants do not include the buffered
module's custom RUN/STOP exit.

### Buffered C additions (2026-10-21)

`examples/comparison/repeated_hello_buffered.c` is shared unchanged between
cc65 and Oscar64. It retains the first portable implementation as a separate
variant. State is ordinary C static storage, with local loops/pointers for
initialization, recycled-row clearing, glyph output, and 25 indirect row copies.
It flips a completed hidden page on the following frame event, uses the same
initial ten/subsequent nine-event countdown, and polls RUN/STOP until release.
The `shown` flag in the ZeroPage module has no reader, so the C version omits it.
Both C variants clear front/color storage explicitly using the current KERNAL
text-color byte; ZeroPage instead calls the KERNAL clear routine. The hidden
screen is populated before its first flip. The C versions mask CIA1/VIC IRQ
sources, matching the ZeroPage module's ownership convention.

Only the final `JMP $fe66` uses inline assembly (one instruction per build);
preprocessor guards select cc65/Oscar64 syntax in the portable file. An initial
integer-to-function-pointer ROM call crashed Oscar64 1.32.268 during compilation,
so it was replaced by this explicit terminal jump. No target program ran.

Listing inspection also found both compilers could remove/forward a discarded
CIA ICR read after writing its interrupt mask. The source keeps the read in a
separate helper and stores its result in a volatile byte, ensuring an actual
hardware acknowledgement read in both final listings. That retained byte is
part of the four BSS bytes. cc65's BSS still overlays its discardable ONCE image;
Oscar64 places the four bytes after its image. The updated cc65 buffered PRG is
1,249 bytes; earlier intermediate numbers preceded this static correctness fix.

`examples/comparison/repeated_hello_buffered_oscar64.c` is an additional,
Oscar64-specific implementation; the portable version is preserved. It uses
`byte`, `word`, `bool`, typed 40-cell rows, `vic_setmode`, `vic_waitFrame`, named
VIC/CIA registers, a native `s"Hello, World!"` screen-code string, and
`memset`/`memcpy` intrinsics. It copies the rotated ring in two contiguous spans
rather than one row at a time. Oscar64 emits a 39-byte native memcpy helper
for variable-size spans, and inlines the fixed-size fills/greeting copy.
The source has one terminal assembly jump and no handwritten copy kernel.
`vic_setmode` explicitly configures text mode and VIC bank 0; the portable
version inherits the normal bank and mode and sets only the screen/font selector.

This idiomatic version is 656 PRG bytes and 3,702 resident RAM bytes, versus
593/3,632 for portable Oscar64. The extra 63 file bytes and 70 resident bytes
are a measured code-size tradeoff, not a performance claim. Its additional
scratch is `$0d-$12`, `$19/$1a`, `$1b`, `$1f/$20`, `$23/$24`, and `$43-$49`:
20 bytes. Portable Oscar64 uses 13 bytes: the same set excluding `$0d-$12`
and `$49`. All Oscar64 application software-stack sections are empty; the stock
4 KB capacity remains separately reported. cc65 uses software-stack locals;
its 2 KB capacity is not a measured high-water mark.

All loaded images and extra BSS end below `$2400`, so they cannot overlap the
back screen or ring. Static checks verify native scratch operands, greeting
bytes, CIA acknowledgement loads, terminal jumps, copy addressing, BSS overlap,
and zero-sized Oscar64 application stack sections. All six pre-existing PRGs
retain their saved hashes and measurements. No emulator, timing, or target run
was used for these additions.

## Resident RAM derivation

| Local build | Loaded image | Additional BSS | Additional ZP | Display RAM | Resident total |
| --- | ---: | ---: | ---: | ---: | ---: |
| Oscar64 | 444 | 2 | 8 | 1,000 | 1,454 |
| ZeroPage console | 685 | 0 | 4 | 1,000 | 1,689 |
| cc65 | 1,232 | 0 | 26 | 1,000 | 2,258 |
| ZeroPage buffered | 590 | 0 | 14 | 3,024 | 3,628 |
| ZeroPage mostly high-level | 2,245 | 0 | 6 | 3,024 | 5,275 |
| ZeroPage balanced | 1,834 | 0 | 7 | 3,024 | 4,865 |
| cc65 portable buffered | 1,247 | 0 | 26 | 3,024 | 4,297 |
| Oscar64 portable buffered | 591 | 4 | 13 | 3,024 | 3,632 |
| Oscar64 idiomatic buffered | 654 | 4 | 20 | 3,024 | 3,702 |

The assembly-heavy buffered image is `$0801-$0a4e`: 12 BASIC launcher bytes, 574 machine-code
bytes, two one-byte static locals, and two compiler scratch bytes. Its fixed
display/state reservations are documented in `docs/memory-model.md`. Front and
back visible screen cells use 1,000 bytes each; the ring initialization clears
1,024 bytes. Allocating all three as complete 1 KB blocks instead would add 48
bytes to the buffered resident totals here and for the hand-ASM reconstruction.

cc65's two BSS bytes overlay its discardable ONCE startup region. Counting both
the entire loaded image and another two bytes of BSS would double-count them.
Its linker allocates and startup saves/restores the 26-byte `$02-$1b` ZP pool.
The normal software-stack budget is 2,048 bytes below `$d000`.

Oscar64's additional BSS follows the image. Its map ZEROPAGE section is empty,
but the native listing uses scratch at `$19/$1a`, `$1b/$1c`, `$23/$24`, and
`$43/$44`: eight bytes. Three fixed BASIC-repair workspace addresses written by
the stock return path are classified as shared system workspace, not private
compiler scratch. Its configured software-stack region is `$9000-$9fff`.

The [reference gist](https://gist.github.com/dylan/d69fe4defda1456b4d2cb0f13c393b73/)
reports 522 bytes for assembly and 2,895 bytes for Adder. They were not rebuilt.
Its 2,586-byte assembly resident figure omits a buffer and reports 18 ZP bytes,
while the source declares 19. Reconstructed on the same convention as our
builds, assembly needs `520 + 19 + 1000 + 1000 + 1024 = 3563` bytes. Adder's
reported resident figure remains 5,083, explicitly unverified; it is not an
independent result or necessarily the same accounting convention.

## Reproduction and static checks

Tools used: Zig 0.16.0, 64tass 1.60.3243, locally installed cc65 whose executable
reports `cl65 V2.18 - N/A` (Homebrew package path 2.19), and Oscar64 1.32.268,
local source checkout `c7b83577c5e7c5e61208d18dd38d89d27886e46c`.

```sh
ZEROPAGE_OSCAR64=/Users/karlprosserpp/tools/oscar64/bin/oscar64 \
  python3 scripts/compare_repeated_hello.py
```

Tool lookup follows explicit `ZEROPAGE_ZIG`, `ZEROPAGE_CL65`, and
`ZEROPAGE_OSCAR64`, then sibling `../zeropage-tooling/bin`, then `PATH`.

The script builds the current ZeroPage compiler, compiles nine samples, checks
load addresses and map/file lengths, handles BSS/image overlap, checks the
buffered ZP accesses and buffer stores, verifies the greeting in C artifacts,
and compiles the micromodule under a second import alias. The alias builds
produce identical executable bytes. Oscar64's native listing is checked for
the expected scratch registers. All static checks passed. The script never
invokes the Oscar64 `-e`/`-ep` options or any other target executor.

`scripts/render_repeated_hello_comparison.py` reads `results.json` and renders
the exact numbers with Pillow. Use the bundled workspace Python with Pillow.
The PNG was visually inspected for clipping and readable notes.

Generated PRGs, maps, source assembly/listings, SHA-256 records, JSON, table,
and `repeated_hello_comparison.png` are in `build/repeated_hello_comparison/`.
These are ignored build artifacts and can be regenerated. The source/report
files remain in the repository. No changes to the compiler or runtime were
needed; runtime correctness and timing validation are deferred by request.

Compiler flag references: [cc65 manual](https://cc65.github.io/doc/cc65.html),
[Oscar64 manual](https://github.com/drmortalwombat/oscar64/blob/main/oscar64.md).
