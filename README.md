# Zag64

A Zig-inspired microcompiler for Commodore 64 / 6502.

`zag64c` compiles a deliberately small, Zig-shaped language into 64tass assembly and C64 `.prg` files. Source files use `.zag64` by convention; `.z64` is accepted as a shorter alternate extension.

Zag64 is not Zig, not a Zig compiler fork, and not a C64 port of Zig's standard library. It borrows the parts of Zig that are useful on a tiny machine: explicit integer widths, clear control flow, enums, flattened structs, fixed arrays, local modules, direct memory-mapped IO, and syntax that stays close to real Zig wherever the 6502 can support it honestly.

## Quick Start

```sh
zig build test
zig build run -- --help
zig build run -- asm examples/border.zag64 -o build/border.asm
zig build run -- compile examples/border.zag64 -o build/border.prg
zig build emu-test
zig build e2e
zig build size-report
```

The north-star spec is [zag64_microcompiler_agent_spec.md](zag64_microcompiler_agent_spec.md).

## Setup, Build, And Run

Zag64 is developed with the pinned Zig toolchain and C64 tools described below. Put Zig `0.16.0` on `PATH` or invoke it by absolute path. The local default is a sibling `../zig64tooling` directory, but that is just this checkout's current convention. If your tools live elsewhere, set the explicit environment variables and adjust paths as needed.

```sh
export ZAG64C_ZIG=/path/to/zig
export ZAG64C_64TASS=/path/to/64tass
export ZAG64C_VICE_X64SC=/path/to/x64sc
```

Check what the compiler can see:

```sh
zig build run -- tools
```

Build the compiler:

```sh
zig build
# or, if Zig is not on PATH:
/path/to/zig build
```

Run the compiler through Zig's build runner while developing:

```sh
zig build run -- --help
zig build run -- asm examples/border.zag64 -o build/border.asm
zig build run -- compile examples/border.zag64 -o build/border.prg
```

Run the installed binary directly after `zig build`:

```sh
./zig-out/bin/zag64c --help
./zig-out/bin/zag64c asm examples/border.zag64 -o build/border.asm
./zig-out/bin/zag64c compile examples/border.zag64 -o build/border.prg
./zig-out/bin/zag64c explain tools
```

`compile` writes the generated assembly next to the requested PRG as `out.prg.asm` and writes VICE labels as `out.prg.labels`.

Run test layers:

```sh
zig build test
zig build asm-test
zig build e2e
zig build emu-test
```

`asm-test` and `e2e` compile the small examples through 64tass. `emu-test` also builds and links the vendored Peddle emulator into the host-side test runner. For the small-demo script directly:

```sh
scripts/verify_small_demos.sh
scripts/verify_small_demos.sh --skip-build
```

Optional VICE automation is deliberately local/environment-gated. It needs `x64sc` and the separate VICE task harness path; the exact harness path may need to be changed for your machine.

```sh
export ZAG64C_VICE_TASKS=/path/to/ViceTasks.Binary.csproj
scripts/verify_small_demos.sh --vice
scripts/verify_sampleapps.sh --vice
./zig-out/bin/zag64c run-vice build/border.prg -o build/border.vice.yaml
```

To run a generated PRG manually in VICE, launch the C64 emulator with the PRG path, for example:

```sh
x64sc build/border.prg
```

## Philosophy

Zag64 aims for small, inspectable programs rather than broad language compatibility. The compiler should make C64 costs visible: byte and word widths matter, storage is mostly static, helpers are emitted only when used, and APIs that map to fixed C64 addressing or KERNAL conventions stay narrow on purpose.

The source language is Zig-inspired because Zig's syntax is already good at saying low-level things directly. Zag64 still lets the target reality win. Valid Zig syntax first goes through Zig's own parser, but Zag64 lowering may reject it when the feature has no defined subset semantics or no responsible 6502 lowering yet.

The main intentional syntax-boundary exception is inline assembly. A Zag64 preparser extracts `asm { ... }` blocks before Zig parser validation, replaces them with Zig-valid placeholders, and then validates the original block as 64tass-style 6502/6510 assembly. That gives programs a Zig-shaped outer language without pretending 6502 mnemonics are Zig syntax.

## Language Reality

The supported subset currently includes:

- `export fn main() void`, ordinary functions, scalar params, scalar returns, and local module imports.
- `bool`, `u8`, `i8`, `u16`, `i16`, and `usize` scalar storage.
- `var`, immutable local `const`, and limited inferred scalar locals.
- Fixed scalar/enum arrays, fixed arrays of supported structs, `enum(u8)`, flattened nested structs, exact-type struct copies/params/returns, and nonvolatile `*Struct` in-place field mutation.
- Scalar, enum, many-item, and volatile pointer forms for the supported storage model, including typed `@ptrFromInt`, `@intFromPtr`, and limited exact-pointer `@as`.
- Narrow layout comptime through `@sizeOf`, `@alignOf`, `@offsetOf`, and literal/layout arithmetic in array lengths.
- Module-scope string constants, compile-time string concat, fixed-capacity mutable strings, and inline-asm string operands.
- `if`/`else if`/`else`, `while`, fixed-array/range `for`, scalar `switch`, `break`, `continue`, scalar `if`/`switch` expressions, limited scalar block expressions, and scalar discard statements.
- Byte/word arithmetic, unsigned multiplication, unsigned bitwise and shifts, scalar comparisons, short-circuit `and`/`or`, and `!`.
- The built-in `c64` micro-library for border color, screen output, console printing, KERNAL string calls, keyboard PETSCII input, simple string buffers, and timing waits.
- Test-only `@import("test6502")` hooks for host-emulated PRG assertions.

Unsupported Zig constructs are rejected explicitly instead of guessed at. Examples include full `std`, generic functions, `defer`, slices, heap allocation, by-value arrays, arrays of strings/unions/nested arrays, pointer casts/arithmetic/comparison, volatile or many-item struct pointers, raw integer-to-struct pointers, `u32`, division/remainder, signed ordered/bitwise/multiply semantics, full comptime/reflection, and Zig's full inline assembly model.

## Build Chain

`zag64c` itself is built by the host Zig compiler from `src/main.zig`. It does not build or link a fork of the Zig compiler.

For target programs, the pipeline is:

1. Load `.zag64` or `.z64` source and local imports.
2. Extract Zag64 inline `asm { ... }` blocks and insert Zig-valid placeholders.
3. Parse the rewritten source with the pinned host Zig parser through `std.zig.Ast.parse`.
4. Lower only the supported Zag64 subset into the project AST in `src/ast.zig`.
5. Reject valid Zig syntax outside the Zag64 subset with focused diagnostics.
6. Emit 64tass assembly through the `src/codegen/tass64.zig` facade and backend modules under `src/codegen/tass64/`.
7. For `compile`, invoke 64tass to produce a C64 `.prg`, generated assembly, and labels.
8. Run the default-on conservative assembly finalizer for helper pruning, aggregate-copy compaction, and local peepholes.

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
- `scripts/verify_sampleapps.sh --vice` drives app-scale VICE UI flows, currently including the playable TicZagToe sample.
- `zig build size-report` compiles the PRG-producing suites and writes untracked size reports under `build/size-report/`.

VICE integration is optional and environment-gated. The repo can generate VICE task plans and scripts for smoke automation, but the external VICE automation framework path is local to the developer environment and should be supplied through `ZAG64C_VICE_TASKS` when it differs.

## Third-Party Dependencies And Libraries

Zag64 currently has no package dependencies listed in `build.zig.zon`; the dependency surface is the host tools plus the vendored source trees under `third_party/`.

- [Zig](https://ziglang.org/) `0.16.0`: builds `zag64c`, runs Zig unit tests, and provides the active syntax front door through `std.zig.Ast.parse`. The compiler intentionally parses with Zig first, then rejects unsupported-but-valid Zig during Zag64 lowering.
- [Zig source repository](https://github.com/ziglang/zig): the pinned `lib/std/zig` parser/AST subtree is vendored under `third_party/zig-parser/std-zig/` as a local reference copy. It is not compiled into the normal build today.
- [64tass](https://sourceforge.net/projects/tass64/) `1.60.3243`: assembles generated 6502/6510 code into C64 `.prg` files and emits VICE label files during `zag64c compile`.
- [Peddle](https://github.com/dirkwhoffmann/Peddle) at commit `c23e34a7e6516b284750b8c7caaa8c41948a407a`: vendored under `third_party/peddle/` and linked only into `zig build emu-test` for fast host-side 6502/6510 PRG execution.
- [VICE](https://vice-emu.sourceforge.io/): optional C64 emulator integration. `x64sc` is used for manual PRG runs and for environment-gated smoke automation when `ZAG64C_VICE_X64SC` and the local VICE task harness are available.
- [.NET SDK](https://dotnet.microsoft.com/) and the local VICE task harness: optional only for `scripts/verify_small_demos.sh --vice`. The harness path is local to the developer environment, so set `ZAG64C_VICE_TASKS` when it differs.
- [Bash](https://www.gnu.org/software/bash/): used by `scripts/verify_small_demos.sh` for small-demo verification.
- A host C++20 toolchain and standard library: used by Zig's build runner when compiling the Peddle-backed `emu-test` runner.

Tool resolution order is explicit environment variables, then `../zig64tooling`, then `PATH`. The `../zig64tooling` layout is intentionally preserved as local tooling convention, but it is not required if the env vars point at equivalent tools.

## Vendored Zig Parser Reference

`third_party/zig-parser/std-zig/` is a byte-for-byte vendor copy of Zig `0.16.0`'s `lib/std/zig` subtree from the pinned local toolchain reference.

This copy is present for reference and future adaptation. The active build currently uses the host Zig standard library parser via `std.zig.Ast.parse`; it does not compile files from `third_party/zig-parser/std-zig/`.

To verify the vendored copy against the local reference checkout:

```sh
diff -qr third_party/zig-parser/std-zig ../zig64tooling/reference/zig-0.16.0/lib/std/zig
```
