# Next Feature Plan: Current-Module KERNAL-Bank Runtime

## Recommendation

KERNAL-bank window metadata is now explicit and sidecar-visible. The next slice should make row `0` executable from `$e000-$ffff` by adding small HIRAM wrappers around the existing current-module copy, relocation, state, and dispatch paths.

## Preferred Next Slice

Implement current-module `.load_window = .{ .bank = .ram_under_kernal }` runtime support:

- save processor status with `php`, disable interrupts, save `$0001`, clear HIRAM, perform CPU-visible `$e000` copy/patch/state/dispatch work, restore `$0001`, and restore processor status;
- preserve returned `A`/`X` across bank restoration without corrupting the hardware stack;
- keep KERNAL-bank wrappers local to the affected operation and avoid changing dependency or graph-node activation until the following slice;
- add host EMU and VICE proofs that `$0001` returns to `$37` and row `0` can dispatch from underlying `$e000` RAM.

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
- No dependency KERNAL-bank activation until row `0` proves the HIRAM wrapper discipline.
- No automatic window allocation until the ABI shape for explicit windows has proven itself in real demos.
