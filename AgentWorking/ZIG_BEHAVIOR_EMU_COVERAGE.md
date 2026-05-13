# Zig Behavior Emu Coverage

Source reference: `../zig64tooling/reference/zig-0.16.0/test/behavior`.

This file maps Zig's behavior-test themes onto the current Zig64 subset. "Covered" means there is pure host-emulated language coverage under `tests/fixtures/emu/lang/pass/` using only `test6502`. "Partially covered" means Zig64 supports a deliberately smaller slice. "Unsupported" means the feature is outside the current language subset and should stay rejected unless a future milestone explicitly adds it.

## Covered

- `basic.zig`: comments, empty functions, no-op calls, simple char literals, local mutation, and simple globals are covered by `lang/pass/basic.zig64`.
- `bool.zig`: bool literals, storage, equality, params, returns, and nested bool-return calls are covered by `lang/pass/bool.zig64`.
- `math.zig`: byte addition/subtraction, `+=`, `-=`, sequential assignment, expression ordering, and byte wrap behavior are covered by `lang/pass/assignments.zig64` and `lang/pass/expressions.zig64`.
- `if.zig`: then branch, else branch, nested if, nested-if else-if shape, and branch returns are covered by `lang/pass/control_flow.zig64`.
- `while.zig`: zero iterations, one iteration, multiple iterations, nested loops, `break`, and `continue` are covered by `lang/pass/control_flow.zig64`.
- `call.zig`: no-arg calls, params, return values, bool returns, nested calls, same-callee nested calls, and argument preservation are covered by `lang/pass/functions.zig64` and `lang/pass/expressions.zig64`.
- `struct.zig`: simple struct declarations, fixed-field initializers, field reads, bool/u8 fields, and field use in expressions/branches are covered by `lang/pass/structs.zig64`.
- `import.zig`: local `.zig64` module imports, namespace constants, namespace functions, and dotted calls are covered by `lang/pass/modules.zig64`.
- `string_literals.zig`: module-scope byte strings, compile-time `++`, escapes, multiline strings, and PETSCII default encoding are covered by `lang/pass/strings.zig64`.

## Partially Covered

- `asm.zig`: Zig64 covers its own intentionally scoped 6502/6510 `asm { ... }` form, byte local/param references, and register-observable behavior in `lang/pass/inline_asm.zig64`. This is not Zig's full inline assembly model.
- `integer_literals.zig`: supported only as constants that fit current Zig64 scalar storage (`u8`, `i8`, `u16`, `i16`, `usize`) and byte-oriented expression lowering. Wider integers are negative-tested.
- `type.zig`: supported only for explicit scalar annotations and simple struct declarations. Type reflection, `@TypeOf`, comptime type values, and generic type behavior are unsupported.
- `namespace_depends_on_compile_var.zig` and related namespace tests: only simple module constants/functions through local `.zig64` imports are covered.

## Compile-Negative Coverage

Fixtures under `tests/fixtures/emu/lang/fail_compile/` pin unsupported-but-Zig-shaped behavior with explicit diagnostic substrings:

- `std_import.zig64`: full Zig standard library import.
- `defer.zig64`: `defer`.
- `switch.zig64`: `switch`.
- `for.zig64`: `for`.
- `u32.zig64`: unsupported integer width.
- `string_slice.zig64`: `[]const u8` string slice type.
- `string_sentinel.zig64`: sentinel string type.
- `bad_arity.zig64`: function argument count mismatch.
- `unknown_function.zig64`: unknown function call.
- `runtime_string_var.zig64`: runtime string variable shape.
- `old_variadic_console_print.zig64`: non-Zig-style formatter argument shape.

## Runtime-Negative Coverage

Fixtures under `tests/fixtures/emu/lang/fail_runtime/` prove the host runner fails on assertion mismatches for byte, bool, word, string, and legacy memory expectations.

## Unsupported By Zig64 Subset

These Zig behavior areas remain out of scope for the current compiler subset: arrays, slices, pointers, optionals, errors/error unions, enums, unions, vectors, floats, comptime execution, generics, `anytype`, async/suspend, atomics, packed/extern layout, alignment/address-space features, reflection builtins, allocators, full stdlib behavior, peer type resolution, varargs, and runtime safety semantics beyond explicit `test6502` hooks.
