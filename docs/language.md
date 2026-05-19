# Zag64 Language Notes

Zag64 uses `.zag64` files by convention, accepts `.z64` as a short alternate extension, and intentionally supports a restricted Zig-like subset.

Design rule: Zag64 source should be real Zig syntax wherever practical, then narrowed by Zag64 lowering and the 6502/C64 execution model. Ordinary value arguments should accept the supported expression grammar. Arguments that describe fixed C64 placement, machine addressing, or compile-time bytes may intentionally stay narrower, but those restrictions should be documented and tested.

Current accepted subset:

- `const c64 = @import("c64");`
- local modules with `const name = @import("file.zag64");` or `const name = @import("file.z64");`
- main-source compiler metadata with `pub const zag64_options = .{ ... };` or `const zag64_options = .{ ... };`
- main-source dynamic-module metadata with `pub const zag64_module = .{ ... };` or `const zag64_module = .{ ... };`
- module-scope string constants with `const name = "text";`
- module-scope fixed scalar array constants with `const name = [_]u8{ ... };` or `const name: [N]u16 = .{ ... };`
- top-level byte enum declarations with `const Name = enum(u8) { tag = 0, next };`
- top-level fixed-layout struct declarations with scalar, enum, fixed array, or nested supported struct fields
- top-level tagged unions with `const Name = union(enum) { none, key: u8, cell: Cell };`
- scalar pointers with `*T` and `*volatile T` where `T` is a scalar or `enum(u8)`, plus nonvolatile `*Struct` for supported flattened structs
- many-item pointers with `[*]T` and `[*]volatile T` where `T` is a scalar or `enum(u8)`
- integer-to-pointer MMIO bindings with typed `@ptrFromInt(addr)` and pointer-to-integer observation with `@intFromPtr(ptr)`
- limited scalar and exact-pointer type annotations with `@as(T, expr)`
- narrow optionals with `?T`, `null`, optional assignment/params/returns/fields for scalar, enum, and supported pointer payloads
- compile-time string concatenation with `const name = "hello, " ++ "world";`
- explicit byte string contexts with `c64.string.petscii("text")` and `c64.string.ascii("text")`
- PETSCII control byte constants such as `c64.petscii.clear`, `home`, `return`, `reverse_on`, and color controls
- PETSCII keyboard/control comparison constants such as `c64.key.none`, `space`, `return_`, cursor keys, edit keys, function keys, reverse controls, and color controls
- `fn name(params...) ReturnType` and `export fn main() void`
- function calls with positional scalar or supported struct arguments, including nested call expressions in argument lists
- return values for `u8`, `bool`, `u16`, `i16`, `usize`, `enum(u8)`, and supported struct functions
- `var name: u8 = expression;`
- `var name: bool = expression;`
- `var name: i8 = integer;`
- `var name: u16 = expression;`
- `var name: i16 = expression;`
- `var name: usize = expression;`
- `var name = scalar_expression;`
- `const name: scalar_type = expression;`
- `const name = scalar_expression;`
- local fixed scalar arrays such as `var table: [4]u8 = .{ 1, 2, 3, 4 };`
- local fixed scalar array constants such as `const table = [_]u16{ 256, 511 };`
- fixed enum arrays such as `var board: [9]Cell = .{ .empty, .x, .o, ... };`
- fixed arrays of supported structs such as `var points: [3]Point = .{ Point{ .x = 1 }, ... };`
- fixed array reads with `array[index]`
- fixed array length with `array.len`
- fixed array element mutation with `array[index] = expression;` and supported compound assignments
- address-of for mutable scalar storage, literal-index array elements, mutable struct storage, and mutable nested struct fields, such as `&value`, `&table[2]`, `&game`, and `&game.board`
- pointer loads/stores with `ptr.*` and `ptr.* = expression;`, and auto-deref field paths such as `game_ptr.board.cells[i]`
- many-item pointer indexing with `ptr[index]` and `ptr[index] = expression;`
- fixed-capacity mutable strings with `var name = c64.string.buffer(capacity);`
- flattened struct-like records through `const Name = struct { field: u8, ... };` and `var value = Name{ .field = ... };`, including nested supported structs and fixed array fields
- exact-type struct copies, params, and returns for supported flattened structs
- `name += expression;`
- `name -= expression;`
- `name *= expression;`
- `name &= expression;`
- `name |= expression;`
- `name ^= expression;`
- `name <<= expression;`
- `name >>= expression;`
- `name = expression;`
- `_ = scalar_expression;`
- `string_buffer = string_part ++ string_part;`
- `while (condition) { ... }`
- `for (array) |item| { ... }`
- `for (array, 0..) |item, index| { ... }`
- `for (0..N) |index| { ... }`
- `switch (scalar) { selector => { ... }, else => { ... } }`
- switch payload captures for scalar operands, such as `switch (x) { 1 => |v| { ... }, else => { ... } }`
- optional switches such as `switch (maybe) { null => ..., else => |value| ... }`
- tagged-union switches such as `switch (event) { .key => |key| ..., .none => ... }`
- `break;`
- `continue;`
- `if (condition) { ... } else if (condition) { ... } else { ... }`
- scalar expression-valued `if`: `const value = if (condition) yes_expr else no_expr;`
- scalar expression-valued `switch`: `const value = switch (scalar) { selector => value_expr, else => fallback_expr };`
- limited scalar block expressions: `const value = blk: { break :blk scalar_expr; };`
- string literals and single-character literals
- binary arithmetic: `+`, `-`, `*`
- unsigned bitwise operators: `&`, `|`, `^`, unary `~`
- unsigned shift operators: `<<`, `>>`
- scalar comparisons: `==`, `!=`, `<`, `<=`, `>`, `>=`
- unary boolean not: `!condition`
- short-circuit boolean operators: `and`, `or`
- `c64.vic.border = value;`
- `c64.screen.clear();`
- `c64.screen.putsAt(x, y, "TEXT");`
- `c64.screen.putAt(x, y, value);`
- `c64.screen.putAt(base + u8_value, y, value);`
- `c64.screen.hexAt(x, y, value);`
- `c64.screen.hex16At(x, y, value);`
- `c64.console.clear();`
- `c64.console.print("hello {s}\n", .{"world"});`
- `c64.console.print("{s}\n", .{string_constant});`
- `c64.console.puts(string_constant);`
- `c64.kernal.puts(string_constant);`
- `c64.kernal.setName(string_constant);`
- `c64.string.clear(string_buffer);`
- `c64.string.append(string_buffer, string_part ++ string_part);`
- `c64.console.print("value {x} addr {x16}\n", .{ byte_value, word_value });`
- `c64.keyboard.readPetscii();`
- `c64.keyboard.waitPetscii();`
- `c64.time.sleepTicks(ticks);`
- inline 6502/6510 assembly blocks with `asm { ... }`
- `c64.time.sleepFrames(frames);`
- test-only host emulation hooks through `const test6502 = @import("test6502");`

Supported scalar values are currently `bool`, `u8`, `i8`, `u16`, `i16`, and `usize`. Word-sized values use the same simple expression grammar as byte values for initialization, assignment, `+=`, `-=`, `*=`, `&=`, `|=`, `^=`, `<<=`, `>>=`, `+`, `-`, `*`, unsigned bitwise/shift expressions, params, returns, and `test6502.expectEqualU16`. Local `const` is immutable Zag64 scalar storage, not a full Zig comptime constant model. Inferred local `var` and `const` bindings are limited to scalar expressions: bool expressions infer `bool`, char literals infer `u8`, integer literals infer `u8` through `255` and `u16` through `65535`, calls infer from return type, identifiers infer from their binding, field paths infer their declared scalar or enum type, scalar `if` and block expressions infer from compatible result types, and arithmetic follows the current expression type rules. Bare integer literals do not infer signed types; `i8`/`i16` inference only comes from an already typed signed value such as a function return or existing binding. `*` and `*=` are supported for unsigned scalar math on `u8`, `u16`, and `usize`; byte contexts keep the low byte, and word contexts keep the low 16 bits. Signed `i8`/`i16` multiplication is intentionally rejected until signed arithmetic has an explicit semantic/codegen pass.

`@as(T, expr)` is supported as a narrow Zig-shaped type annotation over existing Zag64 storage. `T` may be `bool`, `u8`, `i8`, `u16`, `i16`, `usize`, a matching supported `enum(u8)`, or the exact same supported pointer type. Numeric literal casts must fit the target storage, so `@as(u8, 255)` is accepted and `@as(u8, 256)` is rejected. Non-literal unsigned scalar widening such as `u8` to `u16`/`usize` is accepted; runtime narrowing, signed reinterpretation, bool/integer casts, raw integer-to-enum casts, enum-to-integer casts, pointer child/volatile conversion, aggregate casts, string/slice casts, `@ptrCast`, `@bitCast`, `@truncate`, `@intCast`, `@enumFromInt`, and `@intFromEnum` remain unsupported. Exact pointer `@as` is a no-op annotation, not pointer reinterpretation.

Layout comptime is intentionally narrow and target-layout-only. `@sizeOf(T)`, `@alignOf(T)`, and `@offsetOf(T, "field.path")` are supported as compile-time scalar expressions over the current Zag64 ABI. `@sizeOf` reports flattened static storage bytes for supported scalars, enums, arrays, structs, optionals, pointers, and narrow `union(enum)` values. `@alignOf` currently returns `1` for every supported type because the 6502 static-storage ABI is byte-aligned. `@offsetOf` reports flattened byte offsets through supported nested structs, including paths such as `"header.word"`. Array lengths may use integer literals plus `@sizeOf`/`@alignOf`/`@offsetOf` with `+`, `-`, `*`, and parentheses. Runtime values, local constants, full `comptime`, `@TypeOf`, reflection, and target-function execution remain unsupported in compile-time contexts.

`enum(u8)` declarations create named one-byte tag types. Explicit tag values must fit in a byte; omitted tags continue from the previous value starting at zero. Enum values can be written as `Cell.x`, or as context-typed `.x` when the destination enum is known, such as assignment to a `Cell`, function argument passing, enum arrays, enum `if`/`switch` results, and struct fields. Enums support storage, params, returns, `==`/`!=`, `if`/block results, and scalar `switch` selectors through their tag bytes. Zag64 rejects non-`u8` enum backing, duplicate tag names or values, unknown tags, raw integer-to-enum assignment, enum reflection/casts, payloads, methods, and comparing different enum types.

`union(enum)` declarations create a narrow tagged-union value with an implicit byte tag and a fixed payload area large enough for the widest supported payload. Payload fields may be scalar values, `enum(u8)` values, or exact supported pointer types such as `*Game`; payloadless fields use `{}` in explicit literals. Union locals, params, returns, assignment, and copies are supported for the exact same union type. Literals may use `Event{ .key = code }`, `Event{ .none = {} }`, or destination-typed `.{ .cell = .x }`. Switching on a union supports tag selectors such as `.key`, payload captures for payload-bearing prongs, and payloadless prongs such as `.none`. Payload captures are read-only copies and are the only supported way to observe a union payload. Expression-valued union switches may return supported scalar, enum, or pointer values. Zag64 rejects union fields inside structs, arrays of unions, payload field access outside `switch`, union comparison, non-`union(enum)` forms, struct/string/array payloads, union reflection/casts, and full Zig union/comptime behavior.

Fixed-size arrays are supported for scalar, enum, and supported struct elements: `[N]bool`, `[N]u8`, `[N]i8`, `[N]u16`, `[N]i16`, `[N]usize`, `[N]EnumName`, and `[N]StructName` where the struct has a known flattened layout. Literals may use `[N]T{ ... }`, `[_]T{ ... }`, or `.{ ... }` when the destination type is explicit. Local `var` and `const` arrays are lowered as function-static storage, and module-scope `const` arrays are emitted as compile-time byte tables. Enum arrays store tag bytes. Struct arrays store array-of-records bytes: every element contains the flattened struct fields in declaration order, including scalar, enum, word, fixed-array, and nested-struct fields.

For scalar and enum arrays, `array[index]` works anywhere an expression of the element type is accepted, including local init, assignment, return, call args, scalar `if`/block expressions, comparisons, switches, and `test6502.expectEqual*`. For struct arrays, field paths through the indexed element are supported, such as `points[i].x`, `moves[i].cell`, and `rows[i].weight`; scalar/enum/word fields can be read in expression positions and assigned through mutable array storage. `array.len` is a `usize` scalar value. Scalar/enum element assignments and compound assignments are supported when the element type supports the operator. Struct array elements are not standalone by-value expressions in v1; use indexed field paths.

Array v1 intentionally prioritizes C64-useful lookup tables and small mutable buffers over full Zig array semantics. Array params, array returns, by-value array assignment/copies, slices, sentinel arrays, nested arrays, arrays of strings/unions, array concat, array repetition, and runtime bounds checks remain unsupported. Literal out-of-bounds indices are compile errors. Runtime indices lower unchecked. Address-of is supported only for mutable literal-index scalar/enum elements such as `&table[2]`; runtime-index element addresses and struct element addresses are still rejected, but fixed-address tables can now use explicit many-item pointers. Each fixed array is currently limited to 255 bytes of storage. Compile-time array lengths are limited to literal/layout arithmetic, not runtime values or general comptime constants.

Struct declarations are flattened fixed storage with a limited value surface. Supported fields are scalar types, `enum(u8)` types, fixed scalar/enum arrays, and nested supported structs. Local `var` and `const` struct initializers may nest struct and array literals. Field paths flatten to storage labels, so `game.board.cells[i]`, `game.history[i]`, `game.move_count`, and `game.board.cells.len` are accepted. Fields under a local `const` struct are immutable.

Same-type struct copies, struct params, and struct returns are supported by copying every flattened field. For example, `var b: Board = a;`, `game2 = game1;`, `fn score(board: Board) u8`, and `fn newGame() Game` are accepted when both sides name the exact same supported struct type. Struct literals can initialize locals, params, returns, and fixed arrays of the exact struct type when the destination type is explicit. This is still the static-slot ABI: copies are byte-for-byte movement between compiler-owned slots, not stack objects or full Zig value lifetime semantics. Zag64 intentionally rejects layout-compatible conversion between different struct names, slices, arrays of unions/strings, struct comparison, struct-valued `if`/`switch`/block expressions, field access on temporary struct returns such as `makeGame().board`, struct methods, and full reflection/comptime struct behavior.

Pointer v1 is deliberately storage-focused. `*T`, `*volatile T`, `[*]T`, and `[*]volatile T` are supported when `T` is `bool`, `u8`, `i8`, `u16`, `i16`, `usize`, or a supported `enum(u8)`. Nonvolatile single-item pointers are also supported for flattened struct types such as `*Game`. Pointer values are word-sized and can be stored in locals/params/returns, passed to helpers, observed with `@intFromPtr`, and created from integers with typed `@ptrFromInt(addr)` for scalar and enum pointer types. Single-item scalar pointers use `ptr.*`; many-item pointers use `ptr[index]`.

Struct pointers use Zig-style auto-deref field access. If `game: *Game`, source can read and write `game.move_count`, `game.board.cells[i]`, `game.history[game.move_count]`, and `game.board.cells.len` without writing `game.*.field`. Compound assignments work on supported scalar, enum, word, and array-element field paths. Address-of is accepted for mutable struct storage and mutable nested struct fields, so `&game` and `&game.board` can feed in-place helpers. Struct-valued field copies through pointers, explicit `ptr.*.field` syntax, `@ptrFromInt(*Game)`, `*volatile Game`, `[*]Game`, pointer-to-array/string/pointer, pointer comparison/arithmetic, and address-of temporaries remain unsupported.

Many-item pointer indexing is intended for fixed-address C64 memory and table-like storage. Index expressions must be unsigned scalar values; runtime indexes are unchecked. Byte and enum elements load/store one byte. Word-sized elements load/store low byte at offset `index * 2` and high byte at the next address. Element assignments and compound assignments are supported when the element type already supports the operator. `[*]volatile T` emits an actual load or store for each source indexed access, which is useful for screen/color RAM and MMIO-like locations.

Address-of currently targets mutable scalar storage, mutable fixed-array elements with literal indexes, mutable struct storage, and mutable nested struct fields. Local `const` storage, module constants, whole arrays, strings, runtime-index array elements, pointer-to-pointer, pointer arithmetic, pointer comparison, pointer `.len`, pointer captures, slices, array-to-pointer decay, and address-of temporaries remain unsupported. `volatile` does not add a separate C64 memory model; it is a source-level promise that the pointer is used for MMIO-like loads/stores.

`for` loops are supported as statement-only fixed iteration over the storage model above. `for (array) |item|` copies each scalar element into a read-only payload slot. `for (array, 0..) |item, index|` also exposes a `usize` index, and `for (0..N) |index|` counts from zero to a byte-sized literal or fixed-array `.len`. `_` may be used to discard a payload or index. `break` and `continue` work inside `for`, including nested loops; `continue` jumps to the loop increment. Payloads are scalar copies, not references, so mutating an array during iteration must use the captured index and `array[index] = ...`. Because Zag64 locals still use function-static slots, v1 does not provide full Zig lexical shadowing for repeated payload names in one function. `for` expressions, `for ... else`, pointer captures such as `|*item|`, slices, strings-as-arrays, arbitrary zip iteration, nonzero/runtime range starts, and runtime safety checks remain unsupported.

Scalar `switch` is supported as both statement control flow and scalar expression control flow over `bool`, `u8`, `i8`, `u16`, `i16`, `usize`, and `enum(u8)` values. Selectors must be compile-time scalar constants: integer literals, bool literals, char literals, PETSCII/control constants such as `c64.key.return_`, enum tags such as `Cell.x` or context-typed `.x`, comma-separated selector lists, or inclusive unsigned numeric ranges such as `1...4`. Integer and enum switches require an `else` prong in v1. Bool switches may either cover both `true` and `false` or provide `else`. Expression-valued switch prongs may return compatible scalar or matching enum values, including scalar block expressions. The switch operand is evaluated once into compiler-owned scratch storage and prongs are tested in source order. Scalar payload captures bind a read-only copy of that already-evaluated operand, so `switch (x) { 1...3 => |v| v + 1, else => 0 }` does not re-evaluate `x`. Zag64 intentionally rejects pointer captures, payload mutation, switch loops, labeled switch, type/error switches, non-scalar switch results, missing integer/enum `else`, duplicate or overlapping selectors, signed/bool/enum ranges, and non-constant selectors.

Optionals are supported for a narrow storage-focused subset: `?bool`, `?u8`, `?i8`, `?u16`, `?i16`, `?usize`, `?EnumName`, and exact supported pointer types such as `?*Game`. Scalar and enum optionals store a present byte followed by payload bytes. Optional pointers use `$0000` as `null` and otherwise store the pointer word directly. `null`, assignment, params, returns, struct fields, `maybe == null`, `maybe != null`, `if (maybe) |value| { ... } else { ... }`, and `switch (maybe) { null => ..., else => |value| ... }` are supported. The capture is a read-only scalar/pointer copy materialized once from the optional condition. Optional switches must include `else`; an `else` payload capture is accepted only when a separate `null` prong handles the null case. `orelse`, `.?`, optional-to-optional comparison, optional arrays, and payload mutation remain unsupported. Because `$0000` is reserved for optional-pointer null, ordinary Zag64/C64 user object pointers should not rely on `$0000` as a meaningful object address; ultra-low-level code that truly needs zero-page address `$0000` should use a non-optional pointer plus a separate flag.

Bitwise `&`, `|`, `^`, unary `~`, shifts `<<`/`>>`, and their compound assignments are supported for unsigned `u8`, `u16`, and `usize` scalar expressions. Bitwise binary results widen like current unsigned arithmetic: `usize` if either side is `usize`, `u16` if either side is word-sized, otherwise `u8`. Unary `~` keeps the operand width. Shift results keep the left operand type; literal shift counts must be smaller than the left operand width, while runtime counts loop and naturally become zero after all bits shift out. Signed `i8`/`i16` bitwise and shift operators are intentionally rejected until Zag64 has explicit signed integer semantics and casts. Operator precedence follows Zig-shaped expression expectations: unary `!`/`~`, then `*`, then `+`/`-`, then shifts, `&`, `^`, `|`, comparisons, `and`, and `or`.

Comparisons produce `bool` values and may be used anywhere the current expression grammar is accepted, including variable initialization, assignment, returns, call arguments, `if`, `else if`, `while`, and `test6502.expectEqualBool`. Equality and inequality are supported for all current scalar types. Ordered comparisons are supported for `u8`, `u16`, and `usize`; ordered `i8`/`i16` comparisons are intentionally rejected until signed ordering has an explicit semantic/codegen pass. `and` and `or` require bool operands and short-circuit like Zig: the right-hand side is skipped when the left-hand side determines the result. Scalar expression-valued `if` requires a bool condition and an `else` branch. Branch results may be compatible `bool`, unsigned byte/word scalar values, `usize`, or matching signed types from already typed sources. Scalar block expressions require a label and at least one matching `break :label scalar_expr`; their statement bodies reuse the current Zag64 statement subset. Block locals are still lowered to function-static slots, so block expressions are source-shaped Zig convenience, not full lexical scope, shadowing, or comptime semantics. Zag64 intentionally rejects string/struct block results, optional/error payload captures, standalone block scopes, pointer/tuple/string discards, and mixed signed/unsigned result values until the compiler has a richer semantic model and peer type resolution. Zag64 structs are lowered as fixed byte fields, not heap objects or Zig runtime values. Hex screen output is a debug/verification-oriented micro-library helper so examples can prove their values visibly in VICE.

`c64.console.print` is the first stream-style output path. It follows Zig's formatter shape: the first argument is a comptime string literal and format arguments live in an anonymous tuple literal such as `.{value}` or `.{ a, b }`. It keeps an internal cursor, handles `\n`, wraps at column 40, and scrolls when the cursor advances past the bottom row. Current formatting intentionally supports only the subset needed by early examples: literal strings, `{s}` for compile-time string literal arguments, `{x}` for byte expressions, and `{x16}` for word values.

Module-scope Zag64 string constants are encoded at compile time as fixed-length 8-bit byte tables. Plain string literals default to PETSCII for C64-visible text: lowercase ASCII source text is normalized to uppercase PETSCII for now, `\n`/`\r` encode as PETSCII carriage return `$0d`, and `\xNN` inserts an exact byte. Zag64 rejects Unicode escapes such as `\u{...}` because strings are intentionally 8-bit only.

Use `c64.string.petscii("...")` to make PETSCII intent explicit, or `c64.string.ascii("...")` for ASCII proxy bytes that preserve lowercase and use LF `$0a` for `\n`. Simple Zig multiline string literals are supported in these contexts; PETSCII multiline strings join lines with `$0d`, while ASCII proxy multiline strings join lines with `$0a`.

PETSCII control constants such as `c64.petscii.clear`, `home`, `return`, `reverse_on`, `reverse_off`, cursor controls, edit controls, and common color controls are compile-time byte fragments. They can be used in `++`, string assignment, and `c64.string.append` expressions without emitting extra labels or runtime code. `c64.petscii.return` is accepted as a Zag64 source convenience even though `return` is a Zig keyword.

Keyboard input is PETSCII/control-code centered. `c64.keyboard.readPetscii()` is a nonblocking scalar expression that lowers to KERNAL `GETIN` (`JSR $FFE4`) and returns the next buffered PETSCII key byte in `A`, or `0` when no key is available. `c64.keyboard.waitPetscii()` is a blocking single-thread helper that waits for one nonzero PETSCII byte, then waits until `GETIN` returns `0` before returning the saved byte; this gives simple programs a discrete buffered keypress shape. The helper is not a physical keyboard-matrix key-up detector, and key repeat/buffer behavior still follows the C64/KERNAL model. Use `c64.key.*` scalar constants for comparisons such as `c64.key.return_`, `cursor_down`, `delete`, `insert`, `space`, `f1` through `f8`, and color/control codes. These constants are scalar bytes and do not emit string labels.

Zag64 does not append a NUL terminator by default. This matches the C64 KERNAL `SETNAM` convention, where filename strings are passed as pointer plus length.

String `++` is supported for compile-time constants made from string literals and earlier module-scope string constants. Mutable strings use explicit fixed-capacity buffers because the C64 target has no default heap. A buffer tracks one byte of current length plus a static PETSCII data area, and `c64.string.append`/string assignment append bytes until capacity is reached. String buffers can be printed with `c64.console.puts`, passed to `c64.kernal.puts`, and passed to `c64.kernal.setName`.

Sentinel strings, slices such as `[]const u8`, implicit/default heap allocation, and Unicode/UTF-8 string semantics remain unsupported.

`c64.time.sleepFrames` waits for raster frame boundaries using `$d012`; `sleepFrames(30)` is roughly half a second on NTSC and a bit over half a second on PAL.

Source is first parsed with Zig's own parser (`std.zig.Ast.parse`). Zag64 lowering then rejects valid Zig syntax that is outside this subset.

`zag64_options` can select `.frame = .stack` for leaf `export fn main`, for non-exported stack helpers called from static code, for stack functions that call scalar static helpers, and for stack functions that call non-exported scalar stack helpers. Self-recursive and mutually recursive stack calls are supported within the scalar subset, with checked Zag64 software-stack overflow trapping. This uses the Zag64 software stack in normal C64 RAM, configured through `.stack = .{ .base, .size, .zp }`, and remains intentionally separate from the 6502 hardware stack. Stack functions cannot call C64 helper/runtime APIs yet, except test-only `test6502` hooks and direct supported MMIO field assignment. Bridge call arguments cannot contain nested user calls in this slice. Aggregate locals, aggregate params/returns across stack bridges, optionals, unions, arrays, and mutable string buffers remain unsupported under `.stack` until later ABI slices. Use the default `.static` frame policy for normal programs and helpers unless a scalar helper needs call-lifetime storage.

`const z64 = @import("z64");` exposes Zag64-specific runtime modules. Raw REU helpers under `z64.reu` are `present`, `copyC64ToReu`, `copyReuToC64`, `swap`, `compare`, and `fill`. REU addresses for raw helpers must be literal integers in `0..0x00ff_ffff`; Zag64 does not yet expose general user-level `u24` values. Literal transfer length `0` is rejected for now because real 17xx hardware treats that as a 64K transfer. REU memory is not ordinary near RAM, so source code cannot convert a REU address into a `*T` or dereference it directly.

The first far-memory allocator surface is `z64.reu.heap("name")`, configured through main-source `zag64_options.reu.heaps`. Only `.kind = .arena` is supported. `allocBytes(len)` returns `?FarBytes`, but `FarBytes` is compiler-known and intentionally not user-namable. It can only be captured from the optional result and passed to `z64.reu.copyFromC64(far, c64_addr, len)`, `z64.reu.copyToC64(far, c64_addr, len)`, or `z64.reu.view(StructType, far, count)`. Far handles cannot be dereferenced, indexed, assigned to near pointer types, converted with pointer builtins, freed through near heaps, or used as slices. Zag64 still has no public `u24` value type; the far handle is an internal payload carried by optional/copy semantics only. Runtime `len == 0` and OOM return `null`; literal length `0` is still a compile error. Runtime copy lengths larger than the original far allocation are invalid behavior.

`z64.reu.view(StructType, far, count)` creates an opaque typed far storage view over an existing `FarBytes` allocation. `StructType` must be a supported fixed-layout struct with scalar, enum, word, nested supported struct, or fixed scalar/enum array fields. Pointer, optional, union, string, array-of-struct, and unsupported aggregate fields are rejected. `count` is compile-time and limited to `1..255`. A view exposes only `.len`, `get(index)`, and `set(index, value)`. `get` returns one exact `StructType` record by copying it through a runtime C64 staging buffer; `set` copies one exact `StructType` record into REU. Far views cannot be directly indexed, dereferenced, cast, passed as near pointers, used in `.stack` functions, or treated as public `FarPtr(T)`/`FarSlice(T)` values. Literal out-of-range indexes fail at compile time; runtime indexes are unchecked in this slice.

`FarView.materialize("heap")` copies the whole far view into a configured named near arena heap and returns `?NearView(T)`. `FarView.materializeRange("heap", start, count)` copies a subrange; `count` must be compile-time in `1..255`, while `start` may be a supported unsigned scalar expression. Literal out-of-bounds ranges are compile errors, and runtime out-of-bounds range materialization returns `null` without allocating. Fixed heaps are rejected for materialization. `NearView(T)` is compiler-known and opaque, not user-namable, and exposes only `.len`, `get(index)`, and `set(index, value)`. Near view `get`/`set` operate on ordinary C64 RAM and do not invoke REU transfers; `FarView.flush(local)` copies a whole compatible near view back to REU, and `FarView.flushRange(start, local)` copies exactly `local.len * @sizeOf(T)` bytes back at the selected far index. Runtime out-of-bounds `flushRange` remains invalid behavior in this slice. The materialized storage is owned by the selected near heap, so source code must explicitly reset or manage that heap. Direct near-view indexing, dereference, pointer casts, `@intFromPtr`, and near heap `free(local)` are rejected.

The same `z64` module now exposes named near-RAM heaps with `z64.heap("name")`. Heaps are configured in main-source `zag64_options.heaps` with explicit C64 RAM regions and either `.kind = .arena` or `.kind = .fixed`. Fixed heaps require `.block = N`, where `N >= 2`, fits in the region, and evenly divides the region. Free-list, far REU, slices, and typed allocators are future slices. `allocBytes(len)` accepts a supported unsigned scalar byte count and returns `?[*]u8`, where `null` means out of memory, a runtime length of zero, or for fixed heaps a runtime length larger than the configured block. A literal length of `0` is a compile error. `reset()` restores an arena cursor or resets a fixed pool's cursor/free list. `free(ptr)` is supported only on fixed heaps and links the block into that heap's free list using the freed block's first two bytes. Wrong-heap pointers, unaligned pointers, double frees, non-heap pointers, and freeing null are invalid behavior in this slice and are not runtime-checked. Returned heap pointers are ordinary near C64 addresses and may be indexed as `[*]u8`; no hidden allocation is performed for strings, arrays, structs, function calls, or library helpers. Heap APIs are rejected inside `.stack` functions in this slice.

`zag64_module` is the first metadata-only dynamic-module declaration. It is accepted only in the main compiled source for now; imported files with their own module declarations are rejected until separately compiled modules exist. The supported shape is:

```zig
pub const zag64_module = .{
    .id = "enemy_ai",
    .abi = 1,
    .flags = .{},
    .exports = .{ .tick = tick },
    .deps = .{ "math" },
};
```

The `.id`, dependency ids, and export names must be lowercase ASCII identifiers with optional `_`, `-`, and digits after the first character. Dependency ids must be unique and cannot equal the current module id when a registry plan is requested. Dependency declaration order is ABI-visible: JSON and binary sidecars assign stable zero-based dependency ordinals in source order, even though executable loader APIs still require `.deps` to be empty until a resolver exists. `.abi` must be the compile-time integer `1`. `.flags` must be empty in this slice. `.exports` maps public names to existing concrete function identifiers and writes inspectable `out.prg.z64mod.json` and `out.prg.z64mod` sidecars next to the PRG. Export declaration order is ABI-visible: Zag64 assigns stable zero-based ordinals in that order, and the generated jump table uses the same order. Exported functions and the module-local helpers reachable from them must use the scalar Zag64 software-stack ABI and scalar params/returns; static-frame-only helpers, aggregates, optionals, unions, arrays, mutable strings, far handles, far views, near views, heap-owned opaque values, runtime/C64 helper calls, inline asm, generic/comptime-only declarations, and unknown symbols are rejected.

Module-export call graphs may take addresses only in narrow compiler-described forms. The currently supported address-taking case is `@intFromPtr(&module_rodata_array[index])` for immutable module-scope scalar or enum array elements, where `index` is a literal in range. Zag64 emits separate `lo8` and `hi8` relocation records for the generated `#<label+addend` and `#>label+addend` operands. Addresses of locals, function static-frame slots, mutable string buffers, compiler/runtime scratch, heap state, far/near opaque handles, and labels outside the selected module payload are rejected instead of silently omitted from the sidecar. Sidecar relocation records are compiler metadata only: there is still no relocation patching, REU module cache, loader registry, disk IO, or callable dynamic export path yet.

Future module loader regions are declared with `zag64_options.modules`:

```zig
pub const zag64_options = .{
    .modules = .{
        .load_window = .{ .addr = 0xa000, .size = 0x1000 },
        .reu_cache = .{ .addr = 0x020000, .size = 0x010000 },
        .disk_staging = .{ .addr = 0x9000, .size = 0x0800 },
        .registry = .{ .capacity = 3 },
        .disk_manifest = .{
            .current = "enemyrt",
            .deps = .{
                .math_core = "mathcore",
                .pathing = "pathing",
            },
        },
        .dependency_graph = .{
            .math_core = .{ .deps = .{ .fixed_math } },
            .pathing = .{ .deps = .{} },
            .fixed_math = .{ .deps = .{} },
        },
    },
};
```

`.load_window` must be page-aligned, page-sized, nonzero, fit C64 RAM, and avoid low memory, IO, the generated PRG, the configured Zag64 software stack, and near heaps. BASIC/KERNAL-ROM-under-RAM ranges are allowed as future banking contracts, but this slice emits no banking code. `.reu_cache` must be page-aligned, nonzero, fit the 16 MB REU address space, and avoid configured REU heaps. Optional `.disk_staging` is a page-aligned C64 RAM buffer used by `z64.module.loadFromDisk`, startup `.preload`, explicit-call `.on_demand` loading, dependency disk loading, and explicit dependency graph loading; it must be nonzero, fit C64 RAM, avoid low memory, IO, the generated PRG, the software stack, near heaps, and the load window. Optional `.registry = .{ .capacity = N }` declares the multi-module registry shape. `capacity` must be a compile-time integer in `1..255` and must fit row `0` for the current module plus every planned dependency-graph row when `.modules.dependency_graph` is present, or direct dependencies otherwise. When present with `zag64_module`, sidecars record row `0` as the current module, direct dependency rows in dependency-ordinal order, and, for graph metadata, transitive-only rows after the direct rows in first-seen graph order. Optional `.dependency_graph` is keyed by enum-literal dependency ids, each node has `.deps = .{ ... }`, every direct dependency must have a node, every edge must target a known node, self-dependencies and cycles are rejected, and sidecars record graph rows plus row-to-row edges. With graph metadata, `.disk_manifest.deps` must contain exactly one filename for every graph node, not only direct `zag64_module.deps`; output order still follows the deterministic row order rather than field-sort order. When `.registry` and `.disk_manifest` are both present, generated target code that needs registry observation emits runtime-owned loaded/refcount bytes for every planned row, plus per-row comments/constants for role, dependency ordinal, manifest filename, planned REU cache slot, and shared load-window size. The configured REU cache must be large enough for `capacity * load_window.size`. Dependency rows start unloaded, and `z64.module.loadDependency("dep_id")` can populate a direct dependency row's planned REU cache slot from the manifest filename. `z64.module.loadDependencyGraph("dep_id")` can explicitly load the requested direct dependency plus its graph prerequisites into their planned REU cache slots in topological order, with rollback if a later row fails. The graph loader still does not activate transitive rows into the C64 load window, resolve dependency exports, or make transitive rows callable. Optional `.modules.state.current` declares the current module's mutable-state snapshot plan, and `.modules.state.deps` can declare dependency snapshot plans keyed by dependency id. State modes use the same rules everywhere: `.mode = .discard_on_unload` accepts no ranges, while `.mode = .persist_in_reu` requires one or more nonzero, non-overlapping `{ .offset, .size }` ranges relative to the C64 load window. The REU cache must have one current snapshot slot plus one dependency snapshot slot per declared dependency after the planned registry rows whenever any state entry persists. Runtime save/restore is byte-range based: current-module unload, current-module reactivation, dependency activation, and active dependency unload save the active row's configured ranges before the shared C64 load window is overwritten or callability is cleared; current and dependency activation restore that row's saved ranges after payload copy and relocation patches. Dependency state uses deterministic dependency-ordinal snapshot slots and saved flags such as `zag64_module_state_dep1_saved`. `.modules.policy.current` may select `.mode = .manual`, `.mode = .preload`, or `.mode = .on_demand`; preload and on-demand require `.filename` and use the generated disk payload path. Preload runs before `main`; on-demand runs only at explicit `z64.module.call` sites when the current module is not already loaded. When `zag64_module` is present, the selected `.z64mod` payload length must fit the load window, REU cache, state snapshot slots, and any disk staging buffer; the JSON and binary sidecars record the loader requirements.

`.modules.policy.deps` may name direct dependencies with `.mode = .manual`, `.mode = .preload`, or `.mode = .on_demand`. Dependency preload uses each dependency's `.modules.disk_manifest` filename and the existing KERNAL staging-to-REU row loader at program startup, in dependency ordinal order. It means REU-cache residency only: the dependency row becomes loaded/refcount `1` on first success, but the shared C64 load window and active-row byte do not change until an explicit dependency call activates that row. Dependency on-demand uses the same manifest-driven row loader only at explicit low-level or typed dependency call sites that find the dependency row unloaded; the call rechecks the loaded byte, activates and dispatches if loading succeeded, and otherwise returns `null`.

With both `zag64_module` and loader metadata present, `zag64c compile` also emits `out.prg.z64mod.relocsim.json`. This is a compile-time simulator report that applies relocation records to an in-memory copy at the configured load-window address and records before/after operand bytes. It remains the reference oracle for runtime loader patch math.

The first executable loader surfaces are `z64.module.load("id") bool`, `z64.module.loadFromDisk("id", "filename") bool`, `z64.module.loadDependency("dep_id") bool`, `z64.module.loadDependencyGraph("dep_id") bool`, `z64.module.isLoaded("id") bool`, `z64.module.unload("id") void`, `z64.module.unloadDependency("dep_id") void`, and `z64.module.call("id", "export", .{args}) ?T`. The id, filename, and export name must be compile-time string literals. `load`, `loadFromDisk`, and `unload` name the current main-source `zag64_module.id`; current-module `call` also names the current module id and dispatches only through the relocated current-module jump table. `loadDependency` and `unloadDependency` must name a declared dependency id, not the current module id, and require `.modules.load_window`, `.reu_cache`, `.disk_staging`, `.registry`, and `.disk_manifest`. `loadDependency` uses the dependency filename from `.disk_manifest`, KERNAL-loads that file into staging when the row is unloaded, computes the loaded length from the returned KERNAL end address, rejects zero-length or load-window-sized overflow payloads at runtime by returning `false`, copies the staged bytes into that dependency row's planned REU cache slot, and sets only that row's loaded/refcount bytes. Repeating `loadDependency` or typed `Binding.load()` on an already-loaded dependency is an ownership acquire: it increments that row's refcount up to `255` without disk IO or load-window mutation, and returns `false` if the increment would overflow. `loadDependencyGraph` must name a direct dependency id and additionally requires `.modules.dependency_graph`; it loads graph prerequisites first and then the requested direct dependency, acquiring already-loaded rows without disk IO. If a row acquired by this graph-load call fails later in the sequence, the helper rolls back those newly acquired rows in reverse order and returns `false`; rows that were loaded before the call keep their previous ownership counts. `unloadDependency` releases ownership: it decrements refcount when greater than `1`, and only the final release clears that dependency row's loaded/refcount bytes and clears the active row when that dependency row currently owns the shared load window. It does not erase the load window, staging buffer, REU cache slot, or dependency payload bytes. `isLoaded` may name the current module or any registry row id when registry rows and disk-manifest metadata are present; dependency ids read their row's loaded byte, so after `loadDependency` or `loadDependencyGraph` a dependency can be marked REU-cache-resident and after final `unloadDependency` it becomes non-callable even if stale bytes remain.

Dependency calls are now supported only when the compiler is given dependency sidecars, such as `--dependency-module math_core=math.prg.z64mod.json` plus `--dependency-relocsim math_core=math.prg.z64mod.relocsim.json`. Those sidecars are compile-time inputs: Zag64 validates the dependency module id, ABI version, export ordinals, scalar stack signatures, load-window compatibility, payload length, and relocation kinds before codegen. The target C64 runtime never parses method names, signatures, JSON, binary metadata, or dependency export tables. A dependency `z64.module.call("dep_id", "export", .{args})` lowers to a known dependency row, known export ordinal, known frame layout, and known return shape. If the dependency row is unloaded the call returns `null` under `.manual` and `.preload`; under `.on_demand`, the call first invokes that dependency row's manifest-driven disk loader, rechecks the loaded byte, and still returns `null` if loading failed. If the row is loaded but not active, the call copies that row's REU cache slot into the shared load window, applies the already simulated relocation bytes, marks the active row, and then dispatches through `load_window + ordinal * 3`. If the row is already active, the call jumps directly through that ordinal's jump-table entry. This is late dispatch, not reflection.

Dependency modules can also be bound at module scope with a typed import declaration:

```zig
const MathCore = z64.module.import(.math_core, .{
    .add = fn (u8) u8,
    .is_five = fn (u8) bool,
    .wide = fn (u16) u16,
});
```

For dependency bindings the form is accepted only as a module-scope `const`, the module id must be an enum literal matching a declared dependency, and each declared method must match the supplied dependency sidecar exactly by export name, ordinal, scalar parameter list, and scalar return type. `MathCore.add(value)` lowers to the same checked nullable ordinal-dispatch path as `z64.module.call("math_core", "add", .{value})`; it does not emit target-side module names, method names, signature tables, or reflection metadata. Dependency bindings also expose lifecycle sugar over the existing helpers: `MathCore.load()` returns `bool` and lowers to `z64.module.loadDependency("math_core")`, `MathCore.isLoaded()` returns `bool` and lowers to row observation through `z64.module.isLoaded("math_core")`, and `MathCore.unload()` returns `void` and lowers to `z64.module.unloadDependency("math_core")`.

Bindings may also target the current module id declared by `zag64_module`. Current bindings validate against the current module export table and lower to the row-`0` APIs: `EnemyRuntime.load()` calls `z64.module.load("enemy_runtime")`, `EnemyRuntime.loadFromDisk("enemyrt")` calls the current module disk loader, `EnemyRuntime.isLoaded()` observes row `0`, `EnemyRuntime.unload()` clears row `0`, and `EnemyRuntime.border(value)` lowers to current-module checked ordinal dispatch. Local bindings, string ids, unknown tags, duplicate method fields, unknown methods, signature mismatches, unsupported aggregate/opaque exports, stack-function use, dependency `loadFromDisk`, missing sidecars for dependency bindings, and missing registry/manifest/staging metadata are rejected.

The string-literal call form remains the explicit low-level surface and is still useful for diagnostics and bring-up. Typed bindings are the ergonomic layer over it, but they remain compile-time typed: the compiler resolves module identity, export ordinal, signature, frame layout, return shape, and sidecar compatibility before codegen. Runtime still only manages loaded/active row state and jumps through the relocated jump table; it does not perform runtime name lookup, signature reflection, or metadata parsing.

`loadFromDisk` and on-demand policy also require `.modules.disk_staging`; lowercase ASCII letters in the source filename are emitted as uppercase C64 filename bytes for KERNAL `SETNAM`, matching normal CBM disk directory entries. The embedded `load` path copies the current module payload through the configured REU cache into the one load window, patches the jump table and relocation operands in C64 RAM, restores persistent state ranges if they were saved, sets the active row to `0`, returns `false` when REU is not present, and returns `true` after the copy/patch path completes. `loadFromDisk` programs KERNAL `SETNAM`, `SETLFS`, and `LOAD` to read a generated module-payload PRG into the staging buffer, proxies that staged payload through REU into the load window, applies the same relocation patches and state restore, and returns `false` if REU is absent or KERNAL load reports carry set. Current-module `load` and `loadFromDisk` are idempotent once row `0` is marked loaded; current-module `load` also avoids reactivating row `0` when row `0` is already active so live mutable state is not overwritten by an older snapshot. Dependency loads are ownership acquires: explicit repeated loads increment refcount, ordinary calls to already-loaded dependencies do not increment, and on-demand calls acquire only when they had to lazy-load an unloaded row. `unload` saves configured current-module state ranges when row `0` is active, clears the current row's loaded flag and reserved refcount byte, and clears the active row only when row `0` owns the window, but it does not erase the load window, reclaim the REU cache, or resolve ownership. `unloadDependency` saves that dependency's configured state ranges on final active release, then follows the same stale-bytes rule: dependency calls after final unload return `null` until `loadDependency` or dependency `.on_demand` loading runs again. `call` is checked: unloaded current-module calls normally return `null`; with `.modules.policy.current.mode = .on_demand`, an unloaded explicit current-module call first invokes the current-module disk loader, rechecks the loaded flag, and still returns `null` if loading fails. Dependency calls follow the same explicit pattern when their direct dependency policy is `.on_demand`, using the dependency manifest filename and row loader rather than target-side name lookup. Current and dependency loaded calls return present optional scalars. Current `call` support is static-caller-only, scalar-return-only, and rejects void exports, aggregates, optionals, opaque far/near handles, heap pointers, stack-function use, and nested call arguments. Zag64 still does not use UCI, bank ROM out, autoload ordinary dotted calls, dynamically inspect signatures, or perform transitive dependency resolution.

`test6502` is a test-only builtin module for fast host-emulated PRG tests. It is accepted by Zag64 lowering but is meant for fixtures, not production C64 programs. Prefer expression-first assertions for language behavior: `expectEqualU8`, `expectEqualI8`, `expectEqualBool`, `expectEqualU16`, and `expectString`. These evaluate the supported Zag64 expression in generated code, then trap into the host runner through a generated `JSR zag64_test6502_*` label. Lower-level hooks remain available for CPU/memory observability: `mark`, `hit`, `expectHitCount`, `snapshot`, `primeRegs`, register expectations for `A`/`X`/`Y`/`SP`/`P`, memory expectations for `u8`/`u16`, stack-byte expectations, `pass`, and `fail`.

`primeRegs(id, a, x, y, p)` is intentionally host-runner-only. It seeds CPU state before the next instruction so pure fixtures can verify inline-asm register and status restoration without relying on incidental startup state.

Pure language emulator fixtures should import only `test6502`. Use `c64` fixtures when the behavior under test is screen RAM, KERNAL IO, VIC/CIA reads, or another C64 library contract.

Inline assembly is the main intentional syntax-boundary exception. It uses a Zag64 preparser so the user-facing `asm { ... }` block is extracted before the rest of the source is checked by Zig's parser. The block body uses 64tass-style 6502/6510 instruction syntax:

```zig
asm {
    lda #$00
    sta $d020
loop:
    inc $d021
    bne loop
}
```

Inline asm v1 supports instructions, operands, comments, blank lines, labels, byte-sized Zag64 params/locals referenced as `@name`, and explicit string storage operands. Use `@name.data` for string bytes, `#<@name.data`/`#>@name.data` for pointer immediates, `#@const_name.len` for module string constant lengths, and `@buffer_name.len` for mutable string buffer runtime length. Module string data is read-only from asm; mutable buffers may have `.data` and `.len` read or written. Labels are local to one asm block; different blocks may reuse the same label names. Branches and `jmp` may only target labels in the same block. Directives, macros, includes, data declarations, `rts`/`rti`/`brk`, non-byte variable references, bare string operands, immediate mutable string lengths, and stack-mutating instructions are rejected for now. External `jsr` targets such as `$ffd2` are allowed, but Zag64 assumes they can clobber all CPU registers and flags.

See [inline-assembler.md](inline-assembler.md) for the full design, constraints, diagnostics, and testing contract.
