# Next Feature Plan: Typed Dependency Lifecycle Bindings

## Recommendation

Typed dependency method calls now prove that `z64.module.import(.dep_id, .{ ... })` can stay pure source ergonomics over compile-time sidecars and known jump-table ordinals. The next slice should add lifecycle methods to the same dependency binding so users can write the natural interface shape without changing the target ABI:

```zig
const MathCore = z64.module.import(.math_core, .{
    .add = fn (u8) u8,
    .is_five = fn (u8) bool,
});

if (!MathCore.isLoaded()) {
    _ = MathCore.load();
}
if (MathCore.add(value)) |score| {
    MathCore.unload();
    _ = score;
}
```

`load`, `isLoaded`, and `unload` should lower to the existing `loadDependency`, dependency-row `isLoaded`, and `unloadDependency` helpers. Method calls should keep lowering to the existing checked nullable ordinal dispatch. Runtime still does no name lookup, signature lookup, reflection, sidecar parsing, dependency graph traversal, or implicit dotted-call autoload.

## Scope

- Parse/lower `Binding.load()`, `Binding.isLoaded()`, and `Binding.unload()` for dependency bindings.
- Preserve return shapes: `load() bool`, `isLoaded() bool`, `unload() void`, and method calls returning nullable scalar values.
- Reuse existing dependency manifest filename, registry row, REU cache slot, active-row, and unload helpers.
- Keep module-scope `const` binding declarations only.
- Keep low-level `z64.module.loadDependency`, `isLoaded`, `unloadDependency`, and `call` fully supported and tested.

## Tests To Add

- Backend/CLI tests proving lifecycle methods lower to the existing helper labels and do not emit runtime strings or reflection tables.
- Host EMU fixture proving load, typed call, unload, null after unload, reload, and active-row switching with two dependency bindings.
- Compile-fail fixtures for lifecycle use with unknown dependency ids, missing registry/manifest/staging metadata, missing sidecars where methods are declared, and stack-function use.
- Small demo `63_module_typed_dependency_lifecycle.zag64` with mounted dependency payloads, VICE plan wiring, section-marker checks, and host smoke coverage.
- Non-VM gates after the slice; defer full VICE until the third binding slice unless specifically debugging a VICE-only failure.

## Boundaries

- No current-module typed binding yet.
- No target-side reflection or metadata parsing.
- No dependency resolver or transitive loading.
- No UCI/Ultimate direct loading.
- No banking or multi-window execution.
- No persistent mutable module snapshots.
