# Agent Guidelines

Use `zig64_microcompiler_agent_spec.md` as the north star for architecture, milestones, and constraints.

Operational rules:

- Work in the smallest testable increments.
- Add tests before or with every feature.
- Keep unsupported Zig64 syntax explicitly rejected.
- Treat Zig's own parser/AST as the authoritative syntax front door. Valid Zig syntax may still be rejected by Zig64 semantic/lowering when outside the supported subset.
- Vendor the Zig compiler/parser source files needed for reference or adaptation under `third_party/zig-parser/`, preserving license notes and pinning them to the toolchain release. Prefer copying coherent Zig subtrees, not isolated files with hidden dependencies.
- Keep VICE tests optional and environment-gated.
- Resolve host tools from explicit env vars, then `../zig64tooling`, then `PATH`.
- Record implementation notes and tradeoffs in `AgentWorking/`.
- Record language decisions in `docs/language.md`.
- Record ABI decisions in `docs/abi.md`.
- Record C64 memory reservations in `docs/memory-model.md`.
- After the core language and `c64` module functionality are mostly working, add unused helper/library pruning so PRGs only include runtime or module routines that are actually referenced. Keep the early implementation simple, such as a codegen usage pass that emits helpers on demand, then evolve toward finer symbol-level dead-code elimination if the runtime grows.

Pinned external references:

- Zig release: `0.16.0`
- 64tass release: `1.60.3243`
- VICE local executable: `/opt/homebrew/bin/x64sc`

Parser/lowering approach:

1. Parse source with `std.zig.Ast.parse` from the pinned host Zig first.
2. If Zig parser reports syntax errors, reject before any Zig64 lowering.
3. Lower only the supported Zig64 subset into the project AST in `src/ast.zig`.
4. Reject unsupported-but-valid Zig constructs with clear diagnostics rather than guessing.
5. Use `third_party/zig-parser/std-zig` as the local authoritative reference for Zig parser/AST support code.
