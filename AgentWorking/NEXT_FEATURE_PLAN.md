# Next Feature Plan: Dependency KERNAL-Bank Windows

## Recommendation

Current-module row `0` can now execute from `$e000-$ffff` through explicit HIRAM wrappers. The next slice should extend the same bank-mode machinery to dependency and graph-node assigned windows while preserving per-window active-row ownership.

## Preferred Next Slice

Implement dependency and typed binding `.ram_under_kernal` window support:

- allow dependency and graph-node rows assigned to `.ram_under_kernal` windows to activate, patch, save/restore state, and dispatch through `$e000-$ffff`;
- keep current-module `.main` and each extra window independently active;
- preserve returned `A`/`X`, `$0001`, and processor status around every dependency call path;
- add host EMU and VICE proofs for typed direct and graph-node calls from underlying `$e000` RAM.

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
- No KERNAL-call trampoline from module code executing under `$e000` until there is a separate ABI for temporarily restoring KERNAL ROM.
- No automatic window allocation until the ABI shape for explicit windows has proven itself in real demos.
