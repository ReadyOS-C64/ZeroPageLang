# Zig Parser Reference

This folder vendors Zig `0.16.0` frontend/parser support sources as an authoritative syntax reference for Zig64.

Source: Zig `0.16.0` `lib/std/zig`, copied from the pinned local toolchain reference at:

```text
../zig64tooling/reference/zig-0.16.0/lib/std/zig
```

Included source:

- `std-zig/`, a byte-for-byte copy of Zig `0.16.0`'s `lib/std/zig` subtree.
- `LICENSE-ZIG`

Verify the vendored subtree with:

```sh
diff -qr third_party/zig-parser/std-zig ../zig64tooling/reference/zig-0.16.0/lib/std/zig
```

Zig64 should parse with Zig's own parser first, then lower only the supported subset into `src/ast.zig`. Unsupported valid Zig syntax belongs in semantic/lowering diagnostics, not in an ad hoc syntax fork.

The active compiler currently calls `std.zig.Ast.parse` from the pinned host Zig toolchain. The normal `zig build` path does not compile or link this vendored subtree. This copy exists so future work can adapt or inspect the same parser/AST implementation locally without guessing at supporting modules.

Current target build flow:

1. Zig64 source is loaded.
2. Zig64-only inline assembler blocks are extracted and replaced with Zig-valid placeholders.
3. The rewritten source is parsed by host Zig's `std.zig.Ast.parse`.
4. Zig64 lowering accepts the supported subset and rejects unsupported-but-valid Zig constructs.
5. Codegen emits 64tass assembly.
6. 64tass produces the final C64 `.prg`.
