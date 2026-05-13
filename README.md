# Zag64

A Zig-inspired microcompiler for Commodore 64 / 6502.

`zag64c` compiles a deliberately small, Zig-shaped language into 64tass assembly and C64 `.prg` files. Source files use `.zag64` by convention; `.z64` is accepted as a shorter alternate extension.

Zag64 is not Zig, not a Zig compiler fork, and not a C64 port of Zig's standard library. It borrows the parts of Zig that are useful on a tiny machine: explicit integer widths, clear control flow, simple structs, fixed arrays, local modules, direct memory-mapped IO, and syntax that stays close to real Zig wherever the 6502 can support it honestly.

## Quick Start

```sh
zig build test
zig build run -- --help
zig build run -- asm examples/border.zag64 -o build/border.asm
zig build run -- compile examples/border.zag64 -o build/border.prg
zig build emu-test
zig build e2e
```

The north-star spec is [zag64_microcompiler_agent_spec.md](zag64_microcompiler_agent_spec.md).

## Philosophy

Zag64 aims for small, inspectable programs rather than broad language compatibility. The compiler should make C64 costs visible: byte and word widths matter, storage is mostly static, helpers are emitted only when used, and APIs that map to fixed C64 addressing or KERNAL conventions stay narrow on purpose.

The source language is Zig-inspired because Zig's syntax is already good at saying low-level things directly. Zag64 still lets the target reality win. Valid Zig syntax first goes through Zig's own parser, but Zag64 lowering may reject it when the feature has no defined subset semantics or no responsible 6502 lowering yet.

The main intentional syntax-boundary exception is inline assembly. A Zag64 preparser extracts `asm { ... }` blocks before Zig parser validation, replaces them with Zig-valid placeholders, and then validates the original block as 64tass-style 6502/6510 assembly. That gives programs a Zig-shaped outer language without pretending 6502 mnemonics are Zig syntax.

## Language Reality

The supported subset currently includes:

- `export fn main() void`, ordinary functions, scalar params, scalar returns, and local module imports.
- `bool`, `u8`, `i8`, `u16`, `i16`, and `usize` scalar storage.
- `var` and immutable local `const` for scalar expressions.
- Fixed scalar arrays, simple struct-like records, string constants, and fixed-capacity mutable strings.
- `if`/`else if`/`else`, `while`, `break`, `continue`, scalar `if` expressions, and limited scalar block expressions.
- Byte/word arithmetic, unsigned bitwise and shifts, scalar comparisons, `and`, `or`, and `!`.
- The built-in `c64` micro-library for border color, screen output, console printing, KERNAL string calls, keyboard PETSCII input, simple string buffers, and timing waits.
- Test-only `@import("test6502")` hooks for host-emulated PRG assertions.

Unsupported Zig constructs are rejected explicitly instead of guessed at. Examples include full `std`, generic functions, `for`, `switch`, `defer`, slices, heap allocation, by-value arrays, most pointer forms, wider integer math, and Zig's full inline assembly model.

## Build Chain

`zag64c` itself is built by the host Zig compiler from `src/main.zig`. It does not build or link a fork of the Zig compiler.

For target programs, the pipeline is:

1. Load `.zag64` or `.z64` source and local imports.
2. Extract Zag64 inline `asm { ... }` blocks and insert Zig-valid placeholders.
3. Parse the rewritten source with the pinned host Zig parser through `std.zig.Ast.parse`.
4. Lower only the supported Zag64 subset into the project AST in `src/ast.zig`.
5. Reject valid Zig syntax outside the Zag64 subset with focused diagnostics.
6. Emit 64tass assembly from `src/codegen/tass64.zig`.
7. For `compile`, invoke 64tass to produce a C64 `.prg`, generated assembly, and labels.

Pinned local tooling lives outside this repo. Host tools resolve from explicit env vars first, then the unchanged sibling `../zig64tooling` checkout, then `PATH`.

Useful overrides:

- `ZAG64C_ZIG=/path/to/zig`
- `ZAG64C_64TASS=/path/to/64tass`
- `ZAG64C_VICE_X64SC=/path/to/x64sc`
- `ZAG64C_VICE_TASKS=/path/to/ViceTasks.Binary.csproj`

## Tests

The fast suite is layered so language work can move without launching a full emulator every time.

- `zig build test` runs Zig unit tests for diagnostics, parsing/lowering, generated assembly features, source loading, tooling lookup, and PRG helpers.
- `zig build e2e` and `zig build asm-test` compile the small demos through `zag64c` and 64tass.
- `zig build emu-test` compiles language fixtures and smoke programs to PRGs, then runs them in a Peddle-backed host 6502/6510 runner.
- Pure language fixtures live under `tests/fixtures/emu/lang/` and use `@import("test6502")` assertions so they stay independent from C64 screen and KERNAL IO.
- C64-facing smoke fixtures cover screen RAM, border color, KERNAL output, keyboard input, and timing behavior.

VICE integration is optional and environment-gated. The repo can generate VICE task plans and scripts for smoke automation, but the external VICE automation framework those plans target has not been released yet.

## Vendored Zig Parser Reference

`third_party/zig-parser/std-zig/` is a byte-for-byte vendor copy of Zig `0.16.0`'s `lib/std/zig` subtree from the pinned local toolchain reference.

This copy is present for reference and future adaptation. The active build currently uses the host Zig standard library parser via `std.zig.Ast.parse`; it does not compile files from `third_party/zig-parser/std-zig/`.

To verify the vendored copy against the local reference checkout:

```sh
diff -qr third_party/zig-parser/std-zig ../zig64tooling/reference/zig-0.16.0/lib/std/zig
```
