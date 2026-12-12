# Repeated greeting: compile-only analysis

Source: `examples/repeated_hello.zp64`.
Reference: <https://gist.github.com/dylan/d69fe4defda1456b4d2cb0f13c393b73/>,
retrieved 2026-10-20 (revision `12a2a251ef4eef6a25562e31e74af5e967645b18`).

## Scope and behavior

Translate the every-nine-frames greeting into the existing ZeroPage console API.
No compiler or runtime changes. Compile and inspect only: no host 6510 emulator,
VICE, target execution, cycle measurement, or runtime measurement.

Poll bit 7 of volatile `$d011` through a low/high transition. This identifies
one line-256 boundary per video frame; the current `sleepFrames` helper only
examines `$d012` and can observe both lines 0 and 256 as zero. Avoid that helper
here without changing the runtime in an unrelated task.

The countdown starts at ten to mirror the reference's frame-9 initial trigger,
then resets to nine. The newline happens immediately before each greeting after
the first. This defers scrolling until the next greeting is ready: the 25th
greeting stays on row 24 during the intervening wait.

This is a console translation, not a reproduction of the presentation engine.
The console normalizes letters to uppercase PETSCII and uses the inherited
character set (uppercase on a normal BASIC launch), displaying `HELLO, WORLD!`.
It writes and scrolls visible screen/color RAM directly. It has no ring buffer,
back screen, pending flip, shown flag, or custom RUN/STOP exit. KERNAL interrupts
remain enabled. No claim of exact frame-for-frame screen equivalence, tear-free
updates, or completing scrolling inside a frame is made without execution. The
reference prepares a back screen and flips later; this writes on its trigger.

## Build and verification

Build the working-tree compiler with `ZEROPAGE_ZIG` when configured, otherwise
the pinned sibling tooling compiler. Then:

```sh
./zig-out/bin/zp64c compile examples/repeated_hello.zp64 -o build/repeated_hello.prg
```

64tass reports version 1.60.3243. Host file inspection checked the PRG header,
actual file length, section map, labels, greeting bytes, and additive accounting
against one another. All checks passed. Compilation includes Zig parser
validation and assembly. No target tests were executed, per user instruction.
Artifacts under ignored `build/`: `.prg`, `.prg.asm`, `.prg.labels`, `.prg.zpmap.json`.

## File breakdown

| Component | Bytes | Loaded addresses, inclusive |
| --- | ---: | --- |
| PRG address header | 2 | File only |
| BASIC launcher | 12 | `$0801-$080c` |
| Main machine instructions | 278 | `$080d-$0922` |
| Main static frame | 4 | `$0923-$0926` |
| Console/clear machine instructions | 269 | `$0927-$0a33` |
| Four row-address tables | 100 | `$0a34-$0a97` |
| Compiler arithmetic scratch | 2 | `$0a98-$0a99` |
| Console state | 5 | `$0a9a-$0a9e` |
| Compiler pointer-value scratch | 2 | `$0a9f-$0aa0` |
| Greeting | 13 | `$0aa1-$0aad` |
| **Total file** | **687** | |
| **Loaded image** | **685** | **`$0801-$0aad`** |

Machine instructions total 547 bytes, excluding the BASIC launcher. Read-only
tables/text total 113 bytes. Writable frame/state/scratch total 13 bytes, already
included in the image. The emitted two-byte pointer-value scratch is not
referenced by this particular instruction sequence. Runtime code/table spans
are derived from labels: the map does not separately mark these spans.

## Memory footprint

| Resource | Bytes | Notes |
| --- | ---: | --- |
| Resident loaded image | 685 | Includes code, tables, text, and static variables |
| Additional zero-page scratch | 4 | `$fb-$fe`; shared pointer pairs |
| Screen cells | 1,000 | `$0400-$07e7`; existing C64 screen allocation |
| **Ordinary RAM image + scratch + screen cells** | **1,689** | No back screen or ring |
| Color RAM cells touched | 1,000 | `$d800-$dbe7`; separate four-bit color memory |
| **Combined addressed storage including color cells** | **2,689** | Color counted as byte addresses, not eight-bit RAM |

Budgeting full 1 KB screen/color blocks instead gives 1,713 ordinary-RAM bytes
and 2,737 addressed bytes including color. These totals exclude shared platform
memory: hardware stack `$0100-$01ff` and KERNAL/BASIC workspace. Generated code
uses hardware-stack pushes/return addresses; inherited IRQs still use system
code, workspace, and stack. No software stack, heap, REU, or module window is
reserved. The generated target program has no explicit KERNAL calls.

## Reference comparison

The gist reports 522-byte hand assembly and a 2,895-byte Adder PRG. This example
is 165 bytes larger than assembly (31.6%, 1.32x) and 2,208 bytes smaller than
Adder (76.3% smaller). These compare file sizes of different presentation
implementations, not performance or full behavior equivalence. Neither
reference was rebuilt or executed.

The gist's resident totals need reconciliation: its assembly names front screen
`$0400`, back screen `$2400`, and ring `$2800`, but its reported 2,586-byte total
equals 520 loaded bytes + 18 zero-page bytes + only two 1 KB blocks. Its source
also declares 19 distinct zero-page bytes (`$20-$28`, `$2c-$35`, including `bhi`)
versus the table's 18. A common accounting convention and reference rebuild are
needed before comparing total resident memory. ZeroPage figures above are
independently derived from its own artifacts.
