# Next Feature Plan: Current-Module BASIC Banking Runtime

## Recommendation

Typed and low-level dependency calls now share the same compile-time-known multi-window activation path. The next slice should avoid adding more binding syntax and instead decide whether the runtime needs:

- banking / ROM-under-RAM window support for `$a000` or `$e000` style regions; or
- compiler-side window assignment heuristics so programs can request capacity and let Zag64 place rows.

## Preferred Next Slice

Continue the BASIC-under-RAM slice by making row `0` executable from a `.load_window` marked `.bank = .ram_under_basic`. The runtime should save `$0001`, clear LORAM so `$a000-$bfff` RAM is CPU-visible while keeping KERNAL and IO visible, perform copy/relocation/state work, dispatch through the jump table, and restore `$0001` on every success/failure path.

## Tests To Preserve

- Dependency and graph-node calls remain compile-time sidecar-known, never runtime reflection.
- Assigned windows use per-window active-row bytes and `assigned_window.addr + ordinal * 3` dispatch.
- Typed bindings emit no target-side binding names, method names, signature tables, or window names.
- Persistent state saves/restores only for the row active in the window being overwritten.
- Host EMU and VICE continue proving REU-cache residency, assigned C64 window residency, relocation patching, and stale-window non-callability.

## Boundaries

- No target-side JSON/binary parsing or graph metadata walking.
- No ordinary dotted-call autoload beyond explicit typed module bindings.
- No UCI or disk search changes until banking/window ownership is stable.
- No automatic window allocation until the ABI shape for explicit windows has proven itself in real demos.
