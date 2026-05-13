# Next Feature Plan: Limited Scalar Enums

## Recommendation

The next best language feature is limited scalar `enum` support, not another integer width or a larger control-flow construct.

Enums fit the feature order we have built so far:

- fixed arrays give useful tables;
- `for` iterates those tables;
- scalar `switch` dispatches values;
- C64 keyboard constants and PETSCII control codes now need named states and commands;
- Zig's own `enum.zig` and `switch.zig` behavior tests naturally pair enum tags with switch dispatch.

This is a high-leverage step for C64 programs because menu states, input commands, animation modes, and parser states are much clearer as named tags than as raw bytes. It is also smaller than pointers/slices and less semantically risky than signed arithmetic or `u32`.

## Proposed v1 Surface

Support simple enum declarations:

```zig
const Mode = enum {
    idle,
    menu,
    running,
    done,
};
```

and optionally explicit `u8` backing syntax:

```zig
const KeyAction = enum(u8) {
    none = 0,
    accept = 13,
    down = 17,
};
```

Supported values and operations:

- `Mode.idle` and context-typed `.idle` enum literals.
- Local `var` and `const` enum bindings.
- Enum params and return values.
- Assignment between matching enum types.
- `==` and `!=` between matching enum types.
- `switch` over enum values using tag selectors, with either exhaustive tag coverage or `else`.
- Enum values in scalar block expressions and scalar `if` expressions when both branches are the same enum type.

## Lowering And ABI

- Store v1 enum values as one byte in the existing static-slot ABI.
- Require at most 256 tags.
- Explicit values, when supported, must fit in `u8` and be unique.
- Return enum values in `A`, like `u8`.
- Function params and local slots use the same one-byte storage convention as `u8`.
- Switch over enum should evaluate the operand once, then compare the stored tag byte. Keep switch helper labels internal so structural labels remain stable.

## Boundaries

Keep these compile-negative in v1:

- enum payloads;
- enum methods;
- non-`u8` enum backing types;
- duplicate tag names or duplicate explicit values;
- unknown tags;
- comparing different enum types;
- assigning raw integers to enum variables without a cast;
- `@intFromEnum`, `@enumFromInt`, `@tagName`, reflection, and comptime enum behavior;
- arrays of enums until array element typing is deliberately broadened beyond the current scalar list;
- packed/extern/non-exhaustive enum forms;
- enum switch payload captures, switch loops, and labeled switch control.

## Test Coverage

Add pure host-emulated pass coverage under `tests/fixtures/emu/lang/pass/enums.zag64`:

- declarations with inferred ordinal tags;
- declarations with explicit `u8` values;
- local typed `const` and `var`;
- inferred local enum values from typed sources;
- params and returns;
- mutation through assignment;
- equality and inequality;
- enum-valued scalar `if` and block expressions;
- enum `switch` as statement and expression;
- exhaustive enum `switch` without `else`;
- `else` enum `switch` fallback;
- use with `c64.key.*`-style explicit values in a pure test via matching numeric tag values.

Add compile-negative fixtures for each v1 boundary, especially unknown tags, mixed enum types, raw integer assignment, duplicate tags/values, missing enum switch case without `else`, payloads, methods, reflection builtins, and enum arrays if those stay out of scope.

Unit coverage should pin parser/lowering behavior for enum declarations, typed enum literals, diagnostics, and assembly shape. Emu coverage should prove the generated code executes every behavior-bearing unit shape.

## Docs And Notes

Update:

- `docs/language.md`: enum syntax, storage, switch exhaustiveness, and boundaries.
- `docs/abi.md`: one-byte enum storage/return convention.
- `docs/testing.md`: new pure emu fixture and compile-negative categories.
- `AgentWorking/ZIG_BEHAVIOR_EMU_COVERAGE.md`: move the supported slice of `enum.zig` from unsupported to partially covered.
- `AgentWorking/LEARNINGS.md`: record that Zag64 enums are named scalar tags over fixed byte storage, not full Zig comptime/reflection enum semantics.
- `AgentWorking/SESSION_NOTES.md`: fixture counts and verification results.

## Deferred Alternatives

- `u32`: useful eventually, but doubles down on wider arithmetic and ABI work before state-machine expressiveness.
- signed ordered arithmetic: should wait until signed semantics and casts are explicit.
- division/remainder: useful but helper-heavy and less foundational than named states.
- pointers/slices: important, but much larger because they change string/array lifetime and ABI assumptions.
- `for`/`switch` advanced forms: labels, `else`, payloads, slices, and pointer captures should wait for a real lexical-scope and pointer model.
