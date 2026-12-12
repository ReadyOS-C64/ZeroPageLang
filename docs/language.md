# Language reference

ZeroPage is a deliberately small, Zig-shaped language for the Commodore 64. Source files use `.zp64`.

Zig 0.16.0 validates the ordinary source grammar. A preparser isolates ZeroPage machine declarations and inline assembly. The ZeroPage parser validates those forms and lowers its supported Zig subset. Unsupported constructs fail with an explicit diagnostic.

Code generation may replace supported arithmetic with equivalent target instructions;
for example, integer literal addition/subtraction can use immediate operands.
This introduces no additional syntax or semantic exception. Unsupported constructs
remain rejected before such selection. See [optimizations](optimizations.md).

## Program shape

```zig
const c64 = @import("c64");
const ZeroPage = @import("ZeroPage");
const math = @import("math.zp64");

export fn main() void {
    const value: u8 = math.add(2, 3);
    c64.console.print("VALUE {x}\n", .{value});
}
```

A program has one `export fn main() void`. Other functions and local imports are compiled into the same PRG. The compiler-provided `c64` and `ZeroPage` modules expose target APIs; they are not filesystem imports.

## Types

| Category | Supported forms |
| --- | --- |
| Scalars | `bool`, `u8`, `i8`, `u16`, `i16`, `usize` |
| Enums | `enum(u8)` |
| Arrays | Fixed arrays of supported scalars, enums, or fixed-layout structs |
| Structs | Fixed-layout fields composed of supported scalars, enums, arrays, and nested structs |
| Pointers | `*T`, `*volatile T`, `[*]T`, `[*]volatile T`; nonvolatile `*Struct` |
| Optionals | Scalars, enums, and supported pointers |
| Unions | Narrow `union(enum)` with scalar, enum, pointer, or payloadless fields |
| Strings | Module constants and fixed-capacity mutable buffers |

There is no `u32`, floating point, slice, sentinel, general heap-owned value, error union, or arbitrary-width integer support.

`usize` is 16-bit. Pointers are 16-bit C64 addresses. `@alignOf` is `1` for every supported type.

## Bindings and functions

Local `var` and `const` bindings use static storage unless the function is assigned to the software-stack ABI. Type inference is limited to supported scalar expressions.

```zig
fn add(a: u8, b: u8) u8 {
    return a + b;
}

export fn main() void {
    var total: u16 = 0x0100;
    const step = add(2, 3);
    total += step;
}
```

Functions accept supported scalar, pointer, and fixed-layout struct parameters and returns. Arrays are storage, not by-value arguments or return values. Recursive calls require the software-stack subset.

## Expressions

Supported operations include:

- assignment and `+=`, `-=`, `*=`, `&=`, `|=`, `^=`, `<<=`, `>>=`;
- `+`, `-`, unsigned `*`, bitwise operators, shifts, and unary `~`;
- `==`, `!=`, and unsigned ordering comparisons;
- `!`, short-circuit `and`, and short-circuit `or`;
- scalar expression-valued `if`, `switch`, and labeled blocks;
- calls, field paths, array indexes, pointer access, and supported built-ins.

Signed storage is supported, but signed ordering, multiplication, division, and remainder are not. Arithmetic keeps the low byte or low 16 bits of the destination width.

`@as(T, value)` supports fitting literals, unsigned widening, exact enum contexts, and exact pointer annotations. It is not a general cast facility. `@ptrFromInt` and `@intFromPtr` support scalar and enum pointers; raw integer-to-struct pointers are rejected.

Both frame policies honor the width of an inner cast before widening its
result. With `byte == 255`, `@as(u16, @as(u8, byte + 1))` is zero under
ZeroPage's wrapping arithmetic, while `@as(u16, byte) + 1` is 256. A widened
byte occupies only its declared source byte; adjacent frame contents do not
contribute to its value. Binary operands with calls evaluate left before
right, consistently across static and software-stack functions.

## Control flow

```zig
if (ready) {
    run();
} else {
    wait();
}

while (count != 0) {
    count -= 1;
}

for (items, 0..) |item, index| {
    if (item == 0) continue;
    if (index == 8) break;
}

const result = switch (key) {
    c64.key.space => 1,
    else => 0,
};
```

`for` supports fixed arrays and zero-based fixed ranges. Payloads are read-only copies. Runtime indexes are unchecked; literal out-of-range indexes are compile errors.

`switch` supports scalar selectors, comma lists, unsigned ranges, optionals, and tagged unions. Payload captures are read-only.

## Arrays and structs

Fixed arrays use contiguous byte layout. Word elements are low byte first. Arrays of structs use array-of-records layout.

```zig
const Point = struct { x: u8, y: u8 };

var points: [2]Point = .{
    Point{ .x = 1, .y = 2 },
    Point{ .x = 3, .y = 4 },
};

points[1].x += 1;
```

Structs are flattened, fixed-layout records. Exact-type copies, parameters, and returns copy every field. Layout-compatible conversion between different struct names is not supported.

Supported near-pointer and optional-pointer fields occupy two bytes, including
nested records, ordinary record copies, arguments and aggregate return storage.
Their field getters return both bytes in A/X. This representation does not add
pointer arithmetic, integer-to-pointer field coercions or general casts; the
existing typed construction and unsupported-context checks still apply.

Each fixed array is limited to 255 bytes. Slices, runtime bounds checks, by-value array assignment, nested arrays, and arrays of strings or unions are not supported.

An indexed compound assignment evaluates the index once, reads the old element,
evaluates the right-hand expression, then writes the result to the captured
element. This applies to scalar arrays, many-item pointers, and scalar array
fields reached through a struct pointer. For a direct many-item pointer binding,
the index runs before the pointer value is loaded. A struct pointer is captured
before evaluating the index of its array field.

## Enums, optionals, and unions

`enum(u8)` values are one-byte tags. Context-typed literals such as `.ready` work when the destination enum is known.

Scalar and enum optionals use a present byte followed by payload storage. Optional pointers use `$0000` as `null`.

```zig
if (maybe_value) |value| {
    use(value);
}
```

Narrow tagged unions use a one-byte tag and fixed payload area. Payloads are observed only through `switch` captures.

```zig
const Event = union(enum) {
    none,
    key: u8,
};

switch (event) {
    .key => |key| handle(key),
    .none => {},
}
```

## Pointers and volatile memory

Single-item pointers use `ptr.*`. Many-item pointers use `ptr[index]`. Struct pointers use Zig-style auto-deref field access.

```zig
const border: *volatile u8 = @ptrFromInt(0xd020);
border.* = 5;

const screen: [*]volatile u8 = @ptrFromInt(0x0400);
screen[0] = 'A';
```

Volatile access emits a real load or store. Pointer arithmetic, pointer comparison, slices, pointer-to-pointer, and array-to-pointer decay are not supported.

Address-of is supported for mutable scalar storage, literal-index scalar array elements, mutable structs, and mutable nested struct fields.

## Strings

Module string constants are fixed, length-counted byte tables. Mutable strings have static storage and fixed capacity.

```zig
const title = "READY";
var line = c64.string.buffer(32);

c64.string.append(line, title ++ "!");
c64.console.puts(line);
```

Use `c64.string.petscii` or `c64.string.ascii` when the byte encoding must be explicit. See the [Library API](api.md).

## Compile-time evaluation

Compile-time support is intentionally narrow:

- literals and enum tags;
- string concatenation;
- array lengths using literal arithmetic;
- `@sizeOf`, `@alignOf`, and `@offsetOf` for supported target types;
- configuration and module metadata;
- compile-time names used by heap and module APIs.

General `comptime`, reflection, type construction, target-function execution, and Zig's full cast family are not supported.

## Machine declarations

The main source can declare a `memory` block. Regions have literal addresses and byte sizes. C64 regions default to `.visible`. Declare `bank .ram_under_basic` or `bank .ram_under_kernal` explicitly for RAM behind ROM. Named claims resolve against the region table and are checked for address space, bank visibility, bounds, and overlap.

```zig
memory {
    region call_stack: c64 at 0xc800 size 0x0400;
    region work_ram: c64 at 0x9000 size 0x0800;
    region sprite_ram: c64 at 0x9800 size 0x0100;
    region asset_ram: reu at 0x010000 size 0x2000;
    region hidden: c64 at 0xe000 size 0x0400 bank .ram_under_kernal;

    stack in call_stack;
    arena scratch in work_ram;
    pool sprites in sprite_ram block 16;
    arena assets in asset_ram;
    placement cold in hidden load .startup_copy;

    image prg {
        load_addr = 0x0801;
        entry_addr = 0x1000;
        basic_stub = true;
        address_limit = 0xc600;
    }
}
```

`address_limit` is exclusive. A BASIC stub requires `load_addr = 0x0801`. Use `basic_stub = false` for a raw machine-language PRG. The entry may differ from the load address and must follow the BASIC stub when present.

Use `callconv(.stack)` on a function that requires a software-stack frame. `callconv(.static)` requests a fixed frame explicitly. Unannotated functions default to static frames. An explicit convention pins the function as an ABI root. A stack declaration can include `zp sp 0x30 fp 0x32` when the zero-page policy admits those pairs.

```zig
fn worker(n: u8) callconv(.stack) u8 { return n + 1; }

const cold_table: [2]u8 linksection("cold") = .{ 3, 7 };
fn lookup(index: u8) linksection("cold") u8 { return cold_table[index]; }
```

`callconv` and `linksection` use Zig grammar with ZeroPage-specific meanings. Both take restricted literal arguments. A placement names its run region and uses `.direct` by default. `.startup_copy` keeps the load image compact and copies the placement to that region before `main`. The compiler emits bank-switching gateways for supported placed functions. The current placement subset supports static functions and constant strings or arrays. The stack and near heaps use visible C64 RAM.

Heap declarations bind compile-time names usable in calls such as `scratch.allocBytes(n)`, `scratch.reset()`, and `sprites.free(ptr)`. A REU region makes `arena assets` a far arena. A `pool` always uses visible C64 RAM. Ordinary allocation sizes continue to accept the supported expression grammar. Materialize REU data with `view.materialize(scratch)` or `view.materializeRange(scratch, start, count)` and write back with the explicit flush operation.

`module name abi 1 { … }` declares a DLL, `extern module Binding = name { … }` declares its typed imports, and `module_loader { … }` declares the execution windows, REU cache, staging, and per-module load/state policy. See [REU and modules](reu-overlays.md) for the full syntax and [ABI](abi.md) for call and export rules.

The older `zeropage_options` and `zeropage_module` forms remain accepted for existing sources. The same setting cannot be declared through both spellings. The main source owns the application memory map and DLL configuration. Imported source functions can declare a convention and use the main program’s configured stack.

## Inline assembly

`asm { ... }` is an intentional syntax extension beyond Zig. The block contains a restricted set of 6502 instructions in 64tass syntax and is extracted before Zig parsing.

A standalone absolute `jmp $hhhh` block is the terminal-transfer form for resident OS/ROM ABI vectors; it does not return to the surrounding ZeroPage function.

See [Inline assembler](inline-assembler.md) for operands, local labels, preservation rules, and diagnostics.

## Test fixtures

`@import("test6502")` is accepted only for host-emulated fixtures. It provides expression assertions and CPU/memory observation hooks. Production programs should use `c64` and `ZeroPage` only.

## Explicitly unsupported

ZeroPage rejects features for which it has no defined storage or lowering model. Major examples include:

- `std`, packages, generics, methods, and full namespace semantics;
- slices, dynamic arrays, error unions, `try`, `catch`, `defer`, and `errdefer`;
- general comptime, reflection, async, threads, and exceptions;
- general pointer casts or arithmetic;
- full Zig inline assembly;
- implicit module loading or runtime reflection.

The compile-fail fixtures under `tests/fixtures/emu/lang/fail_compile/` are the executable record of these boundaries.


## Application zero-page settings

Declare zero-page policy within `memory` in the main source:

```zig
memory {
    zero_page {
        profile = .kernal;
        allocation = .scalars;
        reserve at 0x40 size 4;
        restore_basic = true;
        interrupts = .system;
    }
}
```

Profiles are `.compatibility`, `.basic`, `.kernal`, and `.bare`. Allocation modes are `.off`, `.scratch`, and `.scalars`. One or more `range at ADDRESS size BYTES;` clauses replace the profile’s candidate ranges. `reserve` subtracts application-owned bytes. `restore_basic` controls restoration on normal return, and `interrupts` selects `.system` or `.application` ownership. Addresses and sizes are literal machine metadata. See the exact pools and IRQ/NMI contracts in the [memory model](memory-model.md).

`.scratch` permits compiler scratch placement. `.scalars` also permits placement
of eligible private static-frame parameters: `bool`, `u8`, `i8`, `u16`, `i16`,
`usize`, byte enums and supported near pointer values. A pointer's value can be
passed or returned without exposing its parameter slot; taking `&parameter`
exposes the slot and prevents its promotion. Locals, return cells, arrays,
aggregate fields, optionals and handles are outside this promotion subset.

Entry/exported functions, explicitly configured ABI roots, fixed-placement
functions, software-stack frames, modules/loaders and recursive call-graph
members are excluded. A retained inline-assembly function conservatively
disables all parameter promotion; unresolved calls also exclude their callers.
The emitted definition must be one uniquely owned, zero-initialized scalar cell
of the declared width, with no aliases, indexed access or escaping address.
Eligible cells compete with scratch for capacity and spill intact to resident
storage when they do not fit; distinct cells never share lifetime-overlaid slots.
The map records each parameter's eligibility reason and placement status.

Application fixed-address bytes inside a candidate pool **must** appear in
`.reserve`, including bytes reached through literal pointers, assembly or
interrupt handlers. Declaring a pool grants the compiler ownership of its
unreserved bytes. The compiler does not infer reservations from arbitrary pointer
values or rewrite literal addresses to follow promoted cells.


Unused private const pointer-value storage may be removed after fixed-address lowering when the compiler proves the complete two-byte value is unobserved. The original pointer type, child and volatile/many qualifiers remain authoritative. In particular, `const p: *volatile u16 = @ptrFromInt(0xc100);` still performs every required volatile pointee access; ordinary storage for `p` need not survive independently. This optimization is conservative about mutable/dynamic pointers, escaping addresses, inline assembly and public/module layouts. It adds no syntax or change to pointer semantics. See [R207 evidence](../AgentWorking/FIXED_POINTER_LOCALS_R207.md).


R212 introduces no source syntax. Private explicitly typed u16 arithmetic through bounded pure static helpers can be summarized as a wrapping recurrence. This may elide unobservable private helper computation/storage while retaining original source declarations/types/mutability and observable results. First-class memory, callconv(.static)/callconv(.stack), zero-page ownership and application policies retain their semantics. The static, stack and scalar zero-page `closed_affine_recurrence_*.zp64` host fixtures provide repeated volatile-input controls; see [R212 evidence](../AgentWorking/LOOP_RECURRENCE_DESIGN_R212.md).


R213 adds no syntax or settings. Existing first-class memory arenas, callconv(.static)/callconv(.stack), zero-page pools and source policy artifacts retain their semantics. Its stack register/byte-bias choices preserve complete original typed values and source publications; flags, memory effects and physical ABI remain proved independently. The high-constant0..8 restriction preserves the native rule even for NMOS decimal inputs; high9 remains unoptimized by that rule. See [R213 evidence](../AgentWorking/STACK_REGISTER_PACKETS_DESIGN_R213.md).


R215 adds no syntax, ABI selector or optimization flag. Source-declared static
and stack functions keep their full parameter/result types. Native word-packet
selection can expose unread private scalar locals for existing typed storage
cleanup, including mutable locals with complete assignment publications. These
values come from actual emitted registers at their assignments; they are not
invented source snapshots. Public and observable cases retain their guards.
Two first-class widened-byte runtime fixtures cover static/stack calls and
carry boundaries with literal independent expectations. See
AgentWorking/BYTE_BIAS_WORD_PACKETS_R215.md for measurements and proof limits.


R217 adds no syntax, calling convention or optimization setting. A pure native
register definition may disappear inside a loop only when source-aware CFG
reasoning proves every reachable consumer/exit safe with the removed writes
already absent. Source assignment publications remain consumers. The original
types, source order, first-class policies and supported-subset diagnostics are
unchanged. See [R217 evidence](../AgentWorking/UNREAD_CYCLE_VALUES_R217.md).


R218 adds no source syntax or compiler setting. A private mutable u8 local may
have its complete assignments carried in an actual register after closed native
control, type, source-value and alias proofs. First-class memory/callconv/ZP
artifacts keep their semantics. Zero-byte internal assignment markers follow
actual control flow: a branch past a marker to a same-PC join label did not execute
the assignment. Native verification uses the real defining edge, not an invented
value/event at that PC. See
[R218 evidence](../AgentWorking/SELECTED_BYTE_REGISTER_DESIGN_R218.md).


R221 adds no source syntax or optimization setting. A fully private wrapping u16 recurrence with u16 induction and u8 trip count can use a bounded parity-factored sum when complete source/native effect proofs permit it. Declared types, mutability, first-class memory/callconv/ZP policies, unsupported-subset diagnostics and public/stack interfaces remain unchanged. Paired first-class `closed_linear_recurrence_static.zp64` and `closed_linear_recurrence_stack.zp64` fixtures use runtime inputs and literal independent expectations; explicit real-call profiles remain separate controls.


Unread private saved-frame links add no syntax, optimization flag or calling convention. Original first-class memory/callconv/ZP artifacts and complete declared types remain authoritative. The optimization can remove internal link writes only when the complete closed source/native proof excludes readers and observers; it never deletes parameter bytes because they happen to be unused in one example.


Internal unsigned source range summaries do not add syntax, change integer or character semantics, narrow declared types, or relax public/stack interfaces. They are hypotheses under complete argument domains; native pointer/alias/effect/IRQ/image/layout proofs are still required before optimization. Current static/stack character-literal paths are conservatively enclosed together by this analysis; no normalization is introduced here. See [R223 notes](../AgentWorking/APPLICATION_RANGE_DESIGN_R223.md).

R225 adds no syntax or optimization switch. Eligible fully private static u16 affine reductions with u16 induction and u8 trip counts may use a parity-factored bounded sum in their original word storage. Complete source/native/effect/image guards and a growth cap retain the compact running-term fallback. Public/stack/module interfaces, source types, unsupported-subset diagnostics and first-class memory/callconv/ZP artifacts retain their contracts. This trades code size for longer-loop speed; measured short-count slowdowns and image growth remain explicit in [R225 evidence](../AgentWorking/CLOSED_AFFINE_REDUCTION_DESIGN_R225.md).

R226 keeps existing stack syntax and value semantics: software-stack while/if conditions and range-for guards now emit control flow that remains valid for large bodies even when optimizer admission declines. Branch shortening still requires a proven range. Full source types, parameter/frame allocations, calling conventions and unsupported stack expression diagnostics retain their contracts. [Matched static/stack additions benchmarks](../examples/benchmarks/loops/README.md) record real ABI costs and preserve the saved compiler's prior assembler failure separately.

R227 adds no syntax or implicit conversion rule. Existing supported private stack comparisons can consume a typed `u8` operand's zero high byte without staging it as a temporary word, in either operand order. Full word values and source parameter/local types remain intact. Effectful, signed-byte, character-literal, cast and public/observable cases keep existing staging or diagnostics. First-class [mixed-width static/stack examples](../examples/benchmarks/loops/README.md) retain explicit ABI/arena declarations and runtime inputs.


R228 adds no source syntax, conversion or optimization setting. The compiler may
remove proved redundant ordinary RAM loads in closed application leaf functions,
while retaining all original source values/types, declarations, interfaces and
ordered effects. Existing first-class static/stack, memory-arena and ZeroPage
settings retain their meaning. Its conservative assembly/access checks govern
optimization eligibility; they do not narrow the supported source language. See
[R228 scope and evidence](../AgentWorking/APPLICATION_LEAF_REGIONS_DESIGN_R228.md).

R229 broadens optimization of original repeated-index word additions (`index + index + ... + bias`, two through sixteen index terms) in eligible pure affine reductions, including retained explicitly static declarations. Full byte count/word seed/index/total types and wrapping values remain; reordered/cast/grouped variants retain the established path. This is optimizer coverage, with no new syntax or source configuration. The existing complete source/native/image/observer proofs still decide admission; see [R229 design](../AgentWorking/DECLARED_STATIC_AFFINE_DESIGN_R229.md).

R230's existing affine optimizer can also recognize a loop-local mutable u16 initialized from the index, assigned `term = term + term` one through fifteen times, and accumulated with a literal bias. It requires the exact pure definition/use chain, unit index step and immediate total return; casts, escapes and other updates retain their existing path. Original types/values/AST stay, with no multiplication substitution or new syntax. See [R230 design](../AgentWorking/SELF_DOUBLING_AFFINE_DESIGN_R230.md).

R231 broadens optimization of existing stack word expressions: a compound left value can consume a typed private word RHS directly, and word += can avoid unnecessary computed-RHS staging. Source expression grammar/evaluation order, full types, rejected unsupported operations and calling conventions stay. Relative frames use actual FP; explicit physical observers retain prior lowering. See [R231 optimizer scope](../AgentWorking/STACK_WORD_OPERANDS_DESIGN_R231.md).

R232 applies the existing pure affine sum recognition/closed arithmetic to eligible declared stack functions with proved fixed frames. Original repeated additions/full-word self-doublings and source types remain; stack multiplication and other unsupported constructs retain their diagnostics. No new syntax/flag or narrowed helper is introduced. Unknown source/native frame contexts and explicit physical observers keep the old path. See [R232 source/native contract](../AgentWorking/STACK_AFFINE_DESIGN_R232.md).

R233 recognizes a private terminal chain of supported byte equality-membership conditions that add positive byte constants to a full word. Eligible closed application leaves can use a bounded readonly table while retaining the original full `u16`/`u8` types and all selector values. No syntax, source setting or new exception is introduced. Other shapes, physical observers and unknown contexts retain prior lowering. [R233 scope and measurements](../AgentWorking/SELECTOR_WORD_ADD_DESIGN_R233.md).

R234 adds no source syntax, optimization flag or narrowed type. The compiler may reuse its existing full-word pointer arithmetic recipes in a certified private application region while preserving original source base/index objects and every volatile access address/value/order. Unknown source/native alias, control, physical observer or calling contexts retain previous lowering. A declared array extent alone does not establish a native index bound. [R234 scope](../AgentWorking/REGIONAL_POINTER_FORWARDING_R234.md).

R235 adds no syntax or source option. In an eligible closed loop, the compiler may move invariant private software-frame reservation/restoration outside repeated real calls. Full original values, formal types, static/stack declarations, arena capacity and runtime overflow semantics remain. Physical observers and unknown contexts keep previous lowering; unsupported exported-stack bridges retain their diagnostic. Zero-trip setup can cost extra cycles, recorded alongside the measured gains. [R235 scope and tradeoffs](../AgentWorking/LOOP_STACK_RESERVATION_R235.md).

R236 adds no syntax, option, type narrowing or source rewrite. Existing pointer optimization may use a native following-storage proof for absolute-indexed accesses under the full physical byte-index domain; an array declaration alone still proves no runtime bound. Full original values/objects/ABI remain. Unknown or observable physical accesses keep previous lowering. [R236 scope](../AgentWorking/INDEXED_ORIGINS_R236.md).


R237 reuses branch inversion and removes jumps to the next label in certified private complete-application regions. Original syntax/types/values, labels and intermediate source stores remain; unsupported syntax and public/module/DLL contracts are unchanged. Guarded compiler tables require exact original source/native/table certificates; unchecked source array types never imply bounds. [Design](../AgentWorking/REGIONAL_CONTROL_R237.md).


R238 adds no syntax or semantic exception: original source AST/types/values remain. Its private native effect facts only enable the existing same-byte RAM load elimination under all-predecessor and NZ-death proofs, complete application origin/observer/lookup guards, and exact tail fill. Array declarations, intended IO targets or function signatures do not establish nonaliasing/register preservation. [Design](../AgentWorking/CALL_AVAILABILITY_R238.md).


R239 adds no source feature or ABI policy: original values/types/calls and declared memory artifacts remain. A private intermediate pointer write is removable only through all-path native alias/read/overwrite and original source observer proofs. An indirect address reads its pointer bytes even when the eventual access is disjoint; unchecked source types never imply that proof. [Design](../AgentWorking/TRANSIENT_STACK_STORES_R239.md).


### Private recurrence-prefix optimization

An eligible private pure word recurrence may summarize a loop prefix before executing the original final complete call. Source u16 arithmetic remains wrapping/full width; no source declarations or call conventions change. Unknown effects/public or module observers fall back. Decimal-set entry keeps the original loop. See AgentWorking/STACK_RECURRENCE_PREFIX_R240.md for proof and size/speed tradeoffs.


### Certified regional value/control optimization

The optimizer may apply established pure-value and boolean/control transformations inside certified private functions of a complete application containing inline assembly elsewhere. Unknown source/native effects, source publications, all-entry/alias and public/module restrictions stay; this does not extend supported language syntax.


### Invariant private loop arguments

The optimizer may move a proven invariant private word argument publication out of a positive fixed-range loop. Source declarations, full word arithmetic and every real helper call remain. Zero-trip, varying, observed or unsupported packet cases retain ordinary lowering. This is an optimization under existing source semantics and D-clear arithmetic/addressing ABI, with no new syntax or flag.


Invariant-argument loop optimization can retain every call and full byte/enum/bool parameter while publishing a private invariant formal once before a proved positive loop. Ordinary source calls/types remain unchanged. Prefix helpers must be proved unable to read or modify an early-published formal, including target-specific indexed dummy reads; unknown cases use ordinary emission. No new language syntax or semantic exception is introduced.


The compiler may replace a pure finite disjunction such as `pixel == 0 or pixel == 2 or pixel == 4` with a bounded parity test. The full supported u8 domain and source semantics remain: values outside the finite set are still false. Unknown/side-effecting patterns use ordinary emission. This is an implementation optimization, with no syntax or semantic exception.


Range-loop captures retain their full supported usize type even when their high zero is published only once by optimization. This does not narrow the capture or change expression semantics. The existing unsupported range-end256 syntax continues to be rejected by ZeroPage lowering. The parser also frees completed assertion expressions when rejecting unsupported trailing syntax; error cleanup does not add language support.
