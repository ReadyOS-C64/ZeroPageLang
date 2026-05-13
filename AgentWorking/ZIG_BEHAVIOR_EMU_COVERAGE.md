# Zig Behavior Emu Coverage

Source references:

- Pinned local release reference: `../zig64tooling/reference/zig-0.16.0/test/behavior`.
- RepoQL live upstream import: `github://ziglang/zig/test/behavior/**`.

Note: `github://ziglang/zig@0.16.0` was not an available remote branch/tag, so the pinned local checkout remains the exact release reference. RepoQL is still useful for broad upstream search and file inventory.

This file maps Zig's behavior-test themes onto the current Zig64 subset. "Covered" means there is pure host-emulated language coverage under `tests/fixtures/emu/lang/pass/` using only `test6502`. "Partially covered" means Zig64 supports a deliberately smaller slice. "Unsupported" means the feature is outside the current language subset and should stay rejected unless a future milestone explicitly adds it.

## Covered

- `basic.zig`: comments, empty functions, no-op calls, simple char literals, local mutation, local `const`, inferred scalar locals, scalar block expressions, scalar discard statements, simple globals, and multiline string comment-line behavior are covered by `lang/pass/basic.zig64`, `lang/pass/char_literals.zig64`, `lang/pass/local_consts.zig64`, `lang/pass/inferred_locals.zig64`, `lang/pass/block_expressions.zig64`, `lang/pass/discard_statements.zig64`, and `lang/pass/strings.zig64`.
- `bool.zig`: bool literals, storage, equality/inequality, params, returns, unary `!`, short-circuit `and`/`or`, bare bool conditions, stored comparison results, nested bool-return calls, short-circuit precedence, and bool-valued `if` expressions are covered by `lang/pass/bool.zig64`, `lang/pass/bool_short_circuit.zig64`, `lang/pass/conditions.zig64`, `lang/pass/comparisons.zig64`, `lang/pass/scalar_if_expressions.zig64`, `lang/pass/zig_behavior_parity_extra.zig64`, and `lang/pass/zig_behavior_control_extra.zig64`.
- `math.zig`: byte addition/subtraction, unsigned byte/word multiplication, unsigned bitwise masks, unsigned shifts, `+=`, `-=`, `*=`, bitwise/shift compound assignments, sequential assignment, byte wrap behavior, word-sized storage/assignment boundaries, `u16` carry/borrow/wraparound, low-16 multiplication wraparound, word params/returns, scalar equality/inequality, and unsigned ordered comparison boundaries are covered by `lang/pass/assignments.zig64`, `lang/pass/scalars.zig64`, `lang/pass/expressions.zig64`, `lang/pass/u16_math.zig64`, `lang/pass/multiplication.zig64`, `lang/pass/bitwise_shifts.zig64`, and `lang/pass/comparisons.zig64`.
- `bit_shifting.zig`: unsigned `u8`/`u16`/`usize` `<<` and `>>`, shifts by zero/one/several bits, byte-boundary crossing, full low-word fallout, runtime shift counts, shift compound assignments, and shift precedence are covered by `lang/pass/bitwise_shifts.zig64`.
- `if.zig`: then branch, else branch, nested if, direct `else if`, branch returns, bare bool conditions, negated bool conditions, comparison conditions, bool-return calls as conditions, scalar expression-valued `if`, and block expressions inside `if` branches are covered by `lang/pass/control_flow.zig64`, `lang/pass/control_flow_returns.zig64`, `lang/pass/conditions.zig64`, `lang/pass/zig_behavior_control_extra.zig64`, `lang/pass/else_if_syntax.zig64`, `lang/pass/scalar_if_expressions.zig64`, and `lang/pass/block_expressions.zig64`.
- `while.zig`: zero iterations, one iteration, multiple iterations, nested loops, `while (true)`, `break`, `continue`, helper-loop returns, zero-iteration helper returns, negated bool loop conditions, word comparison loop conditions, and block expressions that break from inside loops are covered by `lang/pass/control_flow.zig64`, `lang/pass/control_flow_returns.zig64`, `lang/pass/conditions.zig64`, `lang/pass/zig_behavior_control_extra.zig64`, and `lang/pass/block_expressions.zig64`.
- `call.zig`: no-arg calls, wider arity within the static-slot ABI, byte/word params, byte/word return values, call-as-return expressions, bool returns, nested calls, same-callee nested calls, ignored scalar-return calls with side effects, void calls, mutable params, caller-local isolation, local consts in helpers, inferred locals from calls, and calls inside scalar `if` expressions are covered by `lang/pass/functions.zig64`, `lang/pass/function_params_locals.zig64`, `lang/pass/u16_math.zig64`, `lang/pass/expressions.zig64`, `lang/pass/local_consts.zig64`, `lang/pass/inferred_locals.zig64`, `lang/pass/scalar_if_expressions.zig64`, `lang/pass/zig_behavior_parity_extra.zig64`, and `lang/pass/zig_behavior_control_extra.zig64`.
- `struct.zig`: simple struct declarations, fixed-field initializers, repeated instances, initializer values from locals/calls, field reads, bool/u8/char fields, and field use in expressions/branches are covered by `lang/pass/structs.zig64` and `lang/pass/struct_initializers.zig64`.
- `import.zig`: local `.zig64` module imports, duplicate imports of the same module, empty module imports, namespace constants, namespace functions, aliases, and dotted calls are covered by `lang/pass/modules.zig64` and `lang/pass/imports_extra.zig64`.
- `string_literals.zig`: module-scope byte strings, compile-time `++`, escapes, exact bytes, multiline strings, skipped comment lines inside multiline strings, and PETSCII default encoding are covered by `lang/pass/strings.zig64`.

## Partially Covered

- `array.zig`: fixed-size scalar arrays are covered for local `var`/`const` arrays, module-scope `const` arrays, `[N]T{ ... }`, `[_]T{ ... }`, destination-typed `.{ ... }`, `.len`, literal/runtime indexing, element mutation, compound element assignment, and scalar element use in calls/returns/control expressions by `lang/pass/arrays.zig64`. Slices, pointers, by-value array params/returns/copies, sentinel arrays, nested arrays, array concat/repetition, and non-scalar element arrays remain unsupported.
- `asm.zig`: Zig64 covers its own intentionally scoped 6502/6510 `asm { ... }` form, byte local/param references, writable byte params/locals, register/status restoration, and external `jsr` preservation in `lang/pass/inline_asm.zig64`. This is not Zig's full inline assembly model.
- `integer_literals.zig`: supported only as constants that fit current Zig64 scalar storage (`u8`, `i8`, `u16`, `i16`, `usize`) and byte-oriented expression lowering. Wider integers are negative-tested.
- `type.zig`: supported only for explicit scalar annotations, limited inferred scalar locals, and simple struct declarations. Type reflection, `@TypeOf`, comptime type values, and generic type behavior are unsupported.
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
- `bool_ordered_compare.zig64`: ordered comparison on `bool`.
- `signed_i8_ordered_compare.zig64`: ordered comparison on `i8`.
- `signed_i16_ordered_compare.zig64`: ordered comparison on `i16`.
- `integer_condition.zig64`: integer value used as an `if` condition.
- `chained_comparison.zig64`: chained comparison rejected by the Zig syntax front door.
- `logical_and.zig64`: non-bool `and` operand.
- `logical_or.zig64`: non-bool `or` operand.
- `logical_nested_non_bool.zig64`: nested non-bool operand inside boolean expression.
- `signed_i8_multiply.zig64` and `signed_i16_multiply.zig64`: signed multiplication remains deferred until signed arithmetic semantics are explicit.
- `bool_multiply.zig64`: bool multiplication is not numeric scalar math.
- `signed_i8_bitwise.zig64`, `signed_i16_bitwise.zig64`, `signed_i8_shift.zig64`, and `signed_i16_shift.zig64`: signed bitwise/shift behavior remains deferred until signed integer semantics and casts are explicit.
- `bool_bitwise.zig64` and `bool_shift.zig64`: bool values use boolean operators, not numeric bitwise/shift operators.
- `const_bitwise_assign.zig64` and `const_shift_assign.zig64`: immutable local scalar bindings cannot be mutated through compound bitwise/shift assignment.
- `oversized_byte_shift.zig64` and `oversized_word_shift.zig64`: literal shift counts must be smaller than the left operand width.
- `saturating_shift_left.zig64`, `shl_exact_builtin.zig64`, `shr_exact_builtin.zig64`, and `shl_with_overflow_builtin.zig64`: Zig exact/saturating/overflow shift forms remain out of scope.
- `clz_builtin.zig64`, `ctz_builtin.zig64`, and `cast_as.zig64`: bit-counting builtins and casts remain out of scope.
- `unknown_function.zig64`: unknown function call.
- `runtime_string_var.zig64`: runtime string variable shape.
- `old_variadic_console_print.zig64`: non-Zig-style formatter argument shape.
- `inline_asm_u16_local.zig64`: non-byte inline-asm local operand.
- `inline_asm_usize_param.zig64`: non-byte inline-asm parameter operand.
- `string_bad_escape.zig64`: unsupported string escape.
- `string_unicode_escape.zig64`: unsupported Unicode string escape.
- `char_escape.zig64`: escaped char literal.
- `char_unicode.zig64`: non-ASCII/Unicode char literal.
- `global_scalar_var.zig64`: mutable scalar global variable.
- `function_returning_string.zig64`: function returning string slice.
- `string_repeat.zig64`: `**` string/array repetition.
- `while_else.zig64`: `while ... else`.
- `labeled_break_continue.zig64`: labeled loop control.
- `const_assignment.zig64`, `const_add_assign.zig64`, `const_sub_assign.zig64`, and `const_mul_assign.zig64`: immutable local scalar bindings cannot be mutated.
- `inline_asm_const_operand.zig64`: local `const` is not accepted as an inline-asm `@name` operand.
- `inferred_string_local.zig64`: inferred string local.
- `inferred_struct_const.zig64`: inferred local `const` struct value.
- `inferred_oversized_integer.zig64`: inferred integer wider than `u16`.
- `top_level_scalar_const_reference.zig64`: top-level scalar constants remain unsupported.
- `standalone_block_scope.zig64`: standalone nested block scope.
- `if_expression_bool_numeric_branches.zig64`: scalar `if` expression with incompatible bool/numeric branch values.
- `if_expression_signed_unsigned_branches.zig64`: scalar `if` expression with mixed signed/unsigned branch values.
- `if_expression_non_bool_condition.zig64`: scalar `if` expression with a non-bool condition.
- `if_expression_string_branch.zig64`: string-valued `if` expression.
- `if_expression_struct_branch.zig64`: struct-valued `if` expression.
- `if_expression_payload_capture.zig64`: optional/error payload-capture `if` form.
- `block_expression_missing_break.zig64`: block expression with no matching break value.
- `block_expression_wrong_label.zig64`: labeled break value that targets no active block expression.
- `block_expression_bool_numeric_result.zig64`: block expression with incompatible bool/numeric result values.
- `block_expression_signed_unsigned_result.zig64`: block expression with mixed signed/unsigned result values.
- `block_expression_string_result.zig64`: string-valued block expression.
- `block_expression_struct_result.zig64`: struct-valued block expression.
- `discard_pointer.zig64`, `discard_tuple.zig64`, and `discard_string.zig64`: non-scalar discard statements.
- `comptime_block.zig64`: comptime block.
- `undefined_local.zig64`: `undefined` scalar local.
- `labeled_loop.zig64`: labeled loop and labeled break.
- `while_continue_expression.zig64`: `while (...) : (...)` continue expression.
- `void_parameter.zig64`: void value/parameter call shape.
- `struct_assignment.zig64`: by-value struct assignment.
- `struct_return.zig64`: by-value struct return.
- `divide_operator.zig64`, `remainder_operator.zig64`, `wrapping_add.zig64`, `wrapping_subtract.zig64`, `wrapping_multiply.zig64`, and `wrapping_mul_assign.zig64`: unsupported numeric operators and Zig wrapping arithmetic forms.
- `array_param.zig64`, `array_return.zig64`, and `array_assignment.zig64`: arrays are fixed storage in v1, not by-value ABI values.
- `array_slice.zig64`, `array_address_of.zig64`, `array_as_cast.zig64`, and `sentinel_array.zig64`: slices, pointers/address-of, array casts, and sentinel arrays remain unsupported.
- `array_concat.zig64` and `array_repeat.zig64`: array concat and repetition remain unsupported.
- `nested_array.zig64`, `array_struct_element.zig64`, and `array_string_element.zig64`: nested and non-scalar element arrays remain unsupported.
- `array_wrong_length.zig64`, `array_mixed_element_types.zig64`, `array_index_out_of_bounds.zig64`, and `array_too_large.zig64`: array literals and literal indexes must match the fixed scalar destination, and each array is limited to one 6502 indexed-addressing page.

## Runtime-Negative Coverage

Fixtures under `tests/fixtures/emu/lang/fail_runtime/` prove the host runner fails on assertion mismatches for byte, bool, word, string, and legacy memory expectations.

## Unsupported By Zig64 Subset

These Zig behavior areas remain out of scope for the current compiler subset: slices, pointers, optionals, errors/error unions, enums, unions, vectors, floats, comptime execution, generics, `anytype`, async/suspend, atomics, packed/extern layout, alignment/address-space features, reflection builtins, allocators, full stdlib behavior, peer type resolution, varargs, and runtime safety semantics beyond explicit `test6502` hooks. Full Zig array value semantics remain out of scope beyond Zig64's fixed scalar storage subset.

## Full Behavior File Sweep

RepoQL inventory found the upstream behavior files below. Classification is by Zig64's current subset, not by long-term desirability.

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

- `array.zig`: fixed scalar arrays, literals, `.len`, indexing, and element mutation are represented; slices, pointers, sentinel arrays, nested arrays, repetition/concat, and by-value array semantics are not.
- `byval_arg_var.zig`: static params/locals, mutable params, caller-local isolation, and by-value byte behavior are represented; pointer/address semantics are not.
- `fn.zig`: simple functions, void call statements, ignored return calls with side effects, helper locals, and scalar returns are represented; function pointers, comptime function values, and advanced calling forms are not.
- `globals.zig`: module-scope string constants are represented; mutable globals and non-string global variables are compile-negative boundaries.
- `integer-literal` themes spread through `basic.zig`, `math.zig`, and `truncate.zig`: only byte/word constants that fit current storage are covered.
- `namespace_depends_on_compile_var.zig`, `namespace_depends_on_compile_var/a.zig`, `namespace_depends_on_compile_var/b.zig`: simple local module namespaces are represented; compile-var-dependent namespace behavior is not.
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
- `cast.zig`
- `cast_int.zig`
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
- `enum.zig`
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
- `for.zig`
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
- `optional.zig`
- `packed-struct.zig`
- `packed-union.zig`
- `packed_struct_explicit_backing_int.zig`
- `pointers.zig`
- `popcount.zig`
- `prefetch.zig`
- `ptrcast.zig`
- `ptrfromint.zig`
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
- `switch.zig`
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
- `union.zig`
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
