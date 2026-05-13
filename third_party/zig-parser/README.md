# Zig Parser Reference

This folder vendors the Zig `0.16.0` frontend/parser support sources needed as an authoritative syntax reference for Zig64.

Source: Zig `0.16.0` `lib/std/zig`, copied from the pinned local toolchain reference.

Included source:

- `std-zig/`, a full copy of Zig `0.16.0`'s `lib/std/zig` subtree.
- `LICENSE-ZIG`

Zig64 should parse with Zig's own parser first, then lower only the supported subset into `src/ast.zig`. Unsupported valid Zig syntax belongs in semantic/lowering diagnostics, not in an ad hoc syntax fork.

The active compiler currently calls `std.zig.Ast.parse` from the pinned host Zig toolchain. This vendored subtree exists so future work can adapt or inspect the same parser/AST implementation locally without guessing at supporting modules.
