# Next Feature Plan: Typed Current-Module Binding Parity

## Recommendation

Dependency typed bindings now cover both method dispatch and lifecycle methods over the existing row/ordinal runtime. The next slice should bring the current module to parity so source can use the same interface style for row `0`:

```zig
const EnemyRuntime = z64.module.import(.enemy_runtime, .{
    .border = fn (u8) u8,
});

if (EnemyRuntime.load()) {
    if (EnemyRuntime.border(5)) |color| {
        _ = color;
    }
}
```

The binding must remain source sugar. Current-module lifecycle methods should lower to `z64.module.load`, `loadFromDisk`, `isLoaded`, and `unload`; current-module methods should lower to the existing checked nullable row-`0` jump-table dispatch. Runtime still manages only row `0`, active-row ownership, optional disk loading under policy, and ordinal dispatch.

## Scope

- Permit `z64.module.import(.current_module_id, .{ ... })` when the tag matches `zag64_module.id`.
- Validate declared methods against the current module's own export table and scalar stack signatures.
- Lower `Binding.load()`, `Binding.loadFromDisk("file")`, `Binding.isLoaded()`, and `Binding.unload()` to the current-module APIs.
- Lower `Binding.exportName(args)` to current-module checked nullable dispatch.
- Preserve `.manual`, `.preload`, and `.on_demand` behavior; typed calls should reuse the same low-level paths.

## Tests To Add

- Backend/CLI tests for current binding lifecycle and dispatch lowering.
- Host EMU fixtures covering embedded load, disk load, preload/on-demand parity, unload/reload, and null behavior.
- Compile-fail fixtures for bindings without `zag64_module`, wrong current ids, unknown exports, unsupported signatures, stack-function use, and current-only disk filename misuse.
- Small demo `64_module_typed_current_binding.zag64`, host smoke, section-marker checks, e2e wiring, and VICE plan/assertions.
- Run the full non-VM gate after the slice and then the deferred full VICE gate for all three binding slices.

## Boundaries

- No target-side reflection.
- No dependency graph resolver or transitive loading.
- No UCI/Ultimate direct loading.
- No banking or multi-window execution.
- No persistent mutable module snapshots.
