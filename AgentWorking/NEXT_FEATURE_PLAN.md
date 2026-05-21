# Next Feature Plan: Banking Or Window Allocation Heuristics

## Recommendation

Typed and low-level dependency calls now share the same compile-time-known multi-window activation path. The next slice should avoid adding more binding syntax and instead decide whether the runtime needs:

- banking / ROM-under-RAM window support for `$a000` or `$e000` style regions; or
- compiler-side window assignment heuristics so programs can request capacity and let Zag64 place rows.

## Preferred Next Slice

Start with banking design and measurement before implementation. Extra windows currently mean ordinary visible C64 RAM only. That is enough to reduce churn for programs willing to reserve RAM explicitly, but it does not yet make BASIC/KERNAL-under-RAM execution safe. A banking slice should define the exact call/return discipline, interrupt constraints, VICE assertions, and failure boundaries before any code starts toggling processor port bits.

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
