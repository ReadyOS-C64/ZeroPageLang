# ZeroPage REU, Heap, Stack, And Dynamic Module Roadmap

## Summary

This document records the staged roadmap for ZeroPage's memory evolution. It is a planning artifact only: this pass does not implement compiler, runtime, emulator, or module-loader changes.

The long-term direction is:

1. colocated static storage,
2. scalar software stack ABI,
3. raw REU runtime and host simulation,
4. near RAM heaps and multiple allocators,
5. far REU heaps and storage views,
6. REU-backed dynamic modules / DLL-style loading.

Zig syntax remains the front door wherever possible. REU heaps, far pointers, loadable modules, relocation, registries, and module lifetimes are ZeroPage-specific semantics layered on top of valid Zig-shaped source.

## Guiding Constraints

- Keep current `c64_static` behavior available for small, fast, non-recursive programs.
- Treat REU as a fast bulk-transfer memory tier with setup cost, not as directly addressable RAM.
- Keep hidden allocation forbidden. Memory-owning APIs must make allocator, region, or far-storage policy visible.
- Use source metadata as the first configuration mechanism. CLI/linker overrides can be added later after precedence rules are worth the complexity.
- Use compiler-emitted relocation tables for dynamic modules, not C64 OS-style byte scanning.
- Treat C64 OS as a design reference, not a binary compatibility target.

## Ordering Rationale

The order is deliberate:

1. Colocated static storage comes first because the current global static tail is the main blocker for loadable modules. It can be changed while preserving today's program behavior.
2. Scalar stack frames come next because module exports, recursion, and reentrant callbacks need call-lifetime storage before a DLL ABI can be honest.
3. Raw REU support comes before heaps and modules because both far data and module caching depend on reliable chunk transfer.
4. Near heaps come before far heaps so allocator ownership, failure, and region validation are proven in directly addressable memory.
5. Far heaps come before DLL modules so the project has a tested REU memory abstraction, staging buffers, and bulk-copy discipline.
6. Dynamic modules come last because they combine all prior pieces: section ownership, stack ABI, REU transfer, allocation, relocation, registry state, and loader buffers.

This roadmap intentionally avoids starting with dynamic modules. Doing so would force unresolved decisions about storage lifetime, frame ABI, staging buffers, and REU simulation into one large change.

## Zig-Natural Boundaries Versus ZeroPage Runtime Boundaries

Normal Zig modules are source/package/namespace boundaries, not runtime loading units. In Zig, this:

```zig
const ai = @import("enemy_ai.zig");
```

means compile-time source composition. `pub` declarations form the public API of that namespace, private declarations stay private, and the compiler can analyze/specialize the whole dependency graph.

ZeroPage should preserve that natural source shape:

```zig
const ai = @import("enemy_ai.zp64");

pub fn main() void {
    ai.updateEnemies();
}
```

The runtime-loadable module boundary is custom ZeroPage linkage. It should be opt-in metadata layered over valid Zig-shaped source, not a changed `@import` syntax. Most imports remain static. A loadable import becomes a separately compiled relocatable object with concrete exports, dependency metadata, and runtime loader participation.

Good initial split:

- Static Zig-shaped modules: constants, types, small helpers, generic/comptime-like patterns, and code that must always be resident.
- Loadable ZeroPage modules: optional screens, drivers, large subsystems, debug tools, alternate implementations, AI passes, editors, content loaders, and DLL-like services.
- REU data heaps: large mutable datasets that may be used by static or loadable code but are not themselves code modules.

Loadable modules should initially export only concrete functions and concrete data layouts. Generic/template-like declarations remain statically linked until ZeroPage has a deliberate specialization and export model.

## Shared Metadata Model

All later stages should use one source metadata model rather than unrelated feature-specific knobs. Start with valid Zig-shaped declarations:

```zig
pub const zeropage_options = .{
    .memory = .{
        .reserved = .{
            .loader_buffer = .{ .addr = 0xc000, .size = 0x0100 },
        },
    },
    .stack = .{ .base = 0xc800, .size = 0x0400 },
    .abi = .{ .default_frame = .static },
    .heaps = .{},
    .reu = .{},
    .modules = .{},
};
```

Minimum validation rules:

- Regions must not overlap unless the profile explicitly allows a banked/alternate visibility relationship.
- Zero-page claims must be explicit and recorded.
- Runtime buffers, stack, heaps, module windows, screen RAM, color RAM, KERNAL/BASIC-visible areas, and raw/banked areas must be checked in one memory-layout pass.
- Source metadata is primary in v1. CLI/linker overrides may come later, but must define clear precedence and must be recorded in the map output.

Map output should grow into a durable contract. `out.zpmap.json` should eventually record:

- target profile and memory reservations,
- section ranges by owner and lifetime,
- stack base/size and zero-page stack pointer locations,
- heap regions and allocator kinds,
- REU heap ranges and module cache ranges,
- module ids, exports, dependencies, relocation counts, and load windows,
- runtime helpers linked into the final PRG.

## 1. Colocated Static Storage

Move today's global static slots into explicit owner sections while preserving the current ABI behavior.

Goals:

- Group static storage by owner: function, source module, or future loadable module.
- Preserve current `c64_static` semantics at first: non-reentrant, static params/locals/scratch, no recursion.
- Require future loadable-module static data to live with the module image rather than in one global tail section.
- Distinguish storage categories: code, rodata, initialized data, bss, static frame slots, scratch temps, return slots.
- Extend generated map metadata to record owner, section, address, size, and lifetime.

Important nuance:

Colocation is not the same as stack lifetime. A function-local `var` under `c64_static` may move near its function or module in the generated output, but it still has static lifetime and is still not reentrant.

Static storage categories need separate lifetime rules:

- `rodata`: constants, string tables, jump tables; colocated with code and not written back.
- `data`: initialized mutable storage; copied into the owner section on load.
- `bss`: zeroed mutable storage; reserved and initialized by startup or module load.
- static frame slots: params/locals/scratch for functions that select static frame policy.
- return slots: aggregate/scalar return storage when not returned purely in registers.
- persistent state: mutable module state that must survive unload only when explicitly configured.

For future REU-cached modules, distinguish the pristine module image from mutable module instance state. Code and rodata can remain cached immutable in REU. Mutable state can be discarded on unload by default, or snapshotted back into REU when a module opts into persistence.

Initial acceptance shape:

- Existing programs behave the same.
- Generated labels and maps make section ownership visible.
- Unsupported recursion/reentrancy remains rejected unless a stack ABI is selected later.

Implementation slices:

1. Done: introduce internal section ownership metadata without changing emitted assembly order.
2. Done: emit `.zpmap.json` metadata from that ownership model.
3. Done: move function-owned static slots next to function-owned emission where safe.
4. Done: move source-module-owned rodata constants into module groups.
5. Keep loadable-module section grouping and binary sidecars loader-free until relocation records and a runtime loader exist.

## 2. Scalar Software Stack ABI

Add an optional software stack ABI for scalar params, locals, and compiler scratch. This is the bridge toward recursion, callbacks, and dynamic-module exports.

Example metadata:

```zig
pub const zeropage_options = .{
    .stack = .{ .base = 0xc800, .size = 0x0400 },
    .abi = .{ .default_frame = .static },
};
```

Frame policies:

- `.static`: use compiler static slots.
- `.stack`: use the software stack for supported scalar frame values.
- `.auto`: allow the compiler to choose within target/profile constraints.

Function-level metadata should allow method-by-method control without inventing non-Zig annotation syntax:

```zig
pub const zeropage_options = .{
    .abi = .{
        .default_frame = .static,
        .functions = .{
            .draw = .{ .frame = .static },
            .update = .{ .frame = .stack },
            .handleIrqCallback = .{ .frame = .stack },
        },
    },
};
```

This should be treated as ABI/frame policy, not merely "where locals go". The policy controls params, locals, compiler scratch, aggregate return strategy when supported, reentrancy eligibility, and whether static storage may be global, function-local, or module-local.

Scope for v1:

- Stack-supported types: `u8`, `i8`, `bool`, `u16`, `i16`, `usize`, and near pointers.
- Stack v1 includes scalar params, scalar locals, and scalar compiler scratch temps.
- Aggregate stack frames are out of scope for v1. Structs, arrays, unions, strings, and aggregate return slots can remain static or module-local until scalar frames are proven.
- Recursion, reentrant callbacks, and dynamic-module exports should require stack ABI or an explicit documented exception.
- Mixed calls must be supported through compiler-generated bridges between static-frame callers/callees and stack-frame callers/callees.

Important nuance:

The 6502 hardware stack remains too small and too special-purpose for normal ZeroPage frames. The software stack should live in normal RAM and use configured zero-page state for its pointer.

Expected policy choices:

- Tiny leaf functions may stay static or register-only for speed and size.
- Recursive functions must use stack frames.
- Reentrant callbacks and interrupt-callable functions should use stack frames or a separately documented interrupt ABI.
- Loadable module public exports should default to stack frames once dynamic modules exist.
- Private helpers inside loadable modules may use module-local static slots if they are not reentrant.
- Hot loops may deliberately choose static absolute slots when the module/lifetime rules allow it.

Rule of thumb:

Stack is for call lifetime. Module-colocated statics are for module lifetime. REU persistence is for explicitly requested longer-than-loaded lifetime.

Implementation slices:

1. Done: add metadata parsing/validation for stack base, stack size, and per-function frame policy, while keeping `.static` as the only executable policy.
2. Done: add a frame-layout planner for scalar params/locals/scratch without changing codegen.
3. Done: emit prologue/epilogue for leaf `export fn main`, with explicit ZeroPage software stack `sp`/`fp` zero-page reservations, upward growth, frame-relative scalar loads/stores, and leaf-only diagnostics.
4. Done: support static caller to non-exported leaf stack helper bridges, including scalar argument copy, caller-owned frame release, and return-register preservation through compiler scratch.
5. Done: support stack caller to static callee bridges, including scalar argument copy into static param slots, software-stack `fp` save/restore, and nested static-to-stack preservation.
6. Done: support direct stack-to-stack calls with nested frame ownership, caller-frame argument scratch, and caller `fp` preservation.
7. Done: support self-recursive and mutually recursive scalar `.stack` calls.
8. Done: add checked software-stack overflow guards and a generated `BRK` trap before executable stack reservations.

With the scalar software-stack foundation now supporting nested calls, recursion, and checked overflow, the next roadmap slice should move to raw REU runtime support.

## 3. Raw REU Runtime

Add low-level REU helpers before heaps or dynamic modules depend on them.

Initial API surface:

```zig
ZeroPage.reu.present() bool
ZeroPage.reu.copyC64ToReu(c64_addr: u16, reu_addr: u24, len: u16) void
ZeroPage.reu.copyReuToC64(reu_addr: u24, c64_addr: u16, len: u16) void
ZeroPage.reu.swap(c64_addr: u16, reu_addr: u24, len: u16) void
ZeroPage.reu.compare(c64_addr: u16, reu_addr: u24, len: u16) bool
ZeroPage.reu.fill(reu_addr: u24, value: u8, len: u16) void
```

Additional helper families to consider after the raw core:

- Chunking helpers for transfers larger than an available staging buffer.
- Typed helpers such as `copyValue`, `copySlice`, `readByte`, `writeByte`, `readWord`, and `writeWord` for tests and low-frequency control paths.
- Checksum/verify helpers for module loading.
- Debug-only transfer counters to prove bulk paths are being used.
- Probe helpers to detect REU presence and usable size.

Performance model:

- REU transfers have setup cost for each operation.
- Tiny field-sized transfers are convenient but expensive per byte.
- Larger transfers can beat 6502 RAM-copy loops because the REU performs DMA-like movement.
- APIs should nudge hot paths toward bulk transfers, materialization, and flushes rather than repeated scalar reads/writes.

The source-level API may make REU data feel pleasant, but the type/API should keep far-memory cost visible. A line that looks like a scalar field update may imply an REU setup, transfer, local mutation, and transfer back; that is acceptable for occasional use but not the preferred hot-loop shape.

Runtime and test infrastructure:

- Provide configurable staging buffers for disk/module loading and chunked transfers.
- Implement real REU register helpers for target C64.
- Add a non-real-REU fallback profile for development when possible.
- Extend the Peddle-based host emulator with simulated REU memory and `$DF00-$DF0A` register behavior.
- Keep VICE REU tests optional and environment-gated.

Implementation slices:

1. Done: define REU register constants and host-emulator register behavior.
2. Done: add a 16 MB host REU memory simulation and tests for register-driven copy/swap/compare/fill.
3. Done: add target runtime routines for present/copy/swap/compare/fill using `$DF00-$DF0A`.
4. Done: add ZeroPage built-in module surface for `ZeroPage.reu`, with literal-only 24-bit REU addresses for v1.
5. Done: add a VICE smoke test for real REU transfer through the existing 16 MB REU harness path.
6. Add transfer counters/checksum helpers only after the core copy path is stable.

With raw REU transfers proven, the next roadmap slice moved to near RAM heaps and named allocators. Near heaps give the project allocator configuration, region validation, allocation-failure behavior, and API shape before far REU heaps add the extra cost of staging and far handles.

## 4. Near RAM Heaps

Add ordinary C64 RAM heaps before far heaps so allocator APIs and ownership rules are proven locally.

Example metadata:

```zig
pub const zeropage_options = .{
    .heaps = .{
        .main = .{ .region = .{ .addr = 0x9000, .size = 0x2000 }, .kind = .arena },
        .sprites = .{ .region = .{ .addr = 0xc000, .size = 0x0800 }, .kind = .fixed, .block = 64 },
    },
};
```

Allocator families:

- Arena/bump allocator first.
- Fixed-block allocator next.
- Free-list allocator remains optional and must not be linked unless directly imported or configured.

Rules:

- Multiple named near heaps may exist.
- Near heap allocations may return ordinary near pointers/slices because the CPU can directly address the memory.
- Heap regions must be checked against code, static sections, stack regions, zero-page reservations, screen/color RAM, and configured runtime buffers.
- Allocation failure currently returns `null` through `?[*]u8`; `error.OutOfMemory` should wait until ZeroPage has error unions and `try`.
- No library or language feature may allocate implicitly.

Implementation slices:

1. Done: add heap region metadata parsing and overlap validation for multiple named near heaps.
2. Done: add arena allocator helpers returning nullable many-item `u8` near pointers through `allocBytes`.
3. Done: add allocation failure tests, runtime zero-length behavior, and `reset` reuse behavior.
4. Done: validate heap regions against low memory, I/O and REU register space, software stack regions, other heaps, and final compiled PRG range.
5. Done: add fixed-block allocator with explicit fixed-heap `free`, free-list reuse, reset, and invalid-free behavior documented as unchecked.
6. Add free-list allocator only when a concrete use case justifies it.

With arena and fixed-block near heaps proven through unit, host-emulated, e2e, section-marker, and VICE coverage, the next roadmap slice should move to far REU heaps and storage views. General near-RAM free-list allocation remains optional until a concrete use case justifies the code size and validation cost.

## 5. Far REU Heaps And Storage Views

Add REU-backed allocators for large data, including arrays of structs, without pretending REU pointers are normal near pointers.

Example source shape:

```zig
var far = try ZeroPage.reu.heap("assets").alloc(Enemy, 100);
var local = try ZeroPage.heap("main").alloc(Enemy, 100);

try ZeroPage.mem.copy(local, far);
updateEnemies(local);
try ZeroPage.mem.copy(far, local);
```

Types and APIs:

- Add `FarPtr(T)` and `FarSlice(T)` handles with `u24` address plus length/capacity metadata.
- Do not allow `FarPtr(T)` or `FarSlice(T)` to decay into ordinary `*T` or `[]T`.
- Provide `get`, `set`, `copyTo`, `copyFrom`, `materialize`, and `flush`.
- Support array-of-struct layout in REU using the same flattened layout rules as near RAM storage.
- Encourage storage-view APIs so gameplay code can work against RAM or REU-backed collections while still making far-memory cost visible.

Preferred access tiers:

- Occasional scalar/field access: convenient, but setup cost dominates.
- Record staging: `get` one struct, mutate locally, `set` it back.
- Bulk materialization: copy a range or entire collection into near RAM, run hot logic there, then flush back.

Example storage-view style:

```zig
fn updateEnemies(enemies: anytype) void {
    var i: u8 = 0;
    while (i < enemies.len) : (i += 1) {
        var enemy = enemies.get(i);
        enemy.hp -= 1;
        enemies.set(i, enemy);
    }
}
```

For near RAM, `get`/`set` can lower to direct memory access. For REU, `get`/`set` stages records through REU transfers. For a materialized near copy, the same gameplay code runs at near-RAM speed.

Implementation slices:

1. Done: add internal 24-bit REU heap region support without exposing broad user-level `u24` arithmetic.
2. Done: add an opaque compiler-known far byte handle and compile-fail near-pointer conversion/index/deref tests.
3. Done: add far arena allocation with explicit `zeropage_options.reu.heaps` metadata.
4. Done: add raw `copyToC64`/`copyFromC64` for far byte handles.
5. Done: add typed struct-array layout for `get`/`set` using opaque far views and runtime-owned staging storage.
6. Done: add whole-view `materialize`/`flush` through a named near arena heap using opaque `NearView(T)` handles.
7. Done: add typed range `materializeRange`/`flushRange` so large far collections can be processed in near-RAM windows.
8. Done: add metadata-only dynamic-module descriptors after the range API settled, proving the next lane without adding loader behavior.
9. Add storage-view examples only after the generated code paths are proven.

## 6. Dynamic Modules / DLL Pattern

Add DLL-like modules after colocated storage, stack frames, REU transfer, and heap foundations are stable.

File and loading model:

- Add `.zpmod` as a custom SEQ-like module payload, not a PRG wrapper.
- All dynamic libraries load through REU first, then into page-aligned C64 RAM windows for execution.
- Use KERNAL disk file loading first.
- Reserve future UCI/Ultimate direct-load paths behind the same loader API.
- Support metadata choices for preload-at-start versus on-demand loading.
- Dynamic libraries always pass through REU as the backing cache. The loader may preload selected modules at app start, load all configured modules at app start, or defer loading until first use.
- The first disk format is a custom SEQ-like payload so KERNAL file reads can stream into a staging buffer and then proxy chunks into REU. PRG-style wrappers can be explored later for tooling convenience, but modules are not directly executable where KERNAL loads them.

Module object format:

- magic/version,
- module id and ABI version,
- flags,
- code/data/bss sizes,
- page count,
- relocation table,
- export table,
- dependency list,
- checksum,
- optional debug names.

ABI and relocation:

- Keep the jump table first for stable exported calls.
- Use explicit compiler-emitted relocation tables, not C64 OS-style byte scanning.
- Dynamic-module exports eventually default to stack ABI.
- Private helpers may use module-local static storage when safe and documented.
- Module-local code, rodata, initialized data, bss, static frame slots, and scratch live within the module boundary.
- A loadable module must not depend on global end-of-PRG compiler scratch. Every scratch slot is frame-local, module-local, or explicitly resident runtime state.
- Relocation entries should cover absolute operands, label-address literals, jump-table targets, module-local data references, and imported module stubs.
- Branches should remain within assembled module code and should not require relocation when they are PC-relative.

Runtime registry:

- Track module id, state, ABI version, REU cache address, loaded RAM window, size/page count, refcount, dependency records, flags, and jump-table base.
- Resolve dependency load order before marking a module callable.
- Default mutable module state is discarded on unload.
- Opt-in `persist_in_reu` snapshots mutable state back to REU on unload.
- Registry lookup should support both numeric ids for target compactness and debug/export names for maps and tooling.
- Reference counts are required for shared libraries/services so one subsystem cannot unload a dependency still in use by another.

Loader buffers:

- Reserve configurable near-RAM buffers for KERNAL file reads, module header inspection, relocation patching, checksum verification, and proxying chunks into REU.
- Reuse raw REU chunk-copy helpers wherever possible.
- Keep buffer sizes explicit in source metadata or later linker configuration.

Suggested source shape:

```zig
const EnemyAI = ZeroPage.module.import(.enemy_ai, .{
    .score = fn (u8) u8,
    .think = fn (u8, u8) bool,
});

pub const zeropage_options = .{
    .modules = .{
        .enemy_ai = .{
            .linkage = .loadable,
            .module_id = 3,
            .storage = .reu,
            .load = .on_demand,
            .state = .discard_on_unload,
        },
    },
};

pub fn main() void {
    if (EnemyAI.load()) {
        if (EnemyAI.score(value)) |score| {
            c64.vic.border = score;
        }
    }
}
```

The long-term ergonomic target is a typed module binding/interface, not stringly runtime dispatch. Source may eventually name modules with comptime identifiers such as `.enemy_ai` and call exports through generated bindings like `EnemyAI.score(value)`. Those bindings are sugar over the same compile-time-known facts already proven by `ZeroPage.module.call`: dependency row, export ordinal, scalar signature, frame offsets, return shape, payload length, and relocation patch records. Runtime must still do only residency work: loaded-row checks, optional activation from REU into the load window, relocation patching when activation is needed, and `JSR load_window + ordinal * 3`. The target C64 runtime should never parse module names, method names, signatures, JSON, binary metadata, or reflection tables.

The explicit `ZeroPage.module.call("id", "export", .{...})` API remains the bring-up and diagnostic surface while loader semantics are still evolving. A future typed-binding slice should lower to that proven machinery without changing the ABI. It should happen after dependency lifecycle and active-window ownership rules settle, so a nicer public API does not freeze the wrong failure or refcount semantics.

Implementation slices:

1. Done: emit metadata-only main-source module descriptors and `out.prg.zpmod.json` sidecars with scalar stack exports, dependency records, section ranges, and an empty relocation table.
2. Done: add a binary `.zpmod` writer for one module with deterministic header/tables, additive checksum, jump-table-first payload, no runtime loading, and no relocations/imports beyond the metadata table.
3. Done: add stable source-order export ordinals and metadata-only relocation-record discovery for module-local `abs16` references.
4. Done: refine relocation records for split label-address immediates targeting module rodata, with distinct `lo8`/`hi8` records and diagnostics for unsupported address targets.
5. Done: add loader-window and REU-cache metadata validation, plus JSON/binary sidecar loader requirement records, before runtime loading.
6. Done: add a non-executing relocation-application simulator that copies selected payload bytes into a configured window image and applies records off-target, emitting `.zpmod.relocsim.json`.
7. Done: add first runtime `ZeroPage.module.load("id")` for the current module, copying a jump-table-first payload through the configured REU cache into one C64 load window and applying `abs16`/`lo8`/`hi8` relocation patches.
8. Done: add a minimal current-module registry record with loaded state, reserved refcount, REU cache/window constants, idempotent `load`, and `ZeroPage.module.isLoaded("id")`.
9. Done: add explicit `ZeroPage.module.unload` for the one current-module record, clearing loaded/refcount state without erasing the load window or REU cache.
10. Done: keep selected-payload relocation records covered by the runtime load-window bring-up slices; any remaining imported-stub and selected-payload closure work is tracked explicitly in final slice 61 below.
11. Done: lower static-frame calls to current-module scalar stack exports through checked `ZeroPage.module.call`, loaded-state guards, and relocated jump-table dispatch.
12. Done: add first KERNAL-backed `ZeroPage.module.loadFromDisk("id", "filename")`, with a configured C64 staging buffer, generated disk-payload PRG sidecar, KERNAL `SETNAM`/`SETLFS`/`LOAD`, REU proxying, and the existing relocation patch path.
13. Done: add mounted-disk/D64 VICE proof for successful KERNAL file loading without embedded fallback, including generated D64 packaging and C64 filename-byte validation.
14. Done: add current-module load policy metadata with `.manual` and startup `.preload`, using the existing mounted-D64 disk loader path before `main`.
15. Done: add `.on_demand` policy for explicit `ZeroPage.module.call` sites, reusing the mounted-D64 disk loader when the current module is unloaded and returning `null` if the lazy load still fails.
16. Done: add dependency metadata validation with duplicate rejection, stable source-order dependency ordinals, and JSON/binary sidecar parity while keeping executable loader APIs empty-deps-only.
17. Done: add the first multi-module registry metadata plan with explicit capacity, current/dependency rows, dependency edges, JSON/binary sidecar records, and no dependency runtime behavior.
18. Done: backfill the host EMU loader harness so KERNAL `LOAD`, startup preload, on-demand disk loading, unload/reload, REU-cache bytes, load-window bytes, registry state, and separately compiled ABI-compatible module payloads are proven under Peddle as well as VICE.
19. Done: add dependency disk-manifest metadata and packaging sidecars with current/dependency filenames in dependency ordinal order, while keeping dependency loading and dynamic dependency calls unsupported.
20. Done: add target-side dependency registry rows with current/dependency loaded/refcount bytes, row `0` compatibility labels, dependency-row `isLoaded`, manifest filename comments, and planned REU cache slot constants.
21. Done: add manifest-driven dependency disk loading into dependency REU cache slots, using disk-manifest filenames, target-side dependency rows, KERNAL staging, and REU cache-slot copies while keeping dependency rows non-callable.
22. Done: add compile-time-known dependency late dispatch through jump-table ordinals, with dependency sidecar validation, row activation from REU cache into the shared load window, active-row ownership, and no runtime reflection.
23. Done: add dependency unload/refcount ownership for the current target-side registry table, with `ZeroPage.module.unloadDependency("dep_id")`, dependency row loaded/refcount clearing, active-row clearing only for the owning dependency row, stale bytes remaining non-callable, and reload-after-unload proof.
24. Done: add typed dependency method bindings, e.g. `const MathCore = ZeroPage.module.import(.math_core, .{ .add = fn (u8) u8 });`, lowering dotted calls to existing dependency ordinal dispatch with no runtime reflection.
25. Done: add typed dependency lifecycle methods (`Binding.load()`, `Binding.acquire()`, `Binding.isLoaded()`, `Binding.release()`, `Binding.unload()`) over the existing dependency row helpers.
26. Done: add typed current-module binding parity over current `load`, `loadFromDisk`, `isLoaded`, `unload`, and checked ordinal dispatch.
27. Done: add current-module persistent-state snapshot metadata with `.modules.state.current`, sidecar-visible load-window-relative ranges, and an extra REU snapshot slot after planned registry rows.
28. Done: add executable current-module state save/restore using the snapshot plan, saving active row `0` before unload or dependency activation and restoring after current-module load/loadFromDisk/reactivation.
29. Done: add dependency persistent-state snapshot metadata with `.modules.state.deps`, dependency-ordinal snapshot slot planning, JSON/binary sidecar records, and validation before runtime hooks own dependency mutable bytes.
30. Done: add executable dependency state save/restore hooks, saving an active dependency before another row overwrites or invalidates the shared window and restoring the target dependency after activation.
31. Done: add dependency preload policy so selected direct dependencies are KERNAL-loaded into their REU cache slots before `main` without becoming active until called.
32. Done: add dependency on-demand policy for explicit dependency calls, reusing the manifest-driven row loader only when a direct dependency row is unloaded.
33. Done: add dependency refcount ownership for direct dependency rows, then refine it so load/policy/graph paths are idempotent ensure operations while `acquireDependency` / typed `Binding.acquire` are the explicit refcount increment path up to `255`; release/unload decrements until final release clears callability.
34. Done: add dependency graph metadata planning with enum-literal graph nodes, cycle validation, manifest coverage for transitive rows, deterministic sidecar row/edge order, and no runtime graph loading yet.
35. Done: add manifest-driven dependency graph loading, using graph metadata to load prerequisites plus a requested direct dependency into REU cache slots with rollback, while keeping transitive exports non-callable.
36. Done: add graph-aware dependency on-demand policy, where `.modules.policy.deps.<id> = .{ .mode = .on_demand, .graph = true }` routes only the cold unloaded explicit-call path through `loadDependencyGraph`, then activates the direct dependency through the existing ordinal dispatch path.
37. Done: add graph-aware dependency preload policy, where `.modules.policy.deps.<id> = .{ .mode = .preload, .graph = true }` runs the graph loader from startup so prerequisites and the direct dependency become REU-cache-resident before `main` without activating the shared load window.
38. Done: add typed dependency graph lifecycle binding, where `Binding.loadGraph()` lowers to the same explicit `loadDependencyGraph` helper without target-side names, reflection, transitive export calls, or new runtime state.
39. Done: add explicit dependency graph acquire ownership, where `ZeroPage.module.acquireDependencyGraph("dep_id")` loads or increments every row in the requested graph, rolls back refs acquired by the call on failure, and keeps transitive rows non-callable until an explicit direct dependency activation.
40. Done: add explicit dependency graph release ownership, where `ZeroPage.module.releaseDependencyGraph("dep_id")` releases graph rows in reverse topological order, clears active-row ownership only on final row release, and leaves stale REU/load-window bytes non-authoritative.
41. Done: add typed dependency graph ownership bindings, where `Binding.acquireGraph()` and `Binding.releaseGraph()` lower to the same explicit graph ownership helpers while preserving compile-time-known ordinal dispatch and zero target-side reflection.
42. Done: add graph-node dependency sidecar validation, where compile-time sidecars may describe transitive dependency graph rows before those rows become callable, while unknown graph-node ids and invalid sidecar ABI/window/signature data are rejected.
43. Done: add low-level graph-node dependency calls, where explicit `ZeroPage.module.call("graph_node", "export", .{...})` uses compile-time sidecars to resolve the transitive row, export ordinal, scalar frame, and relocation bytes; runtime only checks loaded/active state and never parses graph metadata.
44. Done: add typed graph-node module bindings, where module-scope imports for transitive graph rows validate against compile-time sidecars and lower dotted calls to the same row/ordinal dispatch path, while lifecycle and graph ownership methods remain direct-root-only.
45. Done: add multi-window metadata, where `.extra_load_windows` and `.window_assignments` validate ordinary C64 RAM windows and expose row-to-window planning in sidecars before runtime activation uses more than `.main`.
46. Done: add window-aware module activation, where dependency and graph-node rows activate into their assigned C64 RAM window, patch relocations against that window base, use per-window active-row bytes, and dispatch through `assigned_window.addr + ordinal * 3` without target-side window names or reflection.
47. Done: add typed multi-window module bindings, where dependency and graph-node dotted calls reuse the same assigned-window activation, persistent-state save/restore, and per-window active-row behavior as low-level calls.
48. Done: add BASIC-under-RAM module window metadata, where `.bank = .ram_under_basic` is parsed, validated for `$a000-$bfff`, recorded in JSON/binary sidecars, and covered by demo `86`.
49. Done: add current-module BASIC-bank runtime, where row `0` load, disk-load, reactivation, unload state-save, and ordinal dispatch locally save/restore `$0001` while executing from RAM under BASIC.
50. Done: add dependency BASIC-bank module windows, where dependency and graph-node activation, persistent-state save/restore, typed bindings, and ordinal dispatch use the assigned window's bank mode without target-side names or reflection.
51. Done: add KERNAL-under-RAM module window metadata, where `.bank = .ram_under_kernal` is parsed, validated for `$e000-$ffff`, recorded in JSON/binary sidecars, and covered by demo `89` before executable HIRAM wrappers land.
52. Done: add current-module KERNAL-bank runtime, where row `0` load, disk-load, reactivation, unload state-save, and ordinal dispatch locally save/restore `$0001` and processor status while executing from RAM under KERNAL.
53. Done: add dependency KERNAL-bank module windows, where direct dependency and graph-node activation, typed bindings, state save/restore, and ordinal dispatch use assigned `$e000-$ffff` windows with local HIRAM wrappers and per-window active-row ownership.
54. Done: add KERNAL-ROM export safety metadata, where JSON and binary sidecars record `requires_kernal_rom`, sidecar parsing defaults older metadata to false, and current/dependency exports assigned to `.ram_under_kernal` reject unsafe reachable KERNAL-backed helpers unless a narrow trampoline-safe path exists.
55. Done: deduplicate BASIC/KERNAL bank wrappers, where load, activation, state, and ordinal dispatch paths call shared enter/exit helpers, KERNAL status is saved in runtime data instead of left on the hardware stack, and return `A`/`X` remain preserved across bank restoration.
56. Done: add KERNAL-bank hardening coverage across unit/backend validation, parser/sidecar compatibility, compile-fail diagnostics, host emu, small-demo e2e, section markers, and VICE plan assertions for `$0001` restoration, stale-call non-callability, and visible success output.
57. Done: add current-module KERNAL console trampolines, where `.ram_under_kernal` exports may print literal/string console output through payload-local trampoline helpers while keyboard, disk, raw KERNAL, inline asm, and unsupported value-format paths remain compile-fail boundaries.
58. Done: add dependency KERNAL console trampolines, where dependency sidecars preserve `kernal_trampoline_safe`, assigned KERNAL-bank activation relocates console helper data and internal helper branches, and dependency exports can print through `$e000-$ffff` trampoline code before returning scalar values.
59. Done: add full hardening/trampoline coverage across sidecar JSON/binary metadata, dependency sidecar parsing, backend and parser diagnostics, host emu fixtures, demos `92` through `94`, section-marker assertions, and VICE plans with `$0001` restoration checks.

Final pre-UCI/Ultimate slices:

60. Add KERNAL trampoline ABI cleanup and payload-size pass, documenting/enforcing payload-local console state, emitting only reachable console trampoline helper bodies, keeping all helper data/internal jump operands relocation-anchored, and recording the cost before adding broader KERNAL-backed APIs.
61. Close relocation/imported-stub/selected-payload gaps, including any imported module stub records and edge cases discovered by multi-window or KERNAL-trampoline activation, while proving patchers only write inside the active load-window payload.
62. Consolidate the banked module safety matrix for visible, BASIC-under-RAM, and KERNAL-under-RAM windows across current-module, dependency, and graph-node rows, preserving `$0001`, processor status, per-window active rows, state save/restore, and stale non-callability.
63. Reconcile roadmap and current-state documentation after the final banking/trampoline cleanup, including `AgentWorking/NEXT_FEATURE_PLAN.md`, overlay/memory/language/ABI docs, testing coverage notes, and durable learnings.
64. Run the pre-UCI stabilization gate: full relevant build, host emu, sidecar/section-marker, optional VICE, and size/liveness checks, then leave only explicitly post-core work in the backlog.

Post-core parking lot:

- UCI/Ultimate direct loading and any direct disk-to-REU backend behind the existing loader abstraction.
- Broad disk, keyboard, or raw-KERNAL trampolines from hidden-KERNAL module code.
- Automatic overlay scheduling, implicit dotted-call autoload, runtime sidecar parsing, or target-side reflection.
- Multiple instances of the same module, self-modifying module code, aggregate stack-frame exports, and generic exports.
- Public `FarPtr(T)`, `FarSlice(T)`, dirty tracking, and any broader far-storage ergonomics not already required by the current loader.

First `.zpmod` implementation should avoid:

- multiple instances of the same module,
- self-modifying module code,
- aggregate stack frames,
- generic exports,
- automatic overlay scheduling,
- direct disk-to-REU Ultimate/UCI paths.

Those are future extensions once the basic loader and relocation ABI are stable.

## Cross-Cutting Runtime Helpers

The runtime should stay separately linkable and emit only helpers that are actually referenced.

Likely helper groups:

- `ZeroPage.mem`: near copy/fill/zero, chunked copy, compare, checksum.
- `ZeroPage.reu`: present, copy, swap, compare, fill, probe size, debug counters.
- `ZeroPage.heap`: arena, fixed-block, optional free-list, region validation support.
- `ZeroPage.far`: typed far handles, materialize/flush, staging helpers.
- `ZeroPage.module`: registry, load/unload, resolve, call/export stubs, dependency handling.
- `ZeroPage.disk`: KERNAL file open/read/close wrappers used by module loading.
- `ZeroPage.uci`: future Ultimate direct-load backend behind the same loader abstraction.

Each helper group should have a liveness test proving unused helpers are not linked into PRGs.

## Failure Modes To Design Explicitly

Every stage should decide how failure is surfaced before code lands.

- Metadata overlap or invalid memory regions: compile-time error.
- Unsupported syntax or invalid near/far conversion: compile-time error.
- Allocation failure: `error.OutOfMemory` where the caller can handle it.
- Missing REU when required: runtime error or compile-time profile error depending on configuration.
- REU transfer out of range: checked profile runtime failure; unchecked profile documented as invalid behavior.
- Stack overflow: checked profile runtime failure; unchecked profile documented as invalid behavior.
- Missing dynamic module file: runtime load error.
- Module ABI mismatch: runtime load error.
- Missing dependency or export: runtime load error.
- Relocation record out of range or corrupt checksum: runtime load error.
- Attempt to call unloaded module: runtime failure in checked profile; generated code may assume explicit load in unchecked profiles.

## C64 OS Reference Notes

C64 OS is a useful design reference for:

- page-aligned relocation,
- jump-table-first modules,
- loader-managed registries,
- shared-library refcounts,
- module and library lifecycle discipline.

ZeroPage should not target C64 OS binary compatibility in this roadmap. Because ZeroPage controls compilation and object metadata, explicit relocation records are a better first fit than C64 OS-style unused-byte page substitution.

C64 OS nuance to keep in mind:

- Its relocation approach is beautifully compact for hand-designed page-aligned components, but it depends on page-byte substitution constraints that are fragile for compiler-generated code.
- Its jump-table-first pattern is still valuable: callers depend on stable entry positions rather than raw internal labels.
- Its registry/refcount model is the right mental model for shared services, even if ZeroPage's object format differs.

Reference reading:

- https://c64os.com/post/relocatable_6502
- https://www.c64os.com/post/sharedlibs
- https://c64os.com/post/distributedjumptable

## Required Test And Documentation Discipline

Every implementation iteration after this planning document must include tests before or with the feature, in the smallest testable increments.

Required tests:

- Compiler unit tests for parsing, metadata validation, codegen shape, ABI selection, section maps, relocation records, and diagnostics.
- Host-emulated end-to-end tests through the Peddle runner for generated PRGs and, once added, simulated REU behavior.
- Compile-fail fixtures for unsupported or unsafe syntax, especially invalid near/far pointer mixing, invalid stack/heap metadata, and unsupported module relocation forms.
- Runtime-fail or assertion fixtures where behavior must fail cleanly, such as allocation failure, stack overflow in checked profiles, or missing module dependencies.
- Optional VICE tests gated by environment for real REU behavior, KERNAL file loading, and dynamic module load/call paths.
- Size and behavior checks when runtime helpers are added, ensuring unused REU, heap, stack, or module helpers are not linked.
- Regression tests for existing language fixtures whenever ABI/storage layout changes risk perturbing labels, scratch slots, static locals, or helper emission.
- Map-output tests for every new memory class or module metadata shape.
- Documentation examples that compile once the corresponding feature is implemented.

Required documentation and notes:

- Update `docs/abi.md` as frame policies, stack ABI, mixed-call bridges, module export ABI, and relocation rules land.
- Update `docs/memory-model.md` as section ownership, stack regions, heap regions, runtime buffers, and REU/far memory classes land.
- Update `docs/reu-overlays.md` as raw REU APIs, far heap APIs, module cache behavior, and loader behavior land.
- Update `docs/language.md` as valid Zig syntax boundaries, ZeroPage metadata declarations, far pointer restrictions, and dynamic-module rules land.
- Update `AgentWorking/LEARNINGS.md` with durable design lessons, tradeoffs, and future-agent guidance after each feature pass.
- Update `AgentWorking/NEXT_FEATURE_PLAN.md` after each landed iteration so it points to the next step, not the completed one.
- If a stage changes generated PRG size, record the baseline and explain the tradeoff rather than hiding it.
- If a stage adds new runtime helpers, document which source constructs cause each helper to be linked.
- If a stage introduces an intentional departure from normal Zig semantics, name the exception in docs and tests.

Before closing any implementation pass:

1. Run the relevant compiler unit tests.
2. Run focused host-emulated fixtures for the feature.
3. Run compile-fail fixtures for rejected forms.
4. Run runtime-fail fixtures when the feature has checked runtime errors.
5. Run the broader `zig build emu-test` suite when ABI, storage, codegen, or runtime helpers changed.
6. Run optional VICE tests only when the local environment supports them.
7. Update docs and `AgentWorking` notes in the same change.
8. Confirm unused helpers are not linked unless the feature deliberately changes runtime liveness.

For docs-only roadmap updates, at minimum inspect the changed Markdown and verify no compiler/runtime files were touched unintentionally.

## Assumptions

- This document is the only intended deliverable for the current pass.
- Source metadata is the first configuration mechanism; CLI/linker overrides can be added later.
- The current static ABI remains available for small fast programs.
- Dynamic-module exports eventually default to stack ABI, while private helpers may use module-local static storage when safe.
- REU is a fast bulk-transfer memory tier with setup cost, not directly addressable RAM.
- Dynamic modules are concrete ABI objects; generic/comptime-heavy Zig-style modules remain statically linked until explicitly lowered into concrete exports.

## Open Future Decisions

These should not block the roadmap document, but each must be decided before its implementation stage lands:

- Exact source metadata grammar and validation diagnostics.
- Whether CLI/linker overrides are allowed in v1, and their precedence over source metadata.
- Exact zero-page locations for software stack pointers and REU/module-loader scratch.
- Whether far data scalar field access sugar is accepted in v1 or deferred until `get`/`set` and materialization are stable.
- Production-grade `.zpmod` checksum algorithm beyond the current simple additive `u16` format-contract checksum.
- Exact export id policy beyond v1 generated source-order ordinals, such as explicit source ordinals or separately versioned ABI ids.
- Whether module ids are numeric-only on target with debug names in maps, or whether target registry stores names.
- Exact module persistence policy names: `discard_on_unload`, `persist_in_reu`, `resident_only`, or equivalents.
- How much of `ZeroPage.disk` is public API versus private module-loader runtime.
- When to introduce Ultimate/UCI direct loading, and how to test it without making it mandatory.
