# REU And Overlays

Raw REU transfers are now implemented as the first overlay-roadmap runtime layer. This is deliberately low-level: it proves the 17xx register path, host simulation, and VICE automation before Zag64 grows heaps, typed far pointers, or dynamic modules.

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
```

For this slice, `reu_addr` must be a literal integer in `0..0x00ff_ffff`; Zag64 does not expose general `u24` variables yet. Literal `len = 0` is rejected so the hardware 64K-transfer special case can be designed intentionally later.

The target runtime programs the 17xx REU registers at `$DF00-$DF0A` and starts transfers by writing the command register `$DF01`. The generated helpers cover C64-to-REU copy, REU-to-C64 copy, swap, compare, and fill. `fill` uses one runtime byte of C64 scratch as a fixed source address and asks the REU to copy that byte repeatedly into far memory.

REU memory is not near-addressable RAM. Raw helpers move bytes between normal C64 RAM and REU addresses; source code cannot form a `*T` to REU memory or treat a far address as an ordinary pointer. Typed far handles, storage views, and bulk materialize/flush helpers are future slices.

Performance model:

- Every REU operation has setup cost from programming the registers.
- Larger transfers can beat 6502 RAM-copy loops because the REU performs the movement.
- Tiny scalar reads/writes through REU should remain visibly expensive in the API until storage-view helpers can batch them.

The Peddle host runner simulates a 16 MB REU buffer and the `$DF00-$DF0A` register behavior, including command execution on `$DF01` writes. Full VICE automation uses the existing sibling harness and must launch VICE with a 16 MB REU: `-reu -reusize 16384`.
