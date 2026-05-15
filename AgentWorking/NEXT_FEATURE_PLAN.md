# Next Feature Plan: Fixed-Block Near RAM Heaps

## Recommendation

The next memory-roadmap slice should extend the newly landed named near heaps with fixed-block pools before moving to far REU heaps. Arena heaps now prove metadata, region validation, nullable allocation, reset behavior, host emulation, and VICE coverage. Fixed blocks are the next practical allocator for sprites, bullets, particles, UI cells, and other same-sized object pools.

## Proposed Surface

- Extend main-source `zag64_options.heaps` to accept `.kind = .fixed` plus a `.block` byte size, for example:

```zig
pub const zag64_options = .{
    .heaps = .{
        .sprites = .{ .region = .{ .addr = 0xc000, .size = 0x0800 }, .kind = .fixed, .block = 64 },
    },
};
```

- Keep `z64.heap("name").allocBytes(len)` as the first allocation API. For fixed heaps, return one fixed block when `len <= block`; return `null` for OOM or runtime length zero.
- Add an explicit fixed-heap free API only if the slice can validate ownership clearly, for example `z64.heap("sprites").free(ptr)`. If ownership validation is too broad for this pass, defer `free` and make the first fixed-block slice reset-only.
- Keep returned values as ordinary near `?[*]u8` pointers because the CPU can directly address near heap memory.
- Preserve hidden-allocation rejection. Strings, arrays, structs, calls, and language constructs must not allocate implicitly.

## Tests To Add

- Unit tests for `.fixed` metadata parsing, missing `.block`, zero block size, block larger than region, region not divisible by block if that is required, unknown fields, and coexistence with arena heaps.
- Backend tests for fixed helper emission, section ownership, no helper emission when unused, and unchanged assembly for static-only and metadata-only programs.
- Host-emulated pass fixtures for fixed allocation order, block-sized cursor advancement, OOM returning `null`, reset reuse, multiple fixed heaps, and byte writes through returned near memory.
- If `free` lands, host fixtures for free/reallocate order, double-free rejection or documented behavior, wrong-heap pointer rejection, and freeing `null` if supported.
- Compile-fail fixtures for invalid block metadata, unsupported fixed APIs, heap APIs inside `.stack` functions, hidden allocation attempts, typed/slice/far allocation attempts, and invalid pointer/free shapes if `free` lands.
- E2E and VICE demo coverage with a fixed-block heap driving visible console text and border color.
- Section-marker and map checks for runtime-owned fixed helper code/data.
- Final gates: `zig build test --summary all`, `zig build section-marker-test --summary all`, `zig build emu-test --summary all`, `zig build e2e --summary all`, `zig build vice-test --summary all`, and `git diff --check`.

## Boundaries

- Do not add far REU heaps, `FarPtr`, `FarSlice`, `.z64mod`, relocation, module registries, or disk loading in this slice.
- Do not add typed allocation or slices yet; keep byte-oriented `allocBytes` until the source type and ABI story is ready.
- Do not add a general free-list allocator unless fixed-block tests show a concrete need.
- Keep memory-region validation conservative; if a region may overlap compiler/runtime reservations, reject it until the layout pass can prove otherwise.
