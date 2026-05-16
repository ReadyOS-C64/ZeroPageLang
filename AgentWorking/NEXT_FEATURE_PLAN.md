# Next Feature Plan: Module Export Ordinals And Relocation Discovery

## Recommendation

The binary `.z64mod` writer now proves an inspectable module file-format contract: deterministic header/tables, additive checksum, JSON-parity metadata, declared export order, and a jump-table-first payload. The next memory/REU/heap/DLL roadmap slice should make export ordinals and relocation-record discovery explicit, while still avoiding runtime loading.

Keep this slice analysis/file-format oriented. Do not add KERNAL disk IO, REU module cache allocation, RAM-window loading, relocation patching, registry state, or dynamic call stubs yet.

## Proposed Surface

Reuse the existing source contract:

```zig
pub const zag64_module = .{
    .id = "enemy_ai",
    .abi = 1,
    .flags = .{},
    .exports = .{ .tick = tick },
    .deps = .{ "math" },
};
```

Compilation should continue to emit `out.prg.z64mod.json` and `out.prg.z64mod` when `zag64_module` is present. Export records should grow a stable ordinal in declaration order. The binary jump table should remain in ordinal order, and JSON should include the same ordinal so tests and future loaders have one source of truth.

Relocation discovery should inspect emitted assembly/labels for module-local absolute references that would need patching once the module payload is loaded at a different RAM page. The first pass may emit relocation records into JSON and binary with metadata only; it should not apply them.

## Tests To Add

- Unit tests for ordinal assignment, JSON/binary ordinal parity, jump-table ordinal order, and stable export-table encoding.
- Backend tests for relocation-record discovery from module-local absolute references, including code-to-code and code-to-rodata references.
- Negative tests for relocation shapes that are not yet representable, with clear diagnostics rather than silently omitting records.
- CLI/script checks proving existing demo `41` still emits valid JSON and binary sidecars and that no-module demos still emit neither sidecar.
- Add a new small demo only if it exercises a concrete relocation/ordinal shape not covered by demo `41`; otherwise keep runtime behavior static and prove the new artifact fields in scripts.
- Full VICE should remain a major-slice gate to prove ordinary generated PRGs still run, even though module loading is not executable yet.

## Boundaries

- No loader, REU cache, RAM window, relocation patching, KERNAL file loading, UCI path, runtime registry, or dynamic export calls.
- No aggregate exports, generic exports, module-local mutable persistence, or imported module metadata acceptance.
- No binary compatibility target with C64 OS; use it only as a design reference for page alignment, jump-table-first modules, and registry discipline.
