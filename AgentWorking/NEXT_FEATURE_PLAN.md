# Next Feature Plan: Persistent Mutable Module State Snapshots

## Recommendation

The state-snapshot metadata contract now gives module sidecars a validated byte-range plan and REU snapshot slot. The next slice should make that plan executable for the current module: save declared ranges on unload and restore them after a later load/reactivation.

The guiding rule should stay conservative: unloading clears callability, but bytes in the load window and REU cache may remain stale. A snapshot slice should make any preserved mutable state explicit instead of pretending unload erases or owns all module memory.

## Scope

- Use existing `.modules.state.current.mode = .persist_in_reu` metadata.
- Keep code and rodata immutable in the module payload contract.
- Add runtime helpers for copying declared mutable ranges between the active load window and the reserved REU snapshot slot.
- Save before current-module unload clears row `0` callability, and restore after current-module load/loadFromDisk/reactivation patches the window.
- Preserve the current ordinal dispatch and typed binding lowering unchanged.
- Keep dependency rows, active-row ownership, and `isLoaded` behavior as the authority for callability.

## Tests To Add

- Unit tests for snapshot runtime helper emission, on-demand REU copy helpers, and static/no-state assembly identity.
- Host EMU fixtures proving unload leaves stale bytes non-callable and snapshot restore brings only declared mutable state back.
- Compile-fail fixtures for overlapping snapshot ranges, code/rodata snapshot attempts, missing module loader metadata, and stack-function misuse.
- A visible small demo and VICE plan for current-module save/restore.

## Boundaries

- No runtime reflection.
- No ordinary dotted-call autoload.
- No dependency graph resolver or transitive loader.
- No UCI/Ultimate direct loading.
- No banking or multi-window execution.
