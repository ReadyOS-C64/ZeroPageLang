# zig64c

`zig64c` is a small Zig-flavored cross-compiler for Commodore 64 / 6510 targets.

The current implementation is milestone M0 plumbing plus a first vertical slice:

- `zig build test`
- `zig build run -- --help`
- `zig build run -- asm examples/border.zig64 -o build/border.asm`
- `zig build run -- compile examples/border.zig64 -o build/border.prg`

The north-star spec is [zig64_microcompiler_agent_spec.md](zig64_microcompiler_agent_spec.md).

Pinned local tooling lives outside this repo. Host tools resolve from explicit env vars first,
then a sibling `../zig64tooling` checkout, then `PATH`.
