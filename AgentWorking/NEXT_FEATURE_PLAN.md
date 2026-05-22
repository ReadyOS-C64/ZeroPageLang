# Next Feature Plan: Banked Module Runtime Hardening

## Recommendation

KERNAL-under-RAM windows now work for row `0`, direct dependencies, graph nodes, and typed bindings. The next slice should not add another syntax layer. It should harden the banked runtime around safety and size: KERNAL-call boundaries, wrapper deduplication, and clear diagnostics for module exports that cannot safely execute while ROM is hidden.

## Preferred Next Slice

Add a banked-module runtime hardening pass:

- reject or gate module exports assigned to `.ram_under_kernal` when their reachable call graph uses KERNAL/console helpers, until a trampoline ABI exists;
- measure and reduce duplicated bank wrappers across load, activation, state save/restore, and dispatch paths;
- keep `$0001`, processor status, `A`, and `X` preservation tests for every success and failure path;
- add focused host EMU fixtures that intentionally fail if KERNAL ROM remains hidden after a banked operation.

## Tests To Preserve

- Dependency and graph-node calls remain compile-time sidecar-known, never runtime reflection.
- Assigned windows use per-window active-row bytes and `assigned_window.addr + ordinal * 3` dispatch.
- `$0001` and processor status are restored after every BASIC-bank and KERNAL-bank path, with return `A`/`X` preserved across bank restoration.
- Typed bindings emit no target-side binding names, method names, signature tables, or window names.
- Persistent state saves/restores only for the row active in the window being overwritten.
- Host EMU and VICE continue proving REU-cache residency, assigned C64 window residency, relocation patching, and stale-window non-callability.

## Boundaries

- No target-side JSON/binary parsing or graph metadata walking.
- No ordinary dotted-call autoload beyond explicit typed module bindings.
- No UCI or disk search changes until banking/window ownership is stable.
- No KERNAL-call trampoline from module code executing under `$e000` until there is a separate ABI for temporarily restoring KERNAL ROM.
- No automatic window allocation until the ABI shape for explicit windows has proven itself in real demos.
