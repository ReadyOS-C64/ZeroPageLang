# Next Feature Plan: Limited Many-Item Pointer Indexing

## Recommendation

The next best language feature is limited many-item pointer indexing, not a new integer width or more aggregate value semantics.

Scalar pointers now cover fixed storage and explicit MMIO cells. The natural next Zig-shaped step is a narrow `[*]T` / `[*]volatile T` surface for byte/word tables, screen/color memory, and buffer-like C64 code:

```zig
var screen: [*]volatile u8 = @ptrFromInt(0x0400);
screen[i] = value;
```

This is more immediately useful than `u32`, division, or slices because Zag64 already has arrays, `for`, switch dispatch, and volatile MMIO. It also keeps slices, allocation, and pointer lifetimes deferred.

## Proposed v1 Surface

Support many-item pointer types:

- `[*]T` and `[*]volatile T` where `T` is a current scalar or `enum(u8)`.
- Typed `@ptrFromInt(expr)` into a many-item pointer.
- `@intFromPtr(ptr)` for observability.
- `ptr[index]` loads and stores.
- Compound element assignment where `T` already supports the operator.
- Many-item pointer params and returns.

Support index expressions that are current unsigned scalar values. Literal indexes may be accepted directly; runtime indexes lower through the same unchecked fixed-storage model as arrays.

## Lowering And ABI

- A many-item pointer value is still a 16-bit address in the same word convention as `usize`: low byte in `A`, high byte in `X`, `.word` static slots.
- `ptr[index]` materializes `base + index * element_size` into zero-page pointer scratch, then loads or stores through `(zp),y`.
- Byte and enum elements load/store one byte. Word elements load/store low byte at offset `0` and high byte at offset `1`.
- `volatile` many-item pointers emit an actual load/store for each source element access.
- Use internal scratch labels and scratch storage so structural `if_N`, `while_N`, `for_N`, and `switch_N` labels stay stable.

## Boundaries

Keep these compile-negative in v1:

- Slices (`[]T`) and sentinel pointers.
- Pointer captures in `for`.
- Pointer arithmetic other than indexing.
- Pointer comparison other than explicit `@intFromPtr` comparisons.
- `ptr.len`; many-item pointers do not carry length.
- Address-of to create many-item pointers from arrays, unless a separate explicit design chooses array decay.
- Pointers to structs, arrays, strings, pointers, optionals, or non-scalar types.
- Runtime safety checks and bounds checks.

## Test Coverage

Add pure host-emulated pass fixtures:

- `many_item_pointers.zag64`: byte, enum, word, and `usize` element loads/stores; literal and runtime indexes; params; returns; `@intFromPtr`; compound element assignment; use inside calls, `if`, `switch`, block expressions, and `for` loops.
- `volatile_pointer_indexing.zag64`: screen/color/VIC-style memory writes and reads through `[*]volatile u8`, with host memory assertions rather than C64 screen text as the primary proof.

Add compile-negative fixtures:

- slice type;
- pointer capture;
- pointer arithmetic;
- pointer comparison;
- pointer `.len`;
- address-of whole array to many-item pointer;
- many-item pointer to struct/array/string;
- sentinel pointer;
- pointer-to-pointer.

Add one C64 smoke example:

- `examples/small/22_pointer_indexing.zag64`, writing screen/color RAM through `[*]volatile u8`, using a fixed table and a loop to render visible text.

## Docs And Notes

Update:

- `docs/language.md`: many-item pointer syntax, indexing, volatile behavior, and boundaries.
- `docs/abi.md`: indexed pointer scratch and element-size convention.
- `docs/testing.md`: new fixtures and smoke example.
- `AgentWorking/ZIG_BEHAVIOR_EMU_COVERAGE.md`: move the indexed pointer slice of `pointers.zig`/`ptrfromint.zig` forward while keeping slices unsupported.
- `AgentWorking/LEARNINGS.md`: record that many-item pointer indexing is still unchecked fixed-address code, not slices or Zig's full pointer provenance/lifetime model.
- `AgentWorking/SESSION_NOTES.md`: fixture counts and verification results.

## Deferred Alternatives

- `u32`: useful eventually, but it adds ABI and helper pressure before pointer-indexed C64 memory is ergonomic.
- division/remainder: helper-heavy and less foundational for memory/register work.
- slices: need pointer plus length and a real boundary story.
- pointer captures: should wait until many-item pointer indexing and lexical capture rules are stable.
- struct pointers: should wait until aggregate address and field-offset semantics are designed deliberately.
