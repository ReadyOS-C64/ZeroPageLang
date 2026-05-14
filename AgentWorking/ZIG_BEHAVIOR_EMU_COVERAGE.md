# Zig Behavior Emu Coverage

Source references:

- Pinned local release reference: `../zig64tooling/reference/zig-0.16.0/test/behavior`.
- RepoQL live upstream import: `github://ziglang/zig/test/behavior/**`.

Note: `github://ziglang/zig@0.16.0` was not an available remote branch/tag, so the pinned local checkout remains the exact release reference. RepoQL is still useful for broad upstream search and file inventory.

This file maps Zig's behavior-test themes onto the current Zag64 subset. "Covered" means there is pure host-emulated language coverage under `tests/fixtures/emu/lang/pass/` using only `test6502`. "Partially covered" means Zag64 supports a deliberately smaller slice. "Unsupported" means the feature is outside the current language subset and should stay rejected unless a future milestone explicitly adds it.

## Covered

- `basic.zig`: comments, empty functions, no-op calls, simple char literals, local mutation, local `const`, inferred scalar locals, scalar block expressions, scalar discard statements, simple globals, and multiline string comment-line behavior are covered by `lang/pass/parity/scalars/basic.zag64`, `lang/pass/parity/scalars/char_literals.zag64`, `lang/pass/parity/scalars/local_consts.zag64`, `lang/pass/parity/scalars/inferred_locals.zag64`, `lang/pass/parity/control/block_expressions.zag64`, `lang/pass/parity/control/discard_statements.zag64`, and `lang/pass/parity/strings_asm/strings.zag64`.
- `bool.zig`: bool literals, storage, equality/inequality, params, returns, unary `!`, short-circuit `and`/`or`, bare bool conditions, stored comparison results, nested bool-return calls, short-circuit precedence, and bool-valued `if` expressions are covered by `lang/pass/parity/scalars/bool.zag64`, `lang/pass/parity/control/bool_short_circuit.zag64`, `lang/pass/parity/control/conditions.zag64`, `lang/pass/parity/scalars/comparisons.zag64`, `lang/pass/parity/control/scalar_if_expressions.zag64`, `lang/pass/parity/calls/broad_language_parity_extra.zag64`, and `lang/pass/parity/control/loops_calls_conditions_extra.zag64`.
- `math.zig`: byte addition/subtraction, unsigned byte/word multiplication, unsigned bitwise masks, unsigned shifts, `+=`, `-=`, `*=`, bitwise/shift compound assignments, sequential assignment, byte wrap behavior, word-sized storage/assignment boundaries, `u16` carry/borrow/wraparound, low-16 multiplication wraparound, word params/returns, scalar equality/inequality, and unsigned ordered comparison boundaries are covered by `lang/pass/parity/scalars/assignments.zag64`, `lang/pass/parity/scalars/scalars.zag64`, `lang/pass/parity/scalars/expressions.zag64`, `lang/pass/parity/scalars/u16_math.zag64`, `lang/pass/parity/scalars/multiplication.zag64`, `lang/pass/parity/scalars/bitwise_shifts.zag64`, and `lang/pass/parity/scalars/comparisons.zag64`.
- `cast.zig` and `cast_int.zig`: the narrow scalar `@as` slice is covered by `lang/pass/parity/scalars/as_casts.zag64`, including fitting numeric literals, unsigned widening, explicit signed literal storage, bool no-op casts, matching enum casts, scalar if/block/switch result positions, array literals/indexes, typed `@ptrFromInt`, and exact same-type pointer annotations.
- `bit_shifting.zig`: unsigned `u8`/`u16`/`usize` `<<` and `>>`, shifts by zero/one/several bits, byte-boundary crossing, full low-word fallout, runtime shift counts, shift compound assignments, and shift precedence are covered by `lang/pass/parity/scalars/bitwise_shifts.zag64`.
- `if.zig`: then branch, else branch, nested if, direct `else if`, branch returns, bare bool conditions, negated bool conditions, comparison conditions, bool-return calls as conditions, scalar expression-valued `if`, and block expressions inside `if` branches are covered by `lang/pass/parity/control/control_flow.zag64`, `lang/pass/parity/control/control_flow_returns.zag64`, `lang/pass/parity/control/conditions.zag64`, `lang/pass/parity/control/loops_calls_conditions_extra.zag64`, `lang/pass/parity/control/else_if_syntax.zag64`, `lang/pass/parity/control/scalar_if_expressions.zag64`, and `lang/pass/parity/control/block_expressions.zag64`.
- `while.zig`: zero iterations, one iteration, multiple iterations, nested loops, `while (true)`, `break`, `continue`, helper-loop returns, zero-iteration helper returns, negated bool loop conditions, word comparison loop conditions, and block expressions that break from inside loops are covered by `lang/pass/parity/control/control_flow.zag64`, `lang/pass/parity/control/control_flow_returns.zag64`, `lang/pass/parity/control/conditions.zag64`, `lang/pass/parity/control/loops_calls_conditions_extra.zag64`, and `lang/pass/parity/control/block_expressions.zag64`.
- `call.zig`: no-arg calls, wider arity within the static-slot ABI, byte/word params, byte/word return values, call-as-return expressions, bool returns, nested calls, same-callee nested calls, ignored scalar-return calls with side effects, void calls, mutable params, caller-local isolation, local consts in helpers, inferred locals from calls, calls inside scalar `if` expressions, scalar/pointer params/returns, nonvolatile struct-pointer params/returns, and exact-type flattened struct params/returns are covered by `lang/pass/parity/calls/functions.zag64`, `lang/pass/parity/calls/function_params_locals.zag64`, `lang/pass/parity/scalars/u16_math.zag64`, `lang/pass/parity/scalars/expressions.zag64`, `lang/pass/parity/scalars/local_consts.zag64`, `lang/pass/parity/scalars/inferred_locals.zag64`, `lang/pass/parity/control/scalar_if_expressions.zag64`, `lang/pass/parity/calls/broad_language_parity_extra.zag64`, `lang/pass/parity/control/loops_calls_conditions_extra.zag64`, `lang/pass/parity/pointers/scalar_pointer_edges.zag64`, `lang/pass/parity/pointers/struct_pointers.zag64`, `lang/pass/parity/pointers/struct_pointer_in_place_game.zag64`, and `lang/pass/parity/composites/struct_params_returns.zag64`.
- `struct.zig`: simple struct declarations, fixed-field initializers, repeated instances, initializer values from locals/calls, field reads, bool/u8/char fields, field use in expressions/branches, the supported flattened composite slice of nested structs plus array fields, exact-type by-value copies, const snapshots, struct params, struct returns, mutable struct address-of, nested struct field address-of, and nonvolatile struct-pointer field mutation are covered by `lang/pass/parity/composites/structs.zag64`, `lang/pass/parity/composites/struct_initializers.zag64`, `lang/pass/parity/composites/composite_structs.zag64`, `lang/pass/parity/composites/enum_struct_extra.zag64`, `lang/pass/parity/composites/struct_values.zag64`, `lang/pass/parity/composites/struct_params_returns.zag64`, `lang/pass/parity/pointers/struct_pointers.zag64`, and `lang/pass/parity/pointers/struct_pointer_in_place_game.zag64`.
- `import.zig`: local `.zag64` module imports, duplicate imports of the same module, empty module imports, namespace constants, namespace functions, aliases, and dotted calls are covered by `lang/pass/parity/modules/modules.zag64` and `lang/pass/parity/modules/imports_extra.zag64`.
- `string_literals.zig`: module-scope byte strings, compile-time `++`, escapes, exact bytes, multiline strings, skipped comment lines inside multiline strings, and PETSCII default encoding are covered by `lang/pass/parity/strings_asm/strings.zag64`.

## Partially Covered

- `array.zig`: fixed-size scalar arrays are covered for local `var`/`const` arrays, module-scope `const` arrays, literal and layout-comptime sizes, `[N]T{ ... }`, `[_]T{ ... }`, destination-typed `.{ ... }`, zero-length arrays, `.len`, literal/runtime indexing, element mutation, mutation through `for` indexes, compound element assignment, immutable const-array mutation rejection, scalar element use in calls/returns/control/block expressions, address-of literal-index mutable scalar elements, and explicit many-item pointer indexing by `lang/pass/parity/arrays_for_switch/arrays.zag64`, `lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zag64`, `lang/pass/parity/arrays_for_switch/edge_cases_extra.zag64`, `lang/pass/parity/comptime/layout_builtins.zag64`, `lang/pass/parity/pointers/scalar_pointers.zag64`, and `lang/pass/parity/pointers/many_item_pointers.zag64`. Slices, by-value array params/returns/copies, sentinel arrays, nested arrays, array concat/repetition, general comptime/runtime array sizes, non-scalar element arrays, runtime-index address-of, and whole-array pointer decay remain unsupported.
- `asm.zig`: Zag64 covers its own intentionally scoped 6502/6510 `asm { ... }` form, byte local/param references, writable byte params/locals, register/status restoration, and external `jsr` preservation in `lang/pass/parity/strings_asm/inline_asm.zag64`. This is not Zig's full inline assembly model.
- `for.zig`: statement-only `for` loops are represented for fixed scalar arrays, zero-length arrays, `array, 0..` index capture, fixed `0..N` ranges including zero-iteration fixed `.len`, `_` payload/index discards, nested loops, `break`, `continue`, payload copy behavior, scalar block use, ignored side-effect calls, and array mutation through captured indexes by `lang/pass/parity/arrays_for_switch/for_loops.zag64`, `lang/pass/parity/arrays_for_switch/recent_arrays_for_switch_extra.zag64`, and `lang/pass/parity/arrays_for_switch/edge_cases_extra.zag64`. `for` expressions, `for ... else`, pointer captures, slices, strings-as-arrays, labeled loop control, repeated lexical shadowing, and general zip iteration remain unsupported.
- `switch.zig`: scalar `switch` is represented for bool, bool statement switches without `else`, byte, word, signed equality-only, `usize`, enum tag equality, char selectors, comma-list selectors, unsigned ranges, `else`, duplicate selector/duplicate else rejection, statement prongs, scalar/enum expression prongs, scalar block-expression prongs, scalar payload captures, optional `null`/`else` payload switches, narrow tagged-union switches with payload captures, nested switches, switches in local init/assignment/return/call args/conditions/loops, and C64 PETSCII/key dispatch through smoke coverage. Type/error switches, switch loops, labeled switch control, pointer captures, payload mutation, signed/enum ranges, non-scalar results, and full peer type resolution remain unsupported.
- `enum.zig`: Zag64 now covers the fixed-byte subset: `enum(u8)` declarations, explicit and implicit tag values, qualified tags, context-typed tag literals, enum locals/consts, params, returns, equality/inequality, enum `switch` selectors, enum arrays, and enum fields in flattened structs through `lang/pass/parity/composites/enums.zag64`, `lang/pass/parity/composites/enum_arrays.zag64`, and `lang/pass/parity/composites/composite_structs.zag64`. Non-`u8` backing, raw integer-to-enum assignment, mixed enum comparisons, payloads, methods, reflection, casts, and full enum exhaustiveness remain unsupported.
- `union.zig`: Zag64 covers a narrow `union(enum)` subset through `lang/pass/parity/unions/tagged_unions.zag64`: payloadless tags, scalar/enum/word/pointer payloads, locals, params, returns, assignment/copy, explicit and destination-typed literals, and statement/expression switches with payload captures. Union fields in structs, arrays of unions, payload access outside switch, union comparison, non-`union(enum)` forms, struct/string/array payloads, reflection/casts, packed/extern layout, and full Zig union semantics remain unsupported.
- `pointers.zig`, `ptrfromint.zig`, and `ptrcast.zig`: Zag64 covers a deliberately narrow pointer subset through `lang/pass/parity/pointers/scalar_pointers.zag64`, `scalar_pointer_edges.zag64`, `volatile_mmio.zag64`, `many_item_pointers.zag64`, `volatile_pointer_indexing.zag64`, `struct_pointers.zag64`, `struct_pointer_in_place_game.zag64`, and `lang/pass/parity/optionals/optional_pointers.zag64`: `*T`, `*volatile T`, `[*]T`, and `[*]volatile T` for scalar and `enum(u8)` targets, nonvolatile `*Struct` for supported flattened structs, `?*Struct` optional pointers, address-of mutable scalar storage, address-of literal-index fixed-array elements, address-of mutable struct storage and nested struct fields, `ptr.*` loads/stores, `ptr[index]` loads/stores/compound assignment, auto-deref struct-pointer field reads/writes, pointer params/returns, typed scalar/enum `@ptrFromInt`, `@intFromPtr`, and volatile MMIO/screen-memory reads/writes. Slices, pointer arithmetic/comparison, pointer captures, pointer casts, address-of const/module/string storage, runtime-index element address-of, array-to-pointer decay, explicit `ptr.*.field`, `@ptrFromInt(*Struct)`, volatile struct pointers, many-item struct pointers, and inferred `@ptrFromInt` remain unsupported.
- `integer_literals.zig`: supported only as constants that fit current Zag64 scalar storage (`u8`, `i8`, `u16`, `i16`, `usize`) and byte-oriented expression lowering. Wider integers are negative-tested.
- `cast.zig`, `cast_int.zig`, and `truncate.zig`: only limited `@as` over current scalar, enum, and exact pointer types is represented. Runtime narrowing, reinterpretation, bool/integer casts, raw integer-to-enum casts, enum-to-integer casts, aggregate casts, string/slice casts, `@intCast`, `@truncate`, `@bitCast`, `@ptrCast`, `@enumFromInt`, and `@intFromEnum` remain compile-negative boundaries.
- `type.zig` and `sizeof_and_typeof.zig`: supported only for explicit scalar annotations, limited inferred scalar locals, simple type declarations, and narrow layout facts through `@sizeOf`, `@alignOf`, and `@offsetOf` in `lang/pass/parity/comptime/layout_builtins.zag64`. `@TypeOf`, comptime type values, reflection, generic type behavior, and target-function comptime execution are unsupported.
- `namespace_depends_on_compile_var.zig` and related namespace tests: only simple module constants/functions through local `.zag64` imports are covered.

## Compile-Negative Coverage

Fixtures under `tests/fixtures/emu/lang/fail_compile/` pin unsupported-but-Zig-shaped behavior with explicit diagnostic substrings:

- `std_import.zag64`: full Zig standard library import.
- `defer.zag64`: `defer`.
- `switch_missing_else.zag64`: integer switches must include `else`.
- `switch_duplicate_selector.zag64` and `switch_overlapping_range.zag64`: duplicate or overlapping selectors are rejected.
- `switch_duplicate_else.zag64`: duplicate `else` prongs are rejected.
- `switch_signed_range.zag64` and `switch_bool_range.zag64`: ranges are unsigned scalar only.
- `switch_payload_capture.zag64`: switch payload captures are read-only; payload mutation remains unsupported.
- `switch_loop_continue.zag64` and `switch_labeled.zag64`: switch loop/labeled-switch control remains unsupported.
- `switch_incompatible_result.zag64` and `switch_non_scalar_result.zag64`: expression-valued switches require compatible scalar results.
- `switch_enum.zag64`: non-`enum(u8)` enum syntax remains outside the subset; enum tag switches for supported `enum(u8)` are now covered.
- `switch_type.zag64` and `switch_nonconstant_selector.zag64`: type switches and non-constant selectors remain outside the subset.
- `enum_missing_u8.zag64`, `enum_non_u8_backing.zag64`, `enum_out_of_range_tag.zag64`, `enum_duplicate_tag_name.zag64`, `enum_duplicate_tag_value.zag64`, `enum_unknown_tag.zag64`, `enum_raw_integer_assignment.zag64`, `enum_mixed_comparison.zag64`, and `enum_array_mixed_type.zag64`: enum v1 is byte-tagged, type-checked storage only.
- `struct_missing_field.zag64`, `struct_extra_field.zag64`, `struct_const_field_assignment.zag64`, `struct_unknown_field_path.zag64`, `struct_assignment.zag64`, `struct_return.zag64`, `struct_param_wrong_type.zag64`, `struct_field_on_temporary.zag64`, and `struct_comparison.zag64`: flattened structs require exact literal fields, immutable const-composite storage stays immutable, copies/params/returns are exact-type only, field access on temporary struct returns remains unsupported, and structs are not comparable scalar values.
- `for.zag64`: string iteration remains unsupported; Zag64 `for` currently iterates fixed scalar arrays or fixed `0..N` ranges only.
- `for_else.zag64`: `for ... else`.
- `for_expression.zag64`: expression-valued `for`.
- `for_pointer_capture.zag64`: pointer payload captures.
- `for_payload_mutation.zag64`: payloads are immutable scalar copies.
- `for_range_nonzero_start.zag64` and `for_range_runtime_bound.zag64`: v1 ranges must be fixed `0..N`.
- `for_unsupported_zip.zag64`: general zip iteration remains unsupported beyond `array, 0..`.
- `u32.zag64`: unsupported integer width.
- `string_slice.zag64`: `[]const u8` string slice type.
- `string_sentinel.zag64`: sentinel string type.
- `bad_arity.zag64`: function argument count mismatch.
- `bool_ordered_compare.zag64`: ordered comparison on `bool`.
- `signed_i8_ordered_compare.zag64`: ordered comparison on `i8`.
- `signed_i16_ordered_compare.zag64`: ordered comparison on `i16`.
- `integer_condition.zag64`: integer value used as an `if` condition.
- `chained_comparison.zag64`: chained comparison rejected by the Zig syntax front door.
- `logical_and.zag64`: non-bool `and` operand.
- `logical_or.zag64`: non-bool `or` operand.
- `logical_nested_non_bool.zag64`: nested non-bool operand inside boolean expression.
- `signed_i8_multiply.zag64` and `signed_i16_multiply.zag64`: signed multiplication remains deferred until signed arithmetic semantics are explicit.
- `bool_multiply.zag64`: bool multiplication is not numeric scalar math.
- `signed_i8_bitwise.zag64`, `signed_i16_bitwise.zag64`, `signed_i8_shift.zag64`, and `signed_i16_shift.zag64`: signed bitwise/shift behavior remains deferred until signed integer semantics and casts are explicit.
- `bool_bitwise.zag64` and `bool_shift.zag64`: bool values use boolean operators, not numeric bitwise/shift operators.
- `const_bitwise_assign.zag64` and `const_shift_assign.zag64`: immutable local scalar bindings cannot be mutated through compound bitwise/shift assignment.
- `oversized_byte_shift.zag64` and `oversized_word_shift.zag64`: literal shift counts must be smaller than the left operand width.
- `saturating_shift_left.zag64`, `shl_exact_builtin.zag64`, `shr_exact_builtin.zag64`, and `shl_with_overflow_builtin.zag64`: Zig exact/saturating/overflow shift forms remain out of scope.
- `clz_builtin.zag64` and `ctz_builtin.zag64`: bit-counting builtins remain out of scope.
- `cast_as.zag64`: unsupported `@as` target types such as `u32` remain out of scope.
- `as_out_of_range_u8.zag64`, `as_bool_from_integer.zag64`, `as_integer_from_bool.zag64`, `as_integer_to_enum.zag64`, `as_enum_to_integer.zag64`, `as_pointer_volatile_mismatch.zag64`, `as_string_cast.zag64`, `as_struct_cast.zag64`, `array_as_cast.zag64`, and `pointer_from_int_cast_as.zag64`: `@as` is a type annotation over existing scalar, matching enum, and exact pointer storage, not a reinterpretation or aggregate/slice/pointer-conversion escape hatch.
- `int_cast_builtin.zag64`, `truncate_builtin.zag64`, `bit_cast_builtin.zag64`, `ptr_cast_builtin.zag64`, `enum_from_int_builtin.zag64`, and `int_from_enum_builtin.zag64`: other Zig cast builtins remain explicit compile-negative boundaries until each has a narrow Zag64 semantic model.
- `unknown_function.zag64`: unknown function call.
- `runtime_string_var.zag64`: runtime string variable shape.
- `old_variadic_console_print.zag64`: non-Zig-style formatter argument shape.
- `inline_asm_u16_local.zag64`: non-byte inline-asm local operand.
- `inline_asm_usize_param.zag64`: non-byte inline-asm parameter operand.
- `string_bad_escape.zag64`: unsupported string escape.
- `string_unicode_escape.zag64`: unsupported Unicode string escape.
- `char_escape.zag64`: escaped char literal.
- `char_unicode.zag64`: non-ASCII/Unicode char literal.
- `global_scalar_var.zag64`: mutable scalar global variable.
- `function_returning_string.zag64`: function returning string slice.
- `string_repeat.zag64`: `**` string/array repetition.
- `while_else.zag64`: `while ... else`.
- `labeled_break_continue.zag64`: labeled loop control.
- `const_assignment.zag64`, `const_add_assign.zag64`, `const_sub_assign.zag64`, and `const_mul_assign.zag64`: immutable local scalar bindings cannot be mutated.
- `inline_asm_const_operand.zag64`: local `const` is not accepted as an inline-asm `@name` operand.
- `inferred_string_local.zag64`: inferred string local.
- `inferred_struct_const.zag64`: inferred struct literal shapes that still lack an explicit supported destination.
- `inferred_oversized_integer.zag64`: inferred integer wider than `u16`.
- `top_level_scalar_const_reference.zag64`: top-level scalar constants remain unsupported.
- `standalone_block_scope.zag64`: standalone nested block scope.
- `if_expression_bool_numeric_branches.zag64`: scalar `if` expression with incompatible bool/numeric branch values.
- `if_expression_signed_unsigned_branches.zag64`: scalar `if` expression with mixed signed/unsigned branch values.
- `if_expression_non_bool_condition.zag64`: scalar `if` expression with a non-bool condition.
- `if_expression_string_branch.zag64`: string-valued `if` expression.
- `if_expression_struct_branch.zag64`: struct-valued `if` expression.
- `if_expression_payload_capture.zag64`: optional/error payload-capture `if` form.
- `block_expression_missing_break.zag64`: block expression with no matching break value.
- `block_expression_wrong_label.zag64`: labeled break value that targets no active block expression.
- `block_expression_bool_numeric_result.zag64`: block expression with incompatible bool/numeric result values.
- `block_expression_signed_unsigned_result.zag64`: block expression with mixed signed/unsigned result values.
- `block_expression_string_result.zag64`: string-valued block expression.
- `block_expression_struct_result.zag64`: struct-valued block expression.
- `discard_pointer.zag64`, `discard_tuple.zag64`, and `discard_string.zag64`: non-scalar discard statements.
- `comptime_block.zag64`: comptime block.
- `undefined_local.zag64`: `undefined` scalar local.
- `labeled_loop.zag64`: labeled loop and labeled break.
- `while_continue_expression.zag64`: `while (...) : (...)` continue expression.
- `void_parameter.zag64`: void value/parameter call shape.
- `struct_assignment.zag64`: assignment between different struct types with the same layout.
- `struct_return.zag64`: returning a different struct type with the same layout.
- `struct_param_wrong_type.zag64`, `struct_field_on_temporary.zag64`, and `struct_comparison.zag64`: struct params are exact-type only, struct-return temporaries are not addressable field bases, and structs are not scalar comparison values.
- `divide_operator.zag64`, `remainder_operator.zag64`, `wrapping_add.zag64`, `wrapping_subtract.zag64`, `wrapping_multiply.zag64`, and `wrapping_mul_assign.zag64`: unsupported numeric operators and Zig wrapping arithmetic forms.
- `array_param.zag64`, `array_return.zag64`, and `array_assignment.zag64`: arrays are fixed storage in v1, not by-value ABI values.
- `array_comptime_len.zag64`: runtime or local-constant array sizes remain unsupported; array sizes must be fixed literals or narrow layout-comptime arithmetic in v1.
- `array_slice.zag64`, `array_address_of.zag64`, `array_as_cast.zag64`, and `sentinel_array.zag64`: slices, whole-array address-of, array casts, and sentinel arrays remain unsupported. Literal-index scalar element address-of and explicit many-item pointer indexing are covered by pointer fixtures.
- `pointer_address_const.zag64`, `pointer_address_field_path.zag64`, `pointer_address_temporary.zag64`, `pointer_to_struct.zag64`, `pointer_to_volatile_struct.zag64`, `pointer_struct_explicit_deref_field.zag64`, `pointer_struct_field_copy.zag64`, `pointer_to_array.zag64`, `pointer_to_pointer.zag64`, `pointer_runtime_index_address.zag64`, `pointer_inferred_from_int.zag64`, `pointer_from_int_cast_as.zag64`, `pointer_arithmetic.zag64`, `pointer_comparison.zag64`, `pointer_len.zag64`, `many_pointer_slice_type.zag64`, `many_pointer_array_address.zag64`, `many_pointer_to_struct.zag64`, `many_pointer_to_array.zag64`, `many_pointer_to_pointer.zag64`, `many_pointer_sentinel.zag64`, `deref_non_pointer.zag64`, and `discard_pointer.zag64`: pointer v1 excludes const-storage address-of, temporary address-of, runtime-index address-of, inferred or cast-shaped integer-to-pointer conversions, raw-integer struct pointers, volatile/many-item struct pointers, explicit `ptr.*.field`, struct-valued field copies through pointers, pointer-to-array/string/pointer child types, pointer arithmetic/comparison, pointer `.len`, slices/sentinel pointers, array-to-pointer decay, non-pointer dereference, and non-scalar pointer discards. Mutable struct and nested struct field address-of is now positive-covered by `struct_pointers.zag64`.
- `array_concat.zag64` and `array_repeat.zag64`: array concat and repetition remain unsupported.
- `nested_array.zag64` and `array_string_element.zag64`: nested arrays and string arrays remain unsupported.
- `array_struct_element.zag64` and `array_struct_for_payload.zag64`: struct arrays are supported as storage, but whole struct-array elements are not by-value expressions and `for (items) |item|` struct payload copies remain unsupported; use `for (items, 0..) |_, i|` plus `items[i].field`.
- `array_wrong_length.zag64`, `array_mixed_element_types.zag64`, `array_index_out_of_bounds.zag64`, and `array_too_large.zag64`: array literals and literal indexes must match the fixed scalar destination, and each array is limited to one 6502 indexed-addressing page.
- `array_const_element_assignment.zag64`, `array_const_compound_assignment.zag64`, and `array_struct_const_field_assignment.zag64`: immutable local array bindings cannot be mutated through element or indexed-field writes.

## Runtime-Negative Coverage

Fixtures under `tests/fixtures/emu/lang/fail_runtime/` prove the host runner fails on assertion mismatches for byte, bool, word, string, and legacy memory expectations.

## Unsupported By Zag64 Subset

These Zig behavior areas remain out of scope for the current compiler subset: slices, general pointer arithmetic/provenance/lifetime semantics, broad optional behavior (`orelse`, `.?`, optional arrays, optional-to-optional comparison, and payload mutation), errors/error unions, full enum reflection/payload behavior, broad union behavior beyond narrow `union(enum)` payload switching, vectors, floats, comptime execution, generics, `anytype`, async/suspend, atomics, packed/extern layout, alignment/address-space features, reflection builtins, allocators, full stdlib behavior, peer type resolution, varargs, and runtime safety semantics beyond explicit `test6502` hooks. Full Zig array value semantics remain out of scope beyond Zag64's fixed scalar storage subset.

## Full Behavior File Sweep

RepoQL inventory found the upstream behavior files below. Classification is by Zag64's current subset, not by long-term desirability.

Covered or substantially represented by pure emu fixtures:

- `asm.zig`
- `basic.zig`
- `bool.zig`
- `call.zig`
- `if.zig`
- `import.zig`
- `import/a_namespace.zig`
- `math.zig`
- `string_literals.zig`
- `struct.zig`
- `while.zig`

Partially represented, with only the small scalar/control/module slice currently in scope:

- `array.zig`: fixed scalar/enum arrays, fixed arrays of supported structs, literals, `.len`, indexing, scalar/enum element mutation, struct-array indexed field reads/writes, literal-index mutable scalar element address-of, and explicit many-item pointer indexing are represented; slices, sentinel arrays, nested arrays, repetition/concat, standalone by-value array semantics, whole-array pointer decay, arrays of strings/unions, and struct-array payload copies are not.
- `byval_arg_var.zig`: static params/locals, mutable params, caller-local isolation, by-value byte/word/enum/pointer behavior, and exact-type flattened struct params are represented; full pointer/address semantics are not.
- `fn.zig`: simple functions, void call statements, ignored return calls with side effects, helper locals, and scalar returns are represented; function pointers, comptime function values, and advanced calling forms are not.
- `for.zig`: fixed scalar array/range loops, `.len` ranges, `_` captures, mutation through captured indexes, scalar block bodies, and unlabeled `break`/`continue` are represented; pointer captures, slices, string iteration, `for ... else`, expression-valued `for`, labels, repeated lexical shadowing, and general multi-object iteration are not.
- `globals.zig`: module-scope string constants are represented; mutable globals and non-string global variables are compile-negative boundaries.
- `integer-literal` themes spread through `basic.zig`, `math.zig`, and `truncate.zig`: only byte/word constants that fit current storage are covered.
- `namespace_depends_on_compile_var.zig`, `namespace_depends_on_compile_var/a.zig`, `namespace_depends_on_compile_var/b.zig`: simple local module namespaces are represented; compile-var-dependent namespace behavior is not.
- `pointers.zig`, `ptrfromint.zig`, and `ptrcast.zig`: single-item scalar pointers, many-item scalar pointers, nonvolatile struct pointers to flattened local storage, typed scalar/enum `@ptrFromInt`, exact same-type pointer `@as`, `@intFromPtr`, scalar dereference, indexed loads/stores, auto-deref struct field paths, optional struct pointers, and volatile MMIO/screen-memory access are represented; pointer arithmetic/comparison, pointer reinterpretation casts, slices, const data pointers, pointer captures, array decay, volatile/many-item struct pointers, and raw-integer struct pointers are not.
- `type.zig`, `typename.zig`, `sizeof_and_typeof.zig`: only explicit scalar type annotations and simple struct declarations are represented.
- `void.zig`: `void` functions/call statements are represented; void values and richer type behavior are not.

Compile-negative or unsupported for now:

- `abs.zig`
- `addrspace_and_linksection.zig`
- `align.zig`
- `alignof.zig`
- `atomics.zig`
- `bitcast.zig`
- `bitreverse.zig`
- `builtin_functions_returning_void_or_noreturn.zig`
- `byteswap.zig`
- most of `cast.zig`
- most of `cast_int.zig`
- `comptime_memory.zig`
- `conflicting_externs/a.zig`
- `conflicting_externs/b.zig`
- `const_slice_child.zig`
- `decl_literals.zig`
- `decltest.zig`
- `defer.zig`
- `destructure.zig`
- `duplicated_test_names.zig`
- `empty_union.zig`
- `error.zig`
- `eval.zig`
- `export_builtin.zig`
- `export_c_keywords.zig`
- `export_keyword.zig`
- `export_self_referential_type_info.zig`
- `extern.zig`
- `extern_struct_zero_size_fields.zig`
- `field_parent_ptr.zig`
- `floatop.zig`
- `fn_delegation.zig`
- `fn_in_struct_in_comptime.zig`
- `generics.zig`
- `hasdecl.zig`
- `hasdecl/foo.zig`
- `hasfield.zig`
- `import/empty.zig`
- `import_c_keywords.zig`
- `incomplete_struct_param_tld.zig`
- `inline_switch.zig`
- `int128.zig`
- `int_comparison_elision.zig`
- `ir_block_deps.zig`
- `lower_strlit_to_vector.zig`
- `maximum_minimum.zig`
- `member_func.zig`
- `memcpy.zig`
- `memmove.zig`
- `memset.zig`
- `merge_error_sets.zig`
- `muladd.zig`
- `multiple_externs_with_conflicting_types.zig`
- `nan.zig`
- `null.zig`
- `packed-struct.zig`
- `packed-union.zig`
- `packed_struct_explicit_backing_int.zig`
- `popcount.zig`
- `prefetch.zig`
- `pub_enum.zig`
- `pub_enum/other.zig`
- `ref_var_in_if_after_if_2nd_switch_prong.zig`
- `reflection.zig`
- `return_address.zig`
- `saturating_arithmetic.zig`
- `select.zig`
- `shuffle.zig`
- `slice.zig`
- `slice_sentinel_comptime.zig`
- `src.zig`
- `struct_contains_null_ptr_itself.zig`
- `struct_contains_slice_of_itself.zig`
- `switch_loop.zig`
- `switch_on_captured_error.zig`
- `switch_prong_err_enum.zig`
- `switch_prong_implicit_cast.zig`
- `this.zig`
- `threadlocal.zig`
- `truncate.zig`
- `try.zig`
- `tuple.zig`
- `tuple_declarations.zig`
- `type_info.zig`
- `undefined.zig`
- `underscore.zig`
- `var_args.zig`
- `vector.zig`
- `wasm.zig`
- `widening.zig`
- `wrapping_arithmetic.zig`
- `x86_64.zig`
- `x86_64/access.zig`
- `x86_64/binary.zig`
- `x86_64/build.zig`
- `x86_64/cast.zig`
- `x86_64/math.zig`
- `x86_64/unary.zig`
- `zon.zig`
