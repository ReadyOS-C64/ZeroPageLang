# zig64c

`zig64c` is a small Zig-flavored cross-compiler for Commodore 64 / 6510 targets.

The current implementation is milestone M0 plumbing plus a first vertical slice.

## Quick Start

```sh
zig build test
zig build run -- --help
zig build run -- asm examples/border.zig64 -o build/border.asm
zig build run -- compile examples/border.zig64 -o build/border.prg
zig build emu-test
zig build e2e
```

The north-star spec is [zig64_microcompiler_agent_spec.md](zig64_microcompiler_agent_spec.md).

## Build Pipeline

`zig64c` is built by the host Zig compiler from `src/main.zig`. It does not build or link a fork of the Zig compiler.

For target programs, the current pipeline is:

1. Load `.zig64` source and local `.zig64` imports.
2. Preprocess Zig64-only inline assembler blocks, replacing them with Zig-valid placeholders.
3. Parse the rewritten source with the pinned host Zig parser through `std.zig.Ast.parse`.
4. Lower only the supported Zig64 subset into the project AST in `src/ast.zig`.
5. Reject valid Zig syntax that Zig64 does not support with explicit diagnostics.
6. Emit 64tass assembly from `src/codegen/tass64.zig`.
7. For `compile`, invoke 64tass to produce a C64 `.prg` plus generated assembly and labels.

Pinned local tooling lives outside this repo. Host tools resolve from explicit env vars first,
then a sibling `../zig64tooling` checkout, then `PATH`.

Useful overrides:

- `ZIG64C_ZIG=/path/to/zig`
- `ZIG64C_64TASS=/path/to/64tass`
- `ZIG64C_VICE_X64SC=/path/to/x64sc`
- `ZIG64C_VICE_TASKS=/path/to/ViceTasks.Binary.csproj`

`zig build emu-test` compiles selected fixtures to PRGs and executes them in a fast host 6510 runner. Its core suite is pure language coverage through `@import("test6502")`; C64 screen/KERNAL fixtures remain secondary smoke coverage.

VICE tests are optional. `zig build e2e` runs host and assembler-backed checks; VICE smoke runs are script-driven and environment-gated.

## Vendored Zig Parser Reference

`third_party/zig-parser/std-zig/` is a byte-for-byte vendor copy of Zig `0.16.0`'s `lib/std/zig` subtree from the pinned local toolchain reference.

This copy is present for reference and future adaptation. The active build currently uses the host Zig standard library parser via `std.zig.Ast.parse`; it does not compile files from `third_party/zig-parser/std-zig/`.

To verify the vendored copy against the local reference checkout:

```sh
diff -qr third_party/zig-parser/std-zig ../zig64tooling/reference/zig-0.16.0/lib/std/zig
```
