# REU And Overlays

Raw REU transfers, byte-oriented far arena heaps, typed far struct-array views, whole/range materialize/flush, current-module loader paths, dependency payload caching, compile-time-known dependency calls, dependency unload callability clearing, current-module persistent-state snapshots, and dependency persistent-state snapshots are now implemented as the first overlay-roadmap layers. This is deliberately explicit: it proves the 17xx register path, host simulation, nullable far allocation, single-record staging, near heap materialization, bounded range copies, metadata validation, file-format sidecars, REU-cache-backed load windows, dependency REU cache slots, ordinal jump-table dispatch, lifecycle bytes, byte-range state save/restore, dependency snapshot planning, executable dependency state restoration, and VICE automation before Zag64 grows dependency graph resolution or multi-window banking.

Import the built-in module with:

```zig
const z64 = @import("z64");
```

Implemented surface:

```zig
z64.reu.present() bool
z64.reu.copyC64ToReu(c64_addr: u16, reu_addr: comptime_int, len: u16) void
z64.reu.copyReuToC64(reu_addr: comptime_int, c64_addr: u16, len: u16) void
z64.reu.swap(c64_addr: u16, reu_addr: comptime_int, len: u16) void
z64.reu.compare(c64_addr: u16, reu_addr: comptime_int, len: u16) bool
z64.reu.fill(reu_addr: comptime_int, value: u8, len: u16) void
z64.reu.heap("name").allocBytes(len: u16) ?FarBytes
z64.reu.heap("name").reset() void
z64.reu.copyFromC64(far: FarBytes, c64_addr: u16, len: u16) void
z64.reu.copyToC64(far: FarBytes, c64_addr: u16, len: u16) void
z64.reu.view(StructType, far: FarBytes, count: comptime_int) FarView(StructType)
view.get(index: u8/usize) StructType
view.set(index: u8/usize, value: StructType) void
view.len usize
view.materialize("near_heap") ?NearView(StructType)
view.materializeRange("near_heap", start: u8/usize, count: comptime_int) ?NearView(StructType)
view.flush(local: NearView(StructType)) void
view.flushRange(start: u8/usize, local: NearView(StructType)) void
local.get(index: u8/usize) StructType
local.set(index: u8/usize, value: StructType) void
local.len usize
```

For this slice, `reu_addr` must be a literal integer in `0..0x00ff_ffff`; Zag64 does not expose general `u24` variables yet. Literal `len = 0` is rejected so the hardware 64K-transfer special case can be designed intentionally later.

The target runtime programs the 17xx REU registers at `$DF00-$DF0A` and starts transfers by writing the command register `$DF01`. The generated helpers cover C64-to-REU copy, REU-to-C64 copy, swap, compare, and fill. `fill` uses one runtime byte of C64 scratch as a fixed source address and asks the REU to copy that byte repeatedly into far memory.

Far arena heaps are configured in main-source `zag64_options.reu.heaps` with non-overlapping 24-bit regions inside the 16 MB REU address space. Only `.kind = .arena` is implemented. `allocBytes` returns `null` for runtime zero length or OOM, and literal zero length remains a compile error. The returned `FarBytes` handle is compiler-known and opaque: source cannot name its type, dereference it, index it, cast it with pointer builtins, assign it to a near pointer, or pass it to near heap APIs. Internally the handle is a storage record containing `reu_addr_lo`, `reu_addr_mid`, `reu_addr_hi`, `len_lo`, and `len_hi`; this is deliberately not exposed as public `u24` or pointer syntax. `?FarBytes` uses the existing optional machinery as a presence byte plus that non-pointer payload.

Typed far views are created over an existing `FarBytes` allocation with `z64.reu.view(Enemy, far, count)`. The type argument must name a supported fixed-layout struct: scalar, enum, word, nested supported struct, and fixed scalar/enum array fields are allowed. Pointer, optional, union, string, array-of-struct, and unsupported aggregate fields are rejected. `count` must be a compile-time value from `1..255`; literal out-of-range `get`/`set` indexes are compile errors, while runtime indexes are unchecked in this slice.

`FarView` values are also compiler-known and opaque. They are not user-namable types, do not decay to `*T` or `[]T`, cannot be indexed with `view[i]`, and cannot be passed to near heap APIs. A view stores the same five-byte far handle payload plus compile-time element type/count metadata. `get(index)` copies one flattened record from REU into runtime-owned C64 staging storage, then copies that record into the destination struct storage. `set(index, value)` stages the flattened struct record in C64 RAM and transfers it into REU. These are convenient record operations, not cheap scalar dereferences.

`FarView.materialize("heap")` copies the whole view into a configured named near arena heap and returns `?NearView(T)`. `FarView.materializeRange("heap", start, count)` copies only `count` records starting at `start`; `count` is compile-time and `start` may be a scalar expression. Literal out-of-bounds ranges are rejected, while runtime out-of-bounds materialization returns `null` before allocation. `NearView` is another compiler-known opaque payload: internally it is a two-byte C64 address plus compile-time element type/count metadata, but source cannot name it, index it, dereference it, cast it, or free it through a fixed heap. It exposes only `.len`, `get(index)`, and `set(index, value)`, and those operations use direct near-RAM loads/stores rather than REU transfers. `FarView.flush(local)` copies a whole compatible near view back to the far view's REU base. `FarView.flushRange(start, local)` copies exactly the near view's byte count back to the far view at `start`; runtime out-of-bounds flush ranges are invalid behavior in this slice. Materialization is explicit heap-backed allocation; the user remains responsible for resetting or otherwise managing the chosen near heap.

REU memory is not near-addressable RAM. Raw helpers, far heap copy helpers, typed far views, and materialization APIs move bytes between normal C64 RAM and REU addresses; source code cannot form a `*T` to REU memory or treat a far address as an ordinary pointer. Public `FarPtr(T)`, `FarSlice(T)`, dirty tracking, and module loading are future slices.

The first dynamic-module artifacts are still loader-free: `zag64_module` writes a JSON sidecar with exports, stable export ordinals, ordered dependency ordinals, sections, and metadata-only relocation records, plus a binary `.z64mod` sidecar with a deterministic header, export/dependency/section/relocation tables, checksum, and jump-table-first payload. Relocation discovery uses explicit compiler-emitted anchors for supported module-local absolute operands and split rodata address immediates; it is not C64 OS-style byte scanning. `zag64_options.modules` can now declare a future page-aligned C64 load window plus a page-aligned REU module cache, and sidecars record those loader requirements when module metadata is present.

When loader metadata is present, `zag64c compile` also writes `out.prg.z64mod.relocsim.json`. That report applies `abs16`, `lo8`, and `hi8` relocation records to an in-memory copy of the jump-table-first payload at the configured load window and records before/after operand bytes plus a checksum.

`z64.module.load("id")` is the first runtime use of the module REU cache. It stages the current module payload into the configured REU cache, copies it back into the configured C64 load window, patches the jump table and relocation operands with the same target math as the simulator, restores any saved current-module state ranges, marks the current-module registry row as loaded, and sets active row `0`. `z64.module.loadFromDisk("id", "filename")` adds the first KERNAL-backed route: KERNAL `LOAD` reads a generated payload PRG into a configured C64 staging buffer, then the same REU-cache-to-window copy and relocation patch path runs. Host EMU and VICE both now prove the successful mounted-disk route: the host runner mounts generated payload PRGs in a virtual disk table, language fixtures can mount separately compiled ABI-compatible module sources, and VICE packages the same payload into a D64. `.modules.policy.current.mode = .preload` uses that same route at startup before `main`; `.on_demand` uses it only at explicit current-module `z64.module.call` sites after the call checks that the current module is not loaded. `z64.module.isLoaded("id")` observes the current row, and with `.modules.registry` plus `.modules.disk_manifest` may observe dependency rows. Repeated load calls are idempotent when already active, and `z64.module.unload("id")` saves configured current-module state ranges when row `0` is active before clearing the current loaded/refcount bytes. It does not erase the RAM window, staging buffer, or REU cache. `z64.module.call("id", "export", .{args})` is checked, nullable, and ordinal based: current-module calls use row `0`, while dependency calls require compile-time dependency sidecars so the compiler already knows the dependency row, export ordinal, scalar signature, frame offsets, payload length, and relocation patch bytes. Runtime never parses names or signatures; it only checks loaded state, activates the row into the shared window when needed, and jumps through `load_window + ordinal * 3`. Dependency ids are ordered, duplicate-checked metadata, `.modules.registry.capacity` can make JSON/binary registry plans and target-side loaded/refcount rows, and `.modules.disk_manifest` records current/dependency package filenames in JSON/binary plus a `.z64mod.diskmanifest.json` sidecar. `z64.module.loadDependency("dep_id")` uses that manifest filename to KERNAL-load a dependency payload into staging, copy the loaded bytes into the dependency row's planned REU cache slot, and set that row's loaded/refcount bytes. `.modules.policy.deps.<id>.mode = .preload` runs selected direct dependency row loaders before `main`, in dependency ordinal order, but leaves the shared C64 load window untouched until a later checked dependency call activates a loaded row. Dependency activation saves any configured state for the currently active row before overwriting the shared load window, rebuilds the target payload and relocation patches, then restores the target dependency's saved ranges before dispatch. `z64.module.unloadDependency("dep_id")` saves active dependency state when configured, clears that dependency row's loaded/refcount bytes, and clears the active-row byte only if that dependency row owns the shared load window; it leaves stale REU cache, staging, and window bytes alone, so callability comes from registry state rather than leftover bytes. `.modules.state.current.mode = .persist_in_reu` records a current-module snapshot plan with load-window-relative ranges and an extra REU snapshot slot after the module cache rows; `.modules.state.deps` records dependency snapshot plans in dependency ordinal order using one deterministic REU snapshot slot per dependency after the current snapshot slot. Runtime helpers copy declared current/dependency ranges to REU before active ownership is lost and restore them after payload relocation. This is still intentionally small: no UCI direct loading, no runtime metadata parsing, no banking, no ordinary dotted-call autoload, no dependency graph resolver, and no shared refcount increments/decrements.

The user-facing DLL goal is more idiomatic than the original bring-up API. `z64.module.call("id", "export", .{args})` remains explicit and useful for diagnostics, but source can now bind a module with a comptime identifier and interface declaration, then call exports through dotted syntax. For example, `const MathCore = z64.module.import(.math_core, .{ .add = fn (u8) u8 });` allows `MathCore.add(value)`. Dependency bindings also expose `MathCore.load()`, `MathCore.isLoaded()`, and `MathCore.unload()` over the same manifest-driven disk loader and registry row state; current-module bindings expose the row-`0` equivalents including `loadFromDisk("file")`. This does not change the overlay ABI: the compiler still resolves the id, row, ordinal, signature, and relocation data ahead of time, while runtime only manages REU-cache residency, active-window ownership, and jump-table dispatch.

Performance model:

- Every REU operation has setup cost from programming the registers.
- Larger transfers can beat 6502 RAM-copy loops because the REU performs the movement.
- Tiny scalar reads/writes through REU should remain visibly expensive in the API until storage-view helpers can batch them.

The Peddle host runner simulates a 16 MB REU buffer and the `$DF00-$DF0A` register behavior, including command execution on `$DF01` writes. Full VICE automation uses the existing sibling harness and must launch VICE with a 16 MB REU: `-reu -reusize 16384`.
