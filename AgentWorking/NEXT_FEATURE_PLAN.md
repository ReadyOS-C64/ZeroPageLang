# Next Feature Plan: Limited Scalar `@as` Casts

## Recommendation

The next best feature after many-item pointer indexing is limited scalar `@as(T, expr)` support, not `u32`, slices, struct pointers, or division.

Zig's behavior tests use `@as` constantly to make literal widths and signedness explicit. Zag64 now has enough scalar, enum, array, pointer, switch, and composite surface that the lack of `@as` is becoming a source-shape tax in tests and examples. A narrow cast feature would improve parity without changing the static-slot ABI.

## Proposed v1 Surface

Support `@as(T, expr)` where `T` is:

- `bool`, only from `bool`;
- `u8`, `i8`, `u16`, `i16`, or `usize` from numeric literals or already-supported scalar expressions;
- a matching `enum(u8)` from a context-compatible enum expression, not from raw integers;
- `*T`, `*volatile T`, `[*]T`, or `[*]volatile T` only when the expression is already the same pointer type or a typed `@ptrFromInt` result.

Use it in the same scalar expression positions already supported: local init, assignment, return, call args, `if`/`switch`/block expressions, array literals, pointer indexes, and `test6502.expectEqual*`.

## Boundaries

Keep these compile-negative until a richer semantic layer exists:

- integer-to-enum casts;
- enum-to-integer casts;
- signed reinterpretation casts that depend on overflow or two's-complement intent;
- pointer casts between different child types or volatility;
- struct/array/string/slice casts;
- `@intCast`, `@ptrCast`, `@bitCast`, `@truncate`, `@enumFromInt`, and `@intFromEnum`.

## Test Coverage

Add pure host-emulated pass fixtures for:

- literal narrowing/widening where the literal fits;
- explicit signed literal storage;
- `@as` in call args, returns, scalar `if`/block/switch expressions, array literals, and pointer indexes;
- no-op pointer `@as` for the exact same pointer type.

Add compile-negative fixtures for:

- out-of-range numeric casts;
- bool/integer casts;
- raw integer-to-enum and enum-to-integer casts;
- pointer child/volatile mismatch casts;
- aggregate/string/slice casts;
- unsupported Zig cast builtins listed above.

## Docs And Notes

Update `docs/language.md`, `docs/testing.md`, `AgentWorking/ZIG_BEHAVIOR_EMU_COVERAGE.md`, `AgentWorking/LEARNINGS.md`, and `AgentWorking/SESSION_NOTES.md`. The durable nuance is that Zag64 `@as` should be a type-shaping annotation over already-supported scalar storage, not a back door to reinterpretation, pointer provenance, or full Zig peer type resolution.
