# Next Feature Plan: Near RAM Heaps And Named Allocators

## Recommendation

The next memory-roadmap slice should add near C64 RAM heaps before far REU heaps. Raw REU transfers now exist, but the allocator API, region validation, failure behavior, and tests are simpler to prove in directly addressable RAM first.

## Proposed Surface

- Extend main-source `zag64_options` with named near heap regions, for example:

```zig
pub const zag64_options = .{
    .heaps = .{
        .main = .{ .region = .{ .addr = 0x9000, .size = 0x1000 }, .kind = .arena },
        .sprites = .{ .region = .{ .addr = 0xc000, .size = 0x0800 }, .kind = .fixed, .block = 64 },
    },
};
```

- Add `z64.heap("name")` lookup for configured near heaps.
- Start with arena/bump allocation and fixed-block allocation; defer general free-list allocation.
- Return ordinary near pointers/slices only for near RAM heaps because the CPU can directly address them.
- Keep hidden allocation forbidden: allocation must be explicit in source.

## Tests To Add

- Unit tests for metadata parsing, duplicate heap names, invalid regions, overlaps with code/static/stack/zero-page/screen/color/REU registers, and unknown heap lookup.
- Backend tests for helper emission only when heap APIs are referenced and unchanged assembly for programs without heaps.
- Host-emulated pass fixtures for arena allocation, fixed-block allocation, scalar/struct writes through returned near memory, and allocation failure reporting.
- Compile-fail fixtures for unsupported heap kinds, invalid block sizes, pointer/far mixing, hidden allocation attempts, and heap APIs inside unsupported stack contexts if bridges are not ready.
- Runtime-fail fixtures for out-of-memory paths once the runtime failure shape is defined.
- Small-demo/e2e/VICE coverage with a named near heap allocation driving visible screen or border state.

## Boundaries

- Do not add far REU heaps, `FarPtr`, `FarSlice`, `.z64mod`, relocation, module registries, or disk loading in this slice.
- Do not make heap allocation implicit in strings, arrays, structs, or function calls.
- Keep memory-region validation conservative; if a region may overlap compiler/runtime reservations, reject it until the layout pass can prove otherwise.
