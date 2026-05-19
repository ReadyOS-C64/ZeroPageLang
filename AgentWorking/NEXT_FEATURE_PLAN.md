# Next Feature Plan: Persistent Mutable Module State Snapshots

## Recommendation

Typed module bindings now cover dependency calls, dependency lifecycle, and current-module row `0` parity without changing the DLL ABI. The next roadmap slice should move back below syntax and tackle persistent mutable-state snapshotting for loaded modules.

The guiding rule should stay conservative: unloading clears callability, but bytes in the load window and REU cache may remain stale. A snapshot slice should make any preserved mutable state explicit instead of pretending unload erases or owns all module memory.

## Scope

- Define metadata for module-owned mutable state ranges that may be snapshotted.
- Keep code and rodata immutable in the module payload contract.
- Add a host-side and sidecar-visible plan for copying mutable state between the active load window and a reserved REU/cache area.
- Preserve the current ordinal dispatch and typed binding lowering unchanged.
- Keep dependency rows, active-row ownership, and `isLoaded` behavior as the authority for callability.

## Tests To Add

- Unit tests for snapshot metadata validation, range ownership, and sidecar records.
- Host EMU fixtures proving unload leaves stale bytes non-callable and snapshot restore brings only declared mutable state back.
- Compile-fail fixtures for overlapping snapshot ranges, code/rodata snapshot attempts, missing module loader metadata, and stack-function misuse.
- A visible small demo and VICE plan once the runtime behavior is executable.

## Boundaries

- No runtime reflection.
- No ordinary dotted-call autoload.
- No dependency graph resolver or transitive loader.
- No UCI/Ultimate direct loading.
- No banking or multi-window execution.
