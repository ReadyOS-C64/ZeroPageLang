# Next Feature Plan: Dynamic Module Metadata Skeleton

## Recommendation

Far heap byte handles, typed far struct views, whole-view materialization, and range materialization now give Zag64 the REU data lane needed before executable overlays. The next memory/REU/heap/DLL roadmap slice should start the dynamic-module lane carefully with a metadata-only `.z64mod` skeleton. Do not load or relocate executable module code yet.

This slice should prove the format contract, compiler-emitted tables, diagnostics, section ownership, and tests before any KERNAL disk loading or REU-backed module cache is involved.

## Proposed Surface

Keep source syntax Zig-shaped and boring:

```zig
pub const zag64_module = .{
    .id = "enemy_ai",
    .abi = 1,
    .exports = .{ .tick = tick },
    .deps = .{ "math" },
};

fn tick(state: u8) u8 {
    return state + 1;
}
```

Initial compiler output should be an inspectable module metadata artifact only, likely `out.z64mod.json` or a sidecar section in the normal map output. The exact binary `.z64mod` payload, loader, REU cache, relocation patcher, registry, and runtime call ABI remain future slices.

## Tests To Add

- Unit/parser tests for valid `zag64_module` metadata: id, ABI version, flags, export names, and dependency list.
- Compile-fail fixtures for duplicate module metadata, nonliteral ids/deps, unknown export symbols, exported aggregate/unsupported signatures, duplicate export names, invalid ABI versions, and invalid dependency names.
- Backend/map tests proving generated metadata records code/data/rodata owners, exported function labels, future relocation candidates, and dependency names without changing static program output.
- CLI tests proving normal PRG builds remain unchanged when no module metadata exists, and module metadata is emitted only when requested or declared.
- Host/e2e smoke can remain metadata-only for this slice: compile a tiny module-marked program and assert the sidecar metadata content, not runtime loading.
- VICE coverage is not required until a generated PRG actually exercises loader/runtime behavior, but the slice should keep the full existing VICE suite green.

## Boundaries

- Do not add dynamic loading, `.z64mod` binary serialization, relocation patching, REU module cache allocation, KERNAL file loading, UCI direct loading, or runtime registry mutation yet.
- Do not allow module exports to use aggregate stack frames, far handles, near views, heap-owned opaque values, or private static frame assumptions until the module ABI rules are explicit.
- Keep jump-table-first layout and relocation-table design documented, but emit metadata before executable overlay bytes.
- Keep existing static programs and far-storage demos behaviorally unchanged.
