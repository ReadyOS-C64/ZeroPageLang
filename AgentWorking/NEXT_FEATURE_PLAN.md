# Next Feature Plan: Typed Graph Node Bindings

## Recommendation

Low-level graph-node calls now prove the row/ordinal dispatch path for transitive graph rows. The next slice should add typed source ergonomics for those same graph-node calls without changing the target ABI.

## Scope

- Allow module-scope `const FixedMath = z64.module.import(.fixed_math, .{ .bias = fn (u8) u8 });` when `.fixed_math` is present in `.modules.dependency_graph` and matching sidecars are supplied.
- Lower `FixedMath.bias(value)` to the same checked nullable low-level graph-node call path.
- Allow `FixedMath.isLoaded()` as row observation.
- Reject lifecycle/root ownership methods on transitive-only bindings; graph load/acquire/release roots remain direct-dependency operations.

## Tests To Add

- Backend tests proving typed graph-node calls lower to transitive row activation and ordinal dispatch without target-side binding names.
- Host EMU fixtures for typed graph-node call success after graph acquire and `null` after graph release.
- Compile-fail fixtures for missing sidecars, unknown graph ids, lifecycle misuse on transitive bindings, stack-function use, and unsupported signatures.
- E2E/VICE demo coverage for the typed graph-node binding path.

## Boundaries

- No runtime method-name lookup, signature tables, JSON parsing, or graph table parsing.
- No transitive autoload policy in typed form.
- No UCI, banking, multi-window execution, or ordinary dotted-call autoload.
