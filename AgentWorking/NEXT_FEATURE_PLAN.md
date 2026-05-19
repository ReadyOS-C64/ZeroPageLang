# Next Feature Plan: Typed Module Bindings

## Recommendation

Dependency lifecycle is now explicit enough to start the ergonomic layer the DLL roadmap has been aiming at: typed module bindings over the existing ordinal dispatch machinery.

Keep the current `z64.module.call("dep", "export", .{...})` API as the low-level diagnostic surface, but add a source-level binding form that makes dependency calls look like a known interface instead of runtime reflection:

```zig
const MathCore = z64.module.import(.math_core, .{
    .add = fn (u8) u8,
    .isEven = fn (u8) bool,
    .wide = fn (u16) u16,
});

if (MathCore.load()) {
    if (MathCore.add(value)) |score| {
        c64.vic.border = score;
    }
}
```

The binding must lower to the same facts already proven by dependency sidecars: module row, export ordinal, scalar signature, frame offsets, optional return shape, payload length, and relocation patch records. Runtime should still perform only loaded/active checks, optional activation from REU into the shared load window, and `JSR load_window + ordinal * 3`. Do not add target-side module-name lookup, method-name lookup, signature reflection, JSON/binary parsing, or metadata tables.

## Scope

- Parse/lower `z64.module.import(.module_id, .{ ... })` as a compile-time binding declaration.
- Require the module tag to match either the current module id or a declared dependency id.
- Require every declared method to match a sidecar export by name, ordinal, scalar stack signature, and return type.
- Lower `Binding.load()`, `Binding.isLoaded()`, `Binding.unload()`, and dependency `Binding.loadDependency()`/`Binding.unloadDependency()` equivalents to the existing lifecycle helpers where the naming is unambiguous.
- Lower `Binding.exportName(args)` to the existing checked nullable ordinal dispatch.
- Preserve `z64.module.call` behavior and tests as the underlying primitive.

## Tests To Add

- Backend/CLI tests proving typed bindings lower to known ordinal jump-table dispatch with no runtime name lookup.
- Sidecar validation failures for unknown methods, signature mismatches, unsupported returns, unknown module tags, and missing dependency sidecars.
- Host EMU fixtures covering typed dependency calls for `u8`, `bool`, and `u16`, including load, unload, null after unload, reload, and active-row switching.
- Compile-fail fixtures for non-comptime module tags, runtime method names, unsupported aggregate/opaque signatures, stack-function use, and dependency bindings without registry/manifest/load-window metadata.
- E2E/VICE demo with typed dependency binding syntax, mounted dependency payloads, visible proof text, border `5`, load-window jump-table byte, and dependency row byte assertions.
- Section-marker/sidecar checks showing helper emission remains on demand and static/no-module output remains unchanged.

## Boundaries

- No runtime reflection.
- No dependency graph resolver or transitive loading.
- No UCI/Ultimate direct loading.
- No banking or multi-window execution.
- No persistent mutable module snapshots.
- No target-side string tables for module or export names.

## Documentation

Update `docs/language.md`, `docs/abi.md`, `docs/memory-model.md`, `docs/reu-overlays.md`, `docs/testing.md`, `AgentWorking/REU_HEAP_MODULE_ROADMAP.md`, and `AgentWorking/LEARNINGS.md`. Keep the core promise explicit: typed bindings are source ergonomics over compile-time-known ordinals and signatures, not a reflective DLL runtime.
