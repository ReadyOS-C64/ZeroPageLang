# Next Feature Plan: Dependency BASIC Banking Runtime

## Recommendation

Row `0` can now load, relocate, save state, and dispatch from a `.main` window marked `.bank = .ram_under_basic`. The next slice should extend that same local `$0001` discipline to dependency, graph-node, and typed binding activation for assigned `$a000-$bfff` windows.

## Preferred Next Slice

Make dependency and graph-node assigned windows executable when the selected window uses `.bank = .ram_under_basic`. The runtime should bank only around the affected window operation: save active persistent state for the row currently active in that window, copy/patch/restore the target row, dispatch through `assigned_window.addr + ordinal * 3`, then restore `$0001`. Per-window active-row bytes should remain independent, so a banked dependency window does not evict row `0` in `.main`.

## Tests To Preserve

- Dependency and graph-node calls remain compile-time sidecar-known, never runtime reflection.
- Assigned windows use per-window active-row bytes and `assigned_window.addr + ordinal * 3` dispatch, even when the assigned window is RAM under BASIC.
- `$0001` is restored after every success/failure path, with return `A`/`X` preserved across bank restoration.
- Typed bindings emit no target-side binding names, method names, signature tables, or window names.
- Persistent state saves/restores only for the row active in the window being overwritten.
- Host EMU and VICE continue proving REU-cache residency, assigned C64 window residency, relocation patching, and stale-window non-callability.

## Boundaries

- No target-side JSON/binary parsing or graph metadata walking.
- No ordinary dotted-call autoload beyond explicit typed module bindings.
- No UCI or disk search changes until banking/window ownership is stable.
- No KERNAL-under-RAM banking until interrupt/KERNAL-call safety has its own design.
- No automatic window allocation until the ABI shape for explicit windows has proven itself in real demos.
