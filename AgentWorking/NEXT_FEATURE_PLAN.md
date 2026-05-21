# Next Feature Plan: Graph Node Lifecycle Ergonomics Or Multi-Window Design

## Recommendation

Typed graph-node bindings now make transitive graph rows callable when source explicitly imports them and supplies compile-time sidecars. The next slice should not add more syntax immediately. Choose between:

- explicit graph-node lifecycle ergonomics if real programs need direct ownership helpers for transitive rows; or
- a multi-window/banking design if switching the single shared load window becomes the dominant call overhead.

## Preferred Next Slice

Start with design and measurements for multi-window/banking before implementation. The current model is deliberately small: one shared C64 load window, REU cache rows, active-row byte, and known ordinal jump-table dispatch. Adding graph-node lifecycle sugar without a concrete ownership problem risks broadening the API while the runtime bottleneck is still window switching.

## Tests To Preserve

- Typed and low-level graph-node calls must remain compile-time sidecar-known, never runtime reflection.
- Transitive graph-node calls must still return `null` when their row is unloaded.
- Direct graph roots remain responsible for graph load/acquire/release unless a future slice deliberately adds transitive ownership semantics.
- Host EMU and VICE should continue proving REU-cache residency, active load-window ownership, relocation patching, and stale-window non-callability.

## Boundaries

- No target-side method names, signature tables, JSON/binary parsing, or graph metadata walking.
- No automatic transitive autoload from graph-node bindings.
- No dependency dynamic-call expansion without compile-time sidecars and known ordinals.
- No banking/UCI change until the memory model and VICE harness expectations are written first.
