# Oscar64 Zero-Page Strategy And Application-Declared Ownership

Research/design note, 2026-11-10. Compiler implementation is owned by the main
thread; this note does not imply the proposed options are already accepted.
The relevant earlier conversation is `01a1c45f-96b5-79c1-b71a-0c42945b137b`,
2026-11-09, “How does the c64 kernal deal With the ZeroPage and how does oscar64
use and strategize using the ZeroPage?” The user's latest requirement replaces
compiler flags with a main-application `zeropage_options` artifact, analogous to
memory arenas. No allocator ownership should be hidden in CLI switches.

## Verified primary sources

Oscar64 is pinned to `443e3232275d43e02928c5f39681ccf4186afeb8`:

- [MachineTypes.cpp](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/MachineTypes.cpp)
  defines the default compiler register addresses.
- [Compiler.cpp](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/Compiler.cpp#L572)
  selects actual global-variable zero-page regions and extended register layouts.
- [GlobalAnalyzer.cpp](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/GlobalAnalyzer.cpp#L69)
  ranks automatic zero-page global candidates using scaled use counts.
- [NativeCodeGenerator.cpp](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/NativeCodeGenerator.cpp#L72820)
  compacts used register bytes using collision information; its interrupt path
  around line 73184 saves/restores used zero-page state transitively.
- [crt.c](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/include/crt.c#L263)
  initializes memory and performs limited BASIC-state repair on exit.
- [kernalio.c](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/include/c64/kernalio.c)
  directly invokes KERNAL jump-table routines on C64.
- [memmap.c](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/include/c64/memmap.c)
  installs mapping-aware IRQ/NMI trampolines.
- [Manual](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64.md)
  describes source declarations, register preservation, and native optimization.

Original C64 ROM sources are pinned to
`5af165d73077625cbb0ebde68c603d7927a6110f`:

- [rom.cfg](https://github.com/mist64/c64rom/blob/5af165d73077625cbb0ebde68c603d7927a6110f/rom.cfg)
  defines BASIC/KERNAL zero-page segments.
- [kernal/declare.s](https://github.com/mist64/c64rom/blob/5af165d73077625cbb0ebde68c603d7927a6110f/kernal/declare.s)
  defines system workspace, RS-232 pointer pairs, four free bytes and BASIC $FF.
- [kernal/init.s](https://github.com/mist64/c64rom/blob/5af165d73077625cbb0ebde68c603d7927a6110f/kernal/init.s#L72)
  demonstrates that RAMTAS destroys low memory.
- [kernal/save.s](https://github.com/mist64/c64rom/blob/5af165d73077625cbb0ebde68c603d7927a6110f/kernal/save.s#L12)
  reads the SAVE start pointer from the caller-selected zero-page pair.
- [kernal/rs232nmi.s](https://github.com/mist64/c64rom/blob/5af165d73077625cbb0ebde68c603d7927a6110f/kernal/rs232nmi.s#L20)
  shows STOP/RESTORE transferring control into BASIC warm start.

Cached source and SHA-256 provenance are under
`build/optimization-research/zero-page/`. The GitHub connector rejected the
2.5 MB native backend; its same pinned raw URL was retrieved directly instead.
All 28 KERNAL source files were examined for literal low-memory operations;
`kernal-low-literal-accesses.json` records the small audit result. This is a
source audit of the stock ROM, not a promise about replacement ROMs, cartridges,
custom vectors, or arbitrary LOAD destinations.

## What Oscar64 actually does

There are two different resources: an ABI register bank and optional zero-page
global variables. Do not conflate them.

Default register starts are Y spill $02, arithmetic workspace $03, fast parameters
$0D with exclusive end $19, bytecode IP $19, accumulator $1B, addressing pointers
$1F, software SP $23, software FP $25, caller temporaries $43, saved temporaries
$53. These consume BASIC-owned workspace, not the KERNAL's persistent area.
The register layout changes under extended mode; copying an old manual table
without consulting source is unsafe.

Default C64 global zero-page region is **[$F7,$FF)**. Extended mode uses
**[$80,$FF)**. The manual's generic “usually $80–$FF” description is not the
current default selected by `Compiler.cpp`. Explicit and automatic globals share
the available region; the automatic pass deducts explicit allocations first,
then prefers frequently used values, weighting ordinary pointers above scalars
and arrays by their per-byte cost. Initialized globals are excluded from that
automatic path. Copy the resource/cost discipline, not C's storage classes or
Oscar64's exact calling convention.

The native backend uses collision sets to remap used temporaries and can reuse
accumulator bytes. Compiler-marked interrupt functions collect used zero-page
bytes through callees, save them on the hardware stack and restore in reverse
order; SP has a special stack-adjustment path. A first ZeroPage allocator should
be simpler: deterministic unique allocations without lifetime overlay, followed
later by call-graph/interference sharing.

On C64, `kernalio.c`'s banking macros are empty. Its wrappers use the public
KERNAL entries directly and describe CPU register effects; they do not snapshot
the low compiler register bank around every CHROUT/GETIN/LOAD/SAVE call. The
separate bank trampolines preserve CPU state and memory mapping around ROM
interrupt dispatch. They are not whole-zero-page save/restore wrappers.

The startup clears zero-page global storage unless disabled. Exit repairs only
selected BASIC bytes ($54, $13, $16 on the C64 path), rather than restoring the
whole borrowed workspace. Its STOP/RESTORE limitation is documented. ZeroPage
should make its own lifecycle contract explicit instead of silently inheriting
this limitation.

## Ownership facts and usable pools

Ranges below are half-open. “BASIC-compatible” means the BASIC interpreter's
state remains valid, not merely that its ROM is banked in.

| Range | Stock owner | Allocation rule |
|---|---|---|
| [$00,$02) | 6510 DDR and memory/tape port | Always forbidden |
| [$02,$90) | BASIC workspace | 142-byte pool when BASIC is inactive during application execution |
| [$90,$F7) | KERNAL state and scratch | Preserve whenever stock KERNAL calls/IRQ/NMI remain usable |
| [$F7,$FB) | KERNAL RS-232 buffer pointers | Reserve by default; use only with an explicit no-RS-232 contract |
| [$FB,$FF) | Four KERNAL-designated free bytes | Application-owned, subject to its IRQ/library claims |
| [$FF,$100) | BASIC temporary | Reserve initially in all profiles |

Ordinary stock KERNAL routines and its keyboard/cursor/clock interrupt paths do
not treat [$02,$90) as their workspace. That makes a **142-byte BASIC-off pool**
practical while retaining standard KERNAL services. Source-audit exceptions:
RAMTAS/reset is destructive and cannot be treated as an ordinary preserving
service; SAVE reads the explicitly supplied zero-page pointer. External writes
such as loading into a claimed address remain the application's responsibility.
Raw ROM calls and custom vectors need explicit clobber contracts or a
conservative fallback.

Banking BASIC out does not stop a custom handler from using its workspace;
banking KERNAL out does not disable IRQ/NMI delivery. SEI affects IRQ, not NMI.
A “bare” profile therefore requires explicit application interrupt/vector
ownership and no stock-ROM service dependencies, not just a $01 value.

## Suggested source schema and defaults

The main thread accepted this parser-led shape; runtime integration remains
a separate increment:

```zig
pub const zeropage_options = .{
    .zero_page = .{
        .profile = .kernal,
        .ranges = .{
            .{ .addr = 0x02, .size = 0x8e },
            .{ .addr = 0xfb, .size = 4 },
        },
        .reserve = .{
            .{ .addr = 0x70, .size = 0x10 },
        },
        .allocation = .scratch,
        .restore_basic = true,
    },
};
```

Use a handful of clearly defined presets:

1. **Compatibility:** omitted/default policy emits the same code/storage as
   today. It retains fixed $FB/$FC and $FD/$FE pointer scratch and existing
   $F7–$FA software-stack defaults. Document the existing RS-232 restriction.
2. **BASIC-compatible:** only [$FB,$FF), shared between the two existing pointer
   pairs; no broad scalar pool. Full BASIC/KERNAL state stays live. The current
   software-stack convention cannot fit safely in those four bytes; require
   a supported ownership change or reject that combination explicitly.
3. **KERNAL / BASIC-off:** candidates [$02,$90) plus [$FB,$FF), retaining stock
   KERNAL workspace. Fixed pointers claim the four high bytes first, leaving
   142 low bytes minus explicit reservations and active low SP/FP claims. This
   should provide the first real optimization gains. If software stack is used,
   initially require its existing `.stack.zp` pairs explicitly inside the low
   pool; automatic relocation can follow once explicit/default fields are
   distinguishable. An explicit no-RS-232 variant can preserve old SP/FP slots.
4. **Bare:** candidates [$02,$FF) after fixed/user claims, with no BASIC/KERNAL
   service promise and explicit IRQ/NMI ownership. Keep $FF unavailable initially.
   Reject unsupported runtime combinations rather than pretending a declaration
   disables the ROM or interrupts by itself.

A custom range list **replaces** preset candidates; reservation ranges subtract
from it. The selected system profile still bounds what is legal, so custom
ranges cannot silently claim active KERNAL workspace. For an exact physical
pool outside those bounds, require a broader, explicitly implemented ownership
profile. Empty, reversed, duplicate/overlapping, overflowing and hardware-port
ranges are errors, with clear byte/range diagnostics. Adjacent disjoint ranges
are valid. A two-byte slot cannot cross a reserved hole or wrap at $FF; adjacent admitted
ranges form one physically contiguous pool.
Reject conflicts with fixed pointer pairs, explicitly configured SP/FP and other
reserved user bytes instead of ignoring the user's requested reservation.

For consistency with memory arenas, parse this only from the root application,
require compile-time address/size values, preserve Zig syntax validation, and
reject unknown fields/enums. Do not add optimization/range compiler flags.

## Lifecycle, ABI and staged implementation

**First useful increment:** `.kernal` plus explicit ranges/reservations,
deterministic allocation and BASIC entry/normal-return preservation. Choose
private scalar scratch/parameters/locals by estimated hot use per byte. Start
without lifetime sharing, public/exported slots, fixed placements, arrays,
aggregate records or address-taken values. Keep module payload lowering unchanged
until host/module zero-page claims and clobbers are represented in sidecars.
A narrow first pass can allocate only scratch with a proved use contract while
frame selection is developed separately.

Snapshot all borrowed BASIC bytes **before any startup copy/preload/helper writes
or initialization**, then initialize selected persistent state. Run `main` via
an entry shim and restore borrowed bytes on every normal return. Preserve live
return registers if the entry ABI has any, plus stack balance and mapping.
A full ownership declaration is needed before opting out of restoration.
Snapshot/restore only claimed bytes so explicitly reserved user bytes are not
silently overwritten by the lifecycle code.

Normal return preservation does **not** promise asynchronous STOP/RESTORE BASIC
transparency: stock NMI can jump into BASIC without passing the normal epilogue.
Either explicitly document that boundary or implement a restoring interception
before advertising full STOP/RESTORE compatibility. Also reject or model BASIC
ROM calls while borrowed compiler values are live; snapshots at entry/exit are
not sufficient for BASIC calls made in the middle.

Selected zero-page bytes are not initialized by loading the PRG's normal data
segment. Persistent runtime state needs explicit startup initialization; removing
existing `.byte 0` storage without replacing initialization is incorrect. Pure
scratch/local values can omit it only with first-write-before-read proof.

The existing `storage_model.Model` excludes every address below $0200 from
ordinary-RAM identities. The accepted first integration applies allocation late,
after earlier A/Y/pointer/range proofs run on the original owned-RAM layout. A
later pass that reasons directly about the relocated storage needs a trusted,
validated compiler-owned identity path. Do not just mark all system zero page
ordinary RAM. For the first scalar pass,
retain normal absolute indexed addressing or exclude indexed objects: automatic
zero-page indexed encodings wrap differently. Let 64tass select legitimate
scalar zero-page opcodes, and force `@w` where absolute semantics are required.

Preserve source label counters, export names/signatures/ordinals, public ABI,
module relocations and fixed ownership. Maps must show every chosen/fallback
slot, its size/address/range, score/reason, fixed claims, saved-on-return bytes,
remaining capacity and unsupported configuration decisions. This makes explicit
ranges reviewable and allows a later collision/lifetime allocator.

## Required proof and measurement matrix

- Parser: presets, multiple explicit ranges, subtractions, unknown fields and
  enums, empty/overflow/overlap ranges, hardware $00/$01, $FF, pair boundaries,
  root-only settings, conflicts with pointer and stack claims.
- Allocation: deterministic order/ties, fragmented pools, exact-fit/exhausted
  pools, whole-word allocation, spill-to-normal-RAM behavior, explicit required
  allocations rejecting shortage, unchanged omitted-profile binaries.
- Native Peddle: seed all 256 zero-page bytes, enter through `zeropage_entry`,
  execute multiple return paths, assert unclaimed/protected bytes unchanged,
  borrowed bytes restored, exact outputs/visible source storage, live SP and
  decimal/interrupt status behavior. Include nested calls and pointer aliases.
- KERNAL boundary: keep selected values live across console/keyboard/disk calls;
  hook tests check compiler contracts, but real KERNAL proof needs an optional
  batched VICE test. Exercise stock IRQ/NMI, mapping changes and return to BASIC.
- Unsupported bare mode: reject KERNAL/keyboard/disk and unsafe default interrupt
  dependencies until the mode actually installs or delegates the required policy.
- Modules: unchanged legacy payloads/exports; reject independently allocating
  module pools until shared host ownership is represented and verified.
- Performance: compare the same input with compatibility vs `.kernal`, and each
  policy against its pinned prior compiler. Report CPU cycles/instructions,
  PRG bytes, resident bytes, zero-page bytes, entry/exit save/restore/init costs,
  and any lost earlier optimization or layout regression. The normal host runner
  currently starts at `main`; it must explicitly opt into entry-shim execution
  for lifecycle tests, or those tests will miss the preservation code.

Suggested independent implementation ownership: AST/parser/negative tests;
allocator module/pure allocation tests; emitter/storage/map integration; runtime
entry/preservation tests; source examples/perf harness; main-thread final docs,
shared integration and full checkpoint. Shared emitter/parser files should have
one owner each; queue dependent edits and tests rather than overlapping writers.


## Pure policy module implementation status

`src/zero_page.zig` now implements the accepted AST-independent `Options`,
`validate`, `resolve` and `Plan` APIs. It validates profile ceilings, explicit
replacement ranges, exclusions, fixed/software-stack pair collisions and bare
interrupt ownership. Two fixed pointer claims prefer $FB/$FD, otherwise select
deterministic complete contiguous pairs. Compatibility without explicit ranges
also preserves existing valid custom software-stack pairs, not just $F7/$F9.

`Plan.claimScratch` spills whole slots when disabled or exhausted;
`Plan.allocateScratch` sorts benefit/byte using overflow-safe 128-bit cross
products and stable labels. No lifetime overlay is attempted. Actual claims and
normal-return restoration are separate masks: KERNAL-mode claimed BASIC bytes
are restored; bare mode can restore claimed $02–$FA system bytes; $FB–$FE remain
application scratch. Owned claim names have explicit deallocation.

All nine module-specific tests pass with private cache/output directories in
`build/zero-page-agent/`. Parser integration and application lifecycle/map
emission are owned by their designated workers/main thread, so these pure tests
are not an end-to-end KERNAL or BASIC preservation claim.

The worker-owned `src/codegen/tass64/zero_page_backend_tests.zig` adds 12
substantive generation/diagnostic/map tests. These and two root-import tests pass
with no allocator leaks in `build/zero-page-agent/backend-unit-final.log`.
Independent review findings and their verified fixes are recorded separately in
`AgentWorking/ZERO_PAGE_BACKEND_REVIEW.md`.
