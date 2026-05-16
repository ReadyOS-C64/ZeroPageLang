# Next Feature Plan: Binary `.z64mod` Writer Skeleton

## Recommendation

The metadata-only module slice now proves `zag64_module`, scalar stack-export validation, dependency ids, section references, and an empty relocation table through `out.prg.z64mod.json`. The next memory/REU/heap/DLL roadmap slice should write the first binary `.z64mod` artifact, but still avoid runtime loading.

Keep this slice deliberately file-format oriented: jump-table-first layout, module header, code/rodata payload ranges, export table, dependency table, checksum placeholder or simple checksum, and relocation table shape. Do not add KERNAL disk IO, REU module cache allocation, RAM-window loading, relocation patching, registry state, or dynamic call stubs yet.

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

Compilation should continue to emit the JSON sidecar, and additionally emit a binary sidecar such as `out.prg.z64mod` when `zag64_module` is present. The binary should be a custom SEQ-like payload, not a PRG wrapper and not directly executable at its load address.

## Tests To Add

- Unit tests for module header fields, magic/version, page-aligned layout metadata, export table entries, dependency table entries, checksum/length fields, and empty relocation table encoding.
- Backend tests proving exported labels are represented in a stable jump-table-first order while internal labels remain private.
- CLI tests proving `.z64mod` is emitted only when `zag64_module` exists, and existing no-module PRG/ASM output remains unchanged.
- Compile-fail fixtures for any metadata shape that cannot be represented in the first binary writer.
- E2E demo `41` should remain runtime-static but assert JSON and binary sidecar generation outside VICE.
- Full VICE should remain a major-slice gate to prove ordinary generated PRGs still run, even though module loading is not executable yet.

## Boundaries

- No loader, REU cache, RAM window, relocation patching, KERNAL file loading, UCI path, runtime registry, or dynamic export calls.
- No aggregate exports, generic exports, module-local mutable persistence, or imported module metadata acceptance.
- No binary compatibility target with C64 OS; use it only as a design reference for page alignment, jump-table-first modules, and registry discipline.
