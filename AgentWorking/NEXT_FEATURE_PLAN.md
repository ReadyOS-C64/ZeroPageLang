# Next Feature Plan: Dependency Disk Manifest And D64 Packaging

## Recommendation

Registry planning is now metadata-visible, but dependency rows are not loadable. The next DLL-roadmap slice should design a dependency disk manifest and D64 packaging contract before any multi-module runtime resolver or dynamic dependency calls.

Keep this metadata/tooling-oriented. The goal is to make dependency filenames, payload sidecars, and packaging order inspectable and testable, while executable APIs still reject non-empty dependency graphs.

## Proposed Surface

Extend module metadata or module loader metadata with explicit dependency file hints, for example:

```zig
pub const zag64_module = .{
    .id = "enemy_ai",
    .abi = 1,
    .flags = .{},
    .exports = .{ .tick = tick },
    .deps = .{ "math_core", "pathing" },
};

pub const zag64_options = .{
    .modules = .{
        .load_window = .{ .addr = 0xc000, .size = 0x0800 },
        .reu_cache = .{ .addr = 0x030000, .size = 0x010000 },
        .registry = .{ .capacity = 3 },
        .dependency_files = .{
            .math_core = "mathcore",
            .pathing = "pathing",
        },
    },
};
```

The exact shape can change, but the invariant should hold: dependency ids stay ABI-visible, filenames are compile-time C64 filename strings, and generated manifests preserve registry/dependency ordinal order.

## Tests To Add

- Parser/unit tests for dependency-file metadata, id matching, filename validation, duplicate filename fields, and source-order preservation.
- Sidecar tests for JSON and binary manifest records matching dependency ordinals and registry rows.
- Script assertions that generated D64 manifests include current module plus dependency file names without attempting to load dependencies.
- Compile-fail fixtures for missing dependency file entries, unknown dependency ids, invalid filenames, duplicate fields, and executable APIs with non-empty deps still rejected.
- E2E/VICE demo that performs ordinary visible runtime work and validates manifest/D64 artifacts outside VICE.
- Full major-gate VICE regression through the established 16 MB REU harness.

## Boundaries

- No dependency runtime loading.
- No dependency dynamic calls.
- No multi-module runtime registry rows on target.
- No dependency refcount ownership.
- No UCI/Ultimate direct loading.
- No banking or ROM-under-RAM execution.
- No persistent mutable module state.

## Documentation

Update `docs/language.md`, `docs/abi.md`, `docs/memory-model.md`, `docs/reu-overlays.md`, `docs/testing.md`, `AgentWorking/REU_HEAP_MODULE_ROADMAP.md`, and `AgentWorking/LEARNINGS.md`. Keep the lesson explicit: dependency files should be packaged and observable before a resolver owns loading or callability.
