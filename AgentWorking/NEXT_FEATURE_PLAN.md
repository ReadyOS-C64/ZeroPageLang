# Next Feature Plan: Multi-Module Runtime Registry And Disk Manifest Design

## Recommendation

The host EMU and VICE harnesses now prove the current-module disk loader path end to end: KERNAL-style file loading into staging RAM, REU-cache transfer, load-window relocation, registry state, unload/reload, preload, on-demand call loading, and host fixtures that mount separately compiled ABI-compatible module payloads. The next DLL-roadmap slice should move from one current-module record to the first explicit multi-module runtime design.

Keep this mostly metadata/tooling plus minimal runtime shape. The goal is to define how dependency module filenames, registry rows, REU cache slices, and disk payloads are described and packaged before allowing dynamic dependency calls.

## Proposed Surface

Extend module loader metadata with dependency file hints tied to existing dependency ids:

```zig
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

The exact field shape can change, but dependency ids must remain ABI-visible, filenames must be compile-time C64 filename strings, and generated manifests should preserve registry/dependency ordinal order.

## Tests To Add

- Parser/unit tests for dependency-file metadata, id matching, filename validation, duplicate filename fields, and source-order preservation.
- Sidecar tests for JSON and binary manifest records matching dependency ordinals and registry rows.
- Host EMU harness tests mounting multiple virtual module payload files by filename without making dependency APIs callable yet.
- Script assertions that generated D64 manifests include current module plus dependency filenames in deterministic order.
- Compile-fail fixtures for missing dependency file entries, unknown dependency ids, invalid filenames, duplicate fields, too-small registry capacity, and executable APIs with non-empty deps still rejected.
- E2E/VICE demo that performs ordinary visible runtime work and validates manifest/D64 artifacts outside VICE.
- Full major-gate VICE regression through the established 16 MB REU harness.

## Boundaries

- No dependency runtime loading yet.
- No dependency dynamic calls.
- No dependency refcount ownership.
- No UCI/Ultimate direct loading.
- No banking or ROM-under-RAM execution.
- No persistent mutable module state.

## Documentation

Update `docs/language.md`, `docs/abi.md`, `docs/memory-model.md`, `docs/reu-overlays.md`, `docs/testing.md`, `AgentWorking/REU_HEAP_MODULE_ROADMAP.md`, and `AgentWorking/LEARNINGS.md`. Keep the lesson explicit: dependency files and registry rows should be packaged and observable before a resolver owns loading or callability.
