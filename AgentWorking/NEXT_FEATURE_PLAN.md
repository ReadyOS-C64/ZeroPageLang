# Next Feature Plan: Typed Far Storage Views Over Struct Arrays

## Recommendation

The next memory-roadmap slice should build on byte-oriented far REU arenas by adding typed storage views for arrays of supported structs. The current far heap gives Zag64 named 16 MB REU regions, nullable byte allocation, opaque `FarBytes` handles, explicit C64-to-REU and REU-to-C64 copies, host simulation, and VICE proof. The next step is to make complex data usable without pretending REU is ordinary near RAM.

## Proposed Surface

- Add a typed view constructor over an existing far allocation, still using Zig-shaped source:

```zig
const far_bytes = z64.reu.heap("assets").allocBytes(@sizeOf(Enemy) * 100);
if (far_bytes) |bytes| {
    var enemies = z64.reu.view(Enemy, bytes, 100);
    const e = enemies.get(0);
    enemies.set(0, e);
}
```

- Support only fixed-layout structs already supported by Zag64 storage:
  - scalar fields,
  - enum fields,
  - word fields,
  - nested supported structs,
  - fixed scalar/enum arrays if layout code can reuse existing flattened field rules.
- Keep `get(index)` and `set(index, value)` explicit. They may use a small compiler/runtime staging buffer and raw REU transfers.
- Keep indexes byte/word scalar expressions. Literal out-of-range indexes should fail; runtime indexes are unchecked unless a cheap checked mode falls out naturally.
- Keep hot-loop guidance visible: `get`/`set` are convenient but transfer-backed, and bulk materialize/flush will be the preferred fast path later.

## Tests To Add

- Unit tests for typed view parsing/lowering, struct layout byte offsets, generated REU transfer lengths, staging-buffer ownership, and no helper emission when unused.
- Backend tests for `get` and `set` on byte, bool, enum, word, nested struct, and fixed-array fields.
- Host-emulated fixtures for arrays of structs in REU: write several records with `set`, read them back with `get`, mutate one field, and assert copied-back bytes through `test6502`.
- Compile-fail fixtures for unsupported view types, near pointer conversion, direct far indexing, array/union/string payloads if not supported, wrong record type in `set`, unknown view functions, and stack-function use.
- E2E and VICE demo coverage with an REU-backed enemy table or palette table, visible proof text, and border color.
- Section-marker and map checks for runtime-owned staging buffers and helper code.

## Boundaries

- Do not add `.z64mod`, relocation, module registries, KERNAL file loading, disk-to-REU loading, or dynamic module execution yet.
- Do not add full `FarPtr(T)` arithmetic or make far memory decay into `*T`/`[]T`.
- Do not add bulk `materialize`/`flush` until single-record typed views are proven.
- Keep byte-oriented `FarBytes` APIs available for low-level transfers and tests.
