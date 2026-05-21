# Next Feature Plan: KERNAL Banking Or Window Placement

## Recommendation

Current, dependency, graph-node, and typed binding paths can now use explicit `.ram_under_basic` windows in `$a000-$bfff`. The next slice should avoid more binding syntax and choose between the next banking/memory-placement layers.

## Preferred Next Slice

Prefer a design slice before executable code for one of these:

- KERNAL-under-RAM / high-ROM windows, including interrupt and KERNAL-call safety rules.
- Compiler window-placement heuristics, where source asks for capacity/classes and Zag64 assigns rows to explicit visible or BASIC-bank windows.
- A compact size/performance audit of the current module loader helpers, now that banking wrappers and multi-window activation have landed.

## Tests To Preserve

- Dependency and graph-node calls remain compile-time sidecar-known, never runtime reflection.
- Assigned windows use per-window active-row bytes and `assigned_window.addr + ordinal * 3` dispatch, even when the assigned window is RAM under BASIC.
- `$0001` is restored after every success/failure path, with return `A`/`X` preserved across bank restoration.
- Typed bindings emit no target-side binding names, method names, signature tables, or window names.
- Persistent state saves/restores only for the row active in the window being overwritten.
- Host EMU and VICE continue proving REU-cache residency, assigned C64 window residency, relocation patching, and stale-window non-callability.
- BASIC-bank wrappers stay local and restore `$0001`; no helper should leave the program in BASIC-out mode.

## Boundaries

- No target-side JSON/binary parsing or graph metadata walking.
- No ordinary dotted-call autoload beyond explicit typed module bindings.
- No UCI or disk search changes until banking/window ownership is stable.
- No KERNAL-under-RAM banking until interrupt/KERNAL-call safety has its own design.
- No automatic window allocation until the ABI shape for explicit windows has proven itself in real demos.
