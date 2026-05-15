# Next Feature Plan: Far REU Arena Heaps And Byte Storage Views

## Recommendation

The next memory-roadmap slice should move from near heaps to the first far-REU heap/storage-view layer. Raw REU transfers are proven, and near arena/fixed heaps have established explicit allocation, nullable failure, reset/free boundaries, region validation, host emulation, section ownership, e2e demos, and VICE coverage. The next step is a byte-oriented far arena with explicit copy APIs before typed `FarPtr(T)`, struct arrays, materialize/flush, or dynamic modules.

## Proposed Surface

- Add main-source REU heap metadata under `zag64_options.reu.heaps`, for example:

```zig
pub const zag64_options = .{
    .reu = .{
        .heaps = .{
            .assets = .{ .region = .{ .addr = 0x010000, .size = 0x001000 }, .kind = .arena },
        },
    },
};
```

- Keep the first far allocator byte-oriented:
  - `z64.reu.heap("assets").allocBytes(len)` returns an optional far byte handle.
  - `z64.reu.heap("assets").reset()` rewinds that far arena cursor.
  - Far heap names require compile-time string literals.
  - Runtime `len == 0` returns `null`; literal `len = 0` remains a compile error.
- Add explicit copy helpers for the far byte handle:
  - `z64.reu.copyToC64(far, c64_addr, len)` or an equivalent `far.copyTo(c64_addr, len)` shape.
  - `z64.reu.copyFromC64(far, c64_addr, len)` or an equivalent `far.copyFrom(c64_addr, len)` shape.
- Keep far handles distinct from ordinary near pointers. They must not be dereferenceable, indexable as `[*]u8`, castable to `*T`, or usable in normal pointer arithmetic.

## Tests To Add

- Unit tests for REU heap metadata parsing, missing/unknown fields, nonzero 24-bit regions, overlap between far heaps, overflow beyond 16 MB, unknown heap names, and metadata-only assembly identity.
- Backend tests for far heap cursor state, helper emission on demand, runtime-owned section markers, literal/far-address lowering, and no accidental near pointer labels.
- Host-emulated fixtures for far arena allocation order, reset reuse, OOM returning `null`, runtime zero length returning `null`, far addresses above `$00ffff`, and copy-to/copy-from through the existing simulated 16 MB REU register path.
- Compile-fail fixtures for non-literal far heap names, zero literal lengths, attempts to dereference or index far handles, attempts to pass far handles to near pointer APIs, unsupported typed allocation, unsupported fixed/free-list far heaps, and REU heap APIs inside unsupported stack contexts if needed.
- E2E and VICE demo coverage with a far REU heap allocation, copy from C64 staging bytes into REU, copy back to screen/near RAM, visible proof text, and border color.
- Section-marker and map checks for runtime-owned far heap helper code/data.
- Final gates: `zig build test --summary all`, `zig build section-marker-test --summary all`, `zig build emu-test --summary all`, `zig build e2e --summary all`, `zig build vice-test --summary all`, and `git diff --check`.

## Boundaries

- Do not add typed `FarPtr(T)`, `FarSlice(T)`, struct-array `get`/`set`, `materialize`/`flush`, `.z64mod`, relocation, module registries, KERNAL file loading, or disk-to-REU loading in this first far-heap slice.
- Do not make REU memory look like ordinary near RAM. Every far access should remain an explicit transfer or storage-view operation.
- Keep the existing 16 MB REU VICE harness path as the real-machine-facing proof.
