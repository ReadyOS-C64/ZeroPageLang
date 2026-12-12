# Memory model

ZeroPage targets one 64 KB C64 address space plus optional REU storage. The compiler validates configured regions against each other and against the final assembled PRG.

## Default C64 layout

| Address | Use |
| --- | --- |
| `$0000-$07ff` | C64 low memory; unavailable to configured heaps and module windows |
| `$0801-$080c` | BASIC stub containing `SYS 2061` |
| `$080d+` | Generated program, static storage, and selected runtime helpers |
| `$f7/$f8` | Default software-stack pointer (`sp`) |
| `$f9/$fa` | Default software-stack frame pointer (`fp`) |
| `$fb/$fc` | Compiler pointer scratch |
| `$fd/$fe` | Compiler string pointer scratch |
| `$d000-$dfff` | C64 I/O; unavailable to heaps and ordinary module windows |
| `$df00-$df0a` | REU registers when an REU is used |

`$d020`, used by the border example, is a VIC-II register rather than compiler-owned storage.

## Source-owned zero-page policy

The main application may declare zero-page ownership in its `memory` block.

```zig
memory {
    zero_page {
        profile = .kernal;
        allocation = .scalars;
        range at 0x02 size 0x18;
        range at 0x40 size 0x20;
        range at 0xfb size 4;
        reserve at 0x40 size 4;
        restore_basic = true;
        interrupts = .system;
    }
}
```

Omission preserves existing binaries and fixed pointer/stack conventions.
There are no compiler flags for this policy. The presets describe ownership:

| Profile | Default candidate bytes | System contract |
| --- | --- | --- |
| `.compatibility` | `$fb-$fe` | Existing runtime ABI; automatic allocation is off by default |
| `.basic` | `$fb-$fe` | BASIC/KERNAL workspace remains reserved |
| `.kernal` | `$02-$8f`, `$fb-$fe` | Application borrows BASIC workspace; documented KERNAL services remain available |
| `.bare` | `$02-$fe` | External caller already owns IRQ/NMI and ROM-service policy before entry |

`$00/$01` and `$ff` are always protected. `range` clauses replace the candidates;
omission selects the preset. `reserve` subtracts application/assembly claims.
These fields contain literal start/size pairs with exclusive ends; empty,
wrapping, overlapping or protected ranges are rejected. Explicit ranges cannot
override system reservations. Application fixed-address bytes inside the pool
**must** be listed in `.reserve`, whether used by literal source pointers, inline
assembly, interrupts or foreign code. For example, an application byte at `$02`
needs `reserve at 0x02 size 1;`; admitting `$02` without this reservation
allows the compiler to claim it. Pointer values do not automatically create
reservations or prove disjointness from compiler claims.

The two required pointer pairs prefer `$fb/$fc` and `$fd/$fe` when available,
otherwise use contiguous pairs in the selected pool. Every generated reference,
including startup copying and string operations, follows the selected aliases.
User literal addresses and inline assembly are not silently rewritten.

`allocation = .off;` leaves optional cells in resident storage; `.scratch`
permits profitable compiler-owned one/two-byte scratch cells. `.scalars` includes
scratch and eligible private typed static-frame parameters. Both kinds compete
deterministically by estimated weighted use per byte, with stable label ties.
This score is a placement heuristic, not a measured speed guarantee. Required
pointer and explicit stack claims come first. Each selected parameter occupies
its complete one/two-byte cell; full, unused or pinned candidates retain ordinary
storage. No local/return cells, arrays, aggregates or lifetime overlays are
promoted.

Parameter types are `bool`, byte/word signed and unsigned integers, `usize`,
byte enums and supported near pointer values. The original definition must be a
single uniquely owned zero-initialized scalar cell of the exact declared width.
Entry/exported/configured-ABI functions, fixed placements, nonstatic frames,
module/loader programs and recursive SCC members are excluded. Retained opaque
source assembly disables parameter promotion globally. Unresolved callees,
aliases, indexed references, slot-address escapes and unsupported definition
shapes also exclude promotion. Ordinary known nonleaf functions can qualify;
passing or returning a pointer value alone does not expose its parameter slot.
Explicit-policy images must load and enter at or above `$0200`. DLL packaging and
module-loader apps currently require the compatibility policy.

Strict profiles require configured software-stack SP/FP pairs within the allowed
pool and outside other claims. `$f7-$fa` are RS-232 workspace, not general free
bytes; compatibility retains the existing convention. KERNAL apps can relocate
stack pointers using `stack in call_stack zp sp 0x30 fp 0x32;`, when those
bytes are admitted. BASIC's four default candidate bytes are already consumed by
the two runtime pointer pairs, so that profile has no extra default scratch pool.

Borrowed bytes are snapshotted before startup copies or main initialization.
Moved scratch and parameter cells receive explicit runtime zero initialization;
a PRG cannot load initial values into disjoint ZP bytes. Default `.restore_basic = true` restores
all actually claimed system bytes on **normal executable return**. KERNAL mode
restores borrowed BASIC bytes; bare mode also restores claimed KERNAL bytes.
`.restore_basic = false` explicitly retains ownership across normal return.
Entry/exit preserve live registers and hardware-stack balance, and source defers
run before exit restoration. Snapshot storage and lifecycle code can grow small
programs; measurements include that overhead and report ZP separately.

Normal-return restoration does not intercept STOP/RESTORE, reset, cartridge/NMI
hooks or forced BASIC warmstart. Choose `.basic` when asynchronous BASIC workspace
transparency is required, or provide application handlers/restoration. Stock
KERNAL IRQ uses KERNAL workspace; custom handlers must respect application claims.
Do not invoke BASIC with borrowed workspace live. KERNAL borrowing rejects
unclassified/destructive ROM entries and permits documented non-destructive
KERNAL jump-table calls. Bare mode rejects ROM calls, requires `.interrupts =
.application`, and requires `image.basic_stub = false`: interrupt takeover must
already be complete **before** `zeropage_entry`, not in main. The compiler does
not infer ownership from banking or pretend SEI masks NMI.

The `.zpmap.json` `zero_page` object records policy, candidates, reservations,
actual claims, spills, pointer addresses, restored ranges and the normal-exit
scope. Scalar mode adds `parameters`: each source parameter's qualified `label`,
scalar `size` (zero for an unsupported type), `reason` and `status`
(`allocated`, `spilled` or `excluded`). Claims distinguish `parameter` from
`scratch`. Reasons cover source ownership/call-graph barriers and actual storage
shape/addressing exclusions; `eligible` with `spilled` can mean no capacity or
no remaining profitable uses. Map generation checks parameter identity, width,
source eligibility and claim/status agreement as well as physical placement.
Runtime data, PRG bytes, borrowed system bytes and ZP allocation are distinct
quantities. See [ABI](abi.md) and [testing](testing.md) for lifecycle proof.

`unproven_memory_domain` marks otherwise eligible private parameters excluded by
the bounded external-pointer, integer-address DMA, free-metadata and address-wrap
audit. An ordinary u16 REU host address can access zero page even without a
pointer cast. Unknown or zero runtime transfer counts are not treated as empty
transfers, and dynamic indices receive no guessed type/loop bounds. Conservative
cross-products can exclude unrelated pointer/consumer pairs; recovering them
requires actual origin and range proof. Map replay rejects allocated claims for
excluded parameters. This guard enables no additional local allocation.

### Buffered repeated-greeting example

`examples/micromodules/repeated_hello_display.zp64` is an application-owned,
assembly-assisted display module used by `examples/repeated_hello_buffered.zp64`.
Its fixed reservations are not new compiler-wide defaults:

| Address | Use | Bytes |
| --- | --- | ---: |
| `$20-$28`, `$30`, `$32-$35` | Display state and indirect-copy scratch | 14 |
| `$0400-$07e7` | First screen matrix's visible cells | 1,000 |
| `$2400-$27e7` | Second screen matrix's visible cells | 1,000 |
| `$2800-$2bff` | Text ring; initialization clears four pages | 1,024 |
| `$d800-$dbe7` | Shared color RAM cells | 1,000 four-bit cells |

The application assumes the normal VIC bank-0 setup, owns screen selection at
`$d018`, disables CIA1 and VIC interrupt sources, and exits through KERNAL warm
start after RUN/STOP is released. It cannot coexist with unrelated users of its
fixed scratch or buffers. The compile-only comparison script rejects a resident
image reaching `$2400`; these inline-assembly reservations are documented here
rather than automatically inferred by the compiler's memory planner.

Resident figures in the greeting comparison include the loaded image, any BSS
outside that image, zero-page scratch, and all display buffers. Color RAM,
shared system workspace, the hardware stack, and unused software-stack capacity
are separate. Stock C-linker stack budgets are shown independently and also
added in a separate total; they are capacities, not measured stack use.

The alternative `repeated_hello_display_highlevel.zp64` uses the same three
display buffers and IRQ/display ownership, but stores its eight-byte typed state
inside `init`'s ordinary static frame. It returns a pointer to this singleton;
another initialization resets that same object. Its only fixed application ZP
reservation is `$20-$23`, used by the 40-byte row-copy kernel. General compiler
pointer scratch additionally uses `$fb/$fc`. Its other locals, parameters,
greeting storage, and runtime scratch are part of the loaded image. It does not
reserve the older module's `$24-$28`, `$30`, or `$32-$35` state bytes.

The balanced alternative `repeated_hello_display_balanced.zp64` stores its
seven-byte typed singleton in the loaded image. Its fixed application scratch
is `$20-$23` and `$30` (five bytes) for bulk row/page operations, plus compiler
pointer scratch at `$fb/$fc`. Display buffers, color RAM, and IRQ/display
ownership are the same as the other buffered examples. Its `back_page` field
encodes the high byte of one of the fixed `$0400`/`$2400` matrices.

The comparison's portable buffered C source
(`examples/comparison/repeated_hello_buffered.c`) and idiomatic Oscar64 alternative
(`examples/comparison/repeated_hello_buffered_oscar64.c`) own the same screens,
1,024-byte ring, shared color cells, and CIA1/VIC interrupt sources. The compile-only
script also checks their loaded images and BSS end below `$2400`. They allocate
no heap. cc65 reserves its stock 26-byte ZP pool; its four BSS bytes reuse loaded
ONCE storage. Portable Oscar64 uses 13 scratch ZP bytes and four extra BSS bytes;
idiomatic Oscar64 uses 20 scratch ZP bytes and four extra BSS bytes. Software-stack
budgets (cc65 2 KB, Oscar64 4 KB) remain separate from the resident totals.
The idiomatic alternative explicitly configures text mode and VIC bank 0 and
copies the rotated ring as two contiguous `memcpy` spans. The portable C and
ZeroPage variants copy it row by row. No frame timing is established by these builds.

## Program storage

The default image remains byte-compatible with the original layout: PRG load `$0801`, BASIC `SYS 2061`, and entry `$080d`. `image prg` may independently select the PRG load address, program entry, BASIC-stub presence, and an exclusive resident `address_limit`. The compiler checks both the PRG header and the assembled resident end against that declaration.

The load address is where the PRG bytes enter C64 RAM. The entry address is where execution begins. They may differ; a generated BASIC stub contains the configured decimal `SYS` target. With no BASIC stub, the embedding environment or test runner must start the configured entry explicitly.

Static-frame functions normally place their parameters, locals, and return storage beside the function's generated code. Explicit `allocation = .scalars;` may move eligible private parameter cells into admitted zero page. Both forms have static lifetime, so the function is not re-entrant.

The program tail contains global compiler scratch, runtime state, and module-owned read-only data. Runtime helpers and their state are emitted only when referenced. Generated assembly surrounds each ownership group with section markers; the matching `.zpmap.json` records the final addresses.

Fixed arrays are currently limited to 255 bytes. Module-scope strings and fixed scalar arrays live in the owning source module's read-only data section.

## Named regions and placement

`region` declarations in `memory` define the physical ranges used by the program. A region has a name, start, size, address space, and C64 bank visibility. The compiler rejects duplicate, empty, out-of-range, or overlapping regions. It also checks named consumers against their required address space and against the final resident image.

The same C64 region may be selected by exactly one reservation role: software stack, near arena, module window/staging, or a code/data placement. REU regions likewise back far arenas, module caches, and related module storage. This makes Memory Arena and DLL configuration consumers of the region model rather than parallel allocation systems.

Hosted systems may resolve a named REU region through an allocator instead of assigning a fixed physical address. In particular, ReadyOS must remain the authority for schema-5 physical banks, resource records, caching, and eviction. The proposed host boundary and unified claim ledger are described in [ReadyOS Precog integration](readyos-precog.md).

A placement assigns named functions and constants to a C64 region:

- `.direct` sets both load and run address to the region address. It is simple and immediately executable, but a distant address creates padding in a contiguous PRG.
- `.startup_copy` keeps the bytes compact in the load image, gives their labels the region run address, and copies them during `zeropage_memory_init` before `main`.

Startup copying preserves processor status and `$0001`. For RAM under BASIC or KERNAL it temporarily exposes RAM, performs the copy, and restores the original mapping. Calls into banked placement functions use resident gateways that apply the same mapping discipline and preserve scalar return registers.

Current placement limits are deliberate: placed functions use static frames; `main` and module exports are not placement targets; a resident function may not directly reference a constant hidden under ROM; and KERNAL-bank code may not depend on KERNAL/keyboard/disk helpers. Functions and constants in the same banked placement may refer to one another normally.

Direct sparse resident placement and relocatable DLL packaging solve different problems. A directly placed segment extends the contiguous PRG through its address gap, while a DLL payload is compact and relocatable into a module window. Use `.startup_copy` for compact fixed-run-address resident code, and use the module loader/REU cache for independently loadable or evictable DLL code.

## Software stack

Functions declared with `callconv(.stack)` use a compiler-managed software stack in configured C64 RAM. Stack frames support the documented scalar calling convention and recursive calls. The compiler rejects missing stack configuration, frames larger than 255 bytes, and regions that overlap the program, I/O, heaps, or module storage.

Private software frames reserve math scratch according to selected machine
operations, from zero to two bytes. This can reduce the greatest live SP and
written high-water mark without changing the application's declared region.
The declared capacity remains fully reserved against other memory roles.
Choose a smaller `memory` region explicitly to release that reservation;
verify recursion, nested calls and true overflow at the new size. See the
[software-stack ABI](abi.md) for observer and public-interface exclusions.


The stack pointer and frame-pointer pairs are configurable, but must be valid, non-overlapping zero-page pairs. See [ABI](abi.md) for calls and returns.

## Near heaps

Declare near heaps in `memory` and give them a visible C64 region:

- `arena scratch in work_ram;` advances a two-byte cursor; `reset()` releases the whole region.
- `pool sprites in sprite_ram block 16;` adds a free list for equal-sized blocks; `free()` returns a block to that list.

Heap regions must be non-empty, fit in C64 RAM, and avoid low memory, I/O, the software stack, other heaps, module regions, and the final PRG. Allocation returns `null` for exhaustion or a runtime length of zero. Returned addresses are ordinary near pointers.

## REU storage

REU addresses are 24-bit far addresses in `0x000000..0x00ffffff`. Far heaps, module caches, and state snapshots must not overlap. The 6502 cannot dereference REU storage: bytes move through explicit REU transfers or typed views.

See [REU and modules](reu-overlays.md) for the far-memory and overlay model.

## Module regions

Module configuration may reserve:

- one `.main` C64 load window and additional named windows;
- a C64 disk-staging buffer;
- deterministic REU cache slots for module rows;
- REU snapshot slots for persistent state.

Visible windows must avoid low memory, I/O, the PRG, stack, heaps, staging, and each other. A banked window is valid only when it lies wholly within `$a000-$bfff` with `.ram_under_basic`, or `$e000-$ffff` with `.ram_under_kernal`.

Stale bytes may remain in a load window or REU slot after unload. Registry state and active-window ownership determine whether a module is callable; leftover bytes do not.

## Inspecting a build

Dynamic indexed pointer/optional-pointer record-field stores reserve two resident
bytes per emitted store site (`zeropage_field_value_N`). Their map sections have
owner `runtime`, kind `data`, static lifetime and near addressing. These pending
values survive effectful index evaluation and independently emitted callee
scratch use. They are not automatically enrolled in optional ZP allocation or
overlaid with other temporaries. Literal-index stores do not need this pending
word. Numeric word-field scratch behavior is a separate implementation path.

Complex numeric indexed stores and many-item pointer address calculations use
two hardware-stack bytes for each pending value or base they must preserve.
These are temporary bytes per active operation, in addition to nested calls
and interrupts. They add no resident word or ZP claim and do not establish a
whole-program peak stack bound.

Indexed compound updates preserve their evaluated destination across the
right-hand expression. Simple arithmetic can keep the index in Y. When the
right-hand expression can clobber registers, the compiler can hold up to three
address bytes and two old-value bytes on the hardware stack. These bytes are
temporary per active update, in addition to any nested calls and interrupts.

`zp64c compile source.zp64 -o out.prg` writes:

- `out.prg.asm`: generated assembly and section markers;
- `out.prg.labels`: 64tass/VICE labels;
- `out.prg.zpmap.json`: concrete section ownership and address ranges.

The map also records image load/entry settings, every declared named region, and each placement's load-memory (LMA) and run-memory (VMA) ranges.

Module builds add the sidecars described in [CLI reference](cli.md) and [ABI](abi.md).


## ZeroPage Sheet sample

The spreadsheet reserves $a000–$beff under BASIC ROM for one executable cold
module, $c000–$c2ff for worksheet and overlay scratch, $c300 for fixed-address
DMA fill, $c310–$c31f for the column-format mirror, $c320–$c33f for visible
column offsets and widths, $c340–$c3cf for the 18 visible rows of packed
color data, and $c3e0–$c49f for the
resident BASIC floating-point bridge.
The ReadyOS build keeps $c600–$c9ff reserved for the shim. The three full
REU banks are named in the standalone source or allocated as separate
ReadyOS app-owned resources. The [sample map](../sampleapps/spreadsheet/README.md)
documents the ranges inside each bank.


Private local write elimination does not initially reclaim storage. R171 retains
all source data/frame and zero-page/arena reservations while reducing timed
resident write coverage. Loaded code shrinks; startup still loads reserved data.
The optimizer's zero-byte assignment comments are debug/proof records, not
memory claims or runtime operations. [The R171 report](../AgentWorking/PRIVATE_LOCAL_STORES_R171.md)
separates PRG size, allocated working RAM, actual writes and live/written/reserved
software-stack costs for both calling conventions.

R172 likewise retains software-arena allocations when eliminating unread private
local stores. Primary stack leaf/nested actual written high-water is 4/17 bytes,
while allocated peaks stay 7/20 and the declared arena stays 256 bytes. Saved
links, parameters, scratch and all externally observable storage remain. These
written-byte reductions are separate from allocation or reservation savings.
[The R172 report](../AgentWorking/PRIVATE_ARENA_STORES_R172.md) retains exact
slot/FP ownership and excludes any broad inactive-arena comparison mask.

R173 reclaims canonical, exact-width unread private static scalar allocations.
Primary static leaf working RAM falls 25→23 bytes and nested 35→29; default
static nested falls 29→27. These are allocation and loaded-PRG savings; source
computations, actual write coverage, ZP and software/hardware stack reservations
are unchanged. Elided source locals have logical records without physical
addresses, rather than aliases of adjacent live data. Public/module/placed,
escaped/aliased/observed and unproved storage remains. [R173 evidence](../AgentWorking/PRIVATE_STATIC_STORAGE_R173.md)
records all retained data's exact compacted geometry and the branch-page effects.

R174's zero-high shift specialization changes only register/control instructions.
No resident byte, zero-page claim, software/hardware frame, temporary memory
write or reservation changes. The inserted branch has a private compiler label
namespace; source/helper labels retain their order and identity. [R174 evidence](../AgentWorking/ZERO_HIGH_SHIFTS_R174.md)
keeps every physical data object and source assignment value checked.


R179 can reclaim the exact canonical byte/word allocation of an entirely unread
private static parameter whose only call was fully inlined. Source ownership,
all emitted aliases/reads, ordinary RAM geometry and physical image/stack
observers are checked before removal. Public/module/placement and explicit ABI
roots keep their storage; software-stack reservations are unchanged. This saves
17 static RAM bytes across11 objects in eight measured corpus programs.
[Evidence](../AgentWorking/PRIVATE_INLINE_PARAMETERS_R179.md).


R180's private entry-load elimination retains every allocation and store. The
344-program corpus saves283 code bytes with static RAM, software reservations,
hardware/software peaks and zero-page assignments unchanged. Numeric source
observer checks distinguish a declared image capacity from its actual populated
before/after PRG extents; fixed IO outside both images remains valid. Actual
image or physical-stack observers still block relocation.
[Evidence](../AgentWorking/PRIVATE_ENTRY_LOADS_R180.md).


R181 removes26 further private loads across17 corpus programs:78 fewer code
bytes, with static storage, zero-page assignments and software-stack reservations
unchanged. Runtime benchmark storage and hardware/software high-water marks also
agree. Decoding actual instructions after independent byte-identical reassembly
accounts for every saved byte; no data/padding saving is inferred. Ordinary owned
cell candidates remain below $A000, and image/stack observer guards remain.
[Evidence](../AgentWorking/PRIVATE_CFG_LOADS_R181.md).


R182 replaces eight further private loads across three corpus programs:11 fewer
code bytes, with working RAM, zero-page assignments and software reservations
unchanged. Three absolute loads and five immediate loads account for the full
size change after independently reassembling and decoding both phases; immediate
transfers save one byte with equal timing. No data or padding saving is inferred.
[Evidence](../AgentWorking/PRIVATE_TRANSFERS_R182.md).


R183 removes redundant private-arena reads after proving actual addresses and
stable byte values. Both original stack branch kernels touch four timed ZP bytes
instead of six: FP at F9/FA is no longer read in the kernel. Startup still
initializes FP; total distinct use stays six and no reservation is reclaimed.
Working RAM, software reservations and hardware/software peaks agree. Actual B1
opcodes account for all two-byte code reductions, with no data/padding saving.
[Evidence](../AgentWorking/STACK_AVAILABLE_LOADS_R183.md).


R184 can remove an idempotent owned SP/FP byte write, keeping initialization
and pointer-pair reservations. Original branch/leaf timed ZP coverage falls4→3;
nested6→4. Total distinct use remains6, and working RAM, the256-byte arena and
measured hardware/software peaks remain equal.205 actual corpus zero-page
stores account for410 fewer code bytes, with no allocated data reclaimed.
[Proof and memory ranges](../AgentWorking/IDEMPOTENT_POINTER_STORES_R184.md).


R186 removes thirteen one-byte corpus register transfers while retaining every
load/store, allocated scalar, ZP claim and stack reservation/peak. Original
primary/default static leaf saves one code byte each. All timed and lifecycle
ZP ranges and working RAM remain equal; no allocated data is reclaimed.
[Actual opcode widths and memory proof](../AgentWorking/REDUNDANT_TRANSFERS_R186.md).


R187 deletes five corpus register-copy bytes and eight benchmark bytes while
retaining data access instructions, allocated cells, ZP claims and every stack
reservation/peak. No RAM is reclaimed; aliasing or coalescing a readonly private
formal is a separate unimplemented target with explicit stability/escape proof.
[Size and memory accounting](../AgentWorking/SOURCE_AWARE_DEAD_COPIES_R187.md).

R188 reclaims two bytes of private ordinary-RAM word-parameter storage in each
of three original static leaf profiles, separately from six removed code bytes.
The formal allocation must be canonical, unique, disjoint and closed to every
address/read/write escape; all redirected reads use a proved stable caller word.
Logical source snapshots remain observable to the verifier after physical
storage disappears. ZP claims, software reservations/high water and hardware
peaks remain equal. The345-pair general corpus is unchanged. No managed ZP
parameter or restoration allocation is reclaimed by this mode.
[Storage and runtime proof](../AgentWorking/READONLY_PARAMETER_ALIAS_R188.md).

R189's balanced temporary window accesses only the existing hardware-stack
page, disjoint from its ordinary-RAM word source and formal. No hardware
operation, SP requirement, ZP claim or software reservation is removed. Each
accepted alias reclaims exactly the closed two-byte static formal separately
from six code bytes. Two corpus fixtures reclaim four data bytes total; three
new static measurement profiles reclaim two each. The matched software-stack
sample retains its seven-byte frame and two-byte saved-FP link (nine-byte high
water); both phases and all hardware peaks are equal.
[Complete accounting](../AgentWorking/BALANCED_PARAMETER_ALIAS_R189.md).

R190 reclaims the same exact two-byte private formal when its caller word was
just published by retained STA/STX. Each changed original nested profile loses
six code bytes plus two data bytes; primary working RAM29→27 B, default25→23 B.
The general corpus reclaims two data bytes in one fixture. ZP claims, software
reservations/high water and hardware peaks remain equal. No managed-ZP or public
parameter allocation is reclaimed.
[Accounting](../AgentWorking/FORWARDED_PARAMETER_ALIAS_R190.md).

R191 reclaims one canonical private ordinary-RAM byte formal at each accepted
unique real JSR, separately from three code bytes. Primary branch working RAM
27→26 B, default 19→18 B. Eight corpus fixtures reclaim nine data bytes total.
ZP claims, software reservations/high water and hardware peaks remain equal.
Public/managed-ZP parameters retain their allocations.
[Accounting](../AgentWorking/UNREAD_REAL_PARAMETERS_R191.md).

R192 reclaims a complete canonical private two-byte formal after proving every
physical read is low and that byte can use stable caller storage. The complete
logical word value remains a snapshot; its high byte is not borrowed from the
caller. Primary nested working RAM 27→25 B and new masked static 28→26 B; each
also loses six code bytes. All corpus allocations remain equal. ZP claims,
software reservations/high water and hardware peaks stay equal; the new masked
stack sample keeps four-byte high water within its 256-byte source-owned arena.
[Accounting](../AgentWorking/BYTE_READ_PARAMETERS_R192.md).


Round193's byte-constant cleanup reclaims code only:295 bytes across27 of345
saved corpus images. It removes no data allocation, software frame or ZP range;
software/hardware peaks and reservations stay equal. The matched masked static
and stack examples retain26 and24 bytes of resident working RAM respectively.


Round194 removes private hardware temporary writes, reclaiming24 code bytes
across six saved corpus programs and10 bytes from each masked calling example.
It reclaims no static data, software frame or ZP reservation. Masked working RAM
remains26/24 B and software-stack high-water/capacity remains4/256 B for stack
calls. Removing individual pushes need not lower the program's measured peak;
the saved benchmarks and corpus peaks stay equal this round.


Round195's register loans keep all PRG/data allocations and software/ZP
reservations equal. Four retained/masked benchmark profiles reduce their
measured additional hardware-stack peak by one byte (7→6,11→10,7→6,7→6).
This is lower transient hardware use within the same reserved page, not a freed
static or heap allocation. Static working RAM and software-stack written
high-water/capacity remain separate and unchanged.


R196's known-byte optimization saves code only: neutral logical reads become
identical-addressing-mode LDA reads and dead pure CPU producers disappear.
Actual MMIO/volatile/indexed/indirect reads remain. No cell, ZP claim, arena,
software reservation or hardware-page reservation shrinks; measured stack
peaks also stay equal. See AgentWorking/KNOWN_BYTE_VALUES_R196.md.


R197 omits stable direct reloads of visible private owned RAM after inlining and
aliasing. Overlapping writes invalidate byte facts; unknown/volatile accesses
remain physical barriers. Promoted ZP cells are not enrolled by this new mode.
Stores, working allocations, ZP claims, arenas and hardware/software reservations
stay equal; the measured saving is resident code bytes and target cycles.
See AgentWorking/OWNED_RELOADS_R197.md.


R198's pure CPU dead-result pass saves code, preserving every memory read/write
and physical stack operation. Working allocations, ZP claims, software arenas,
reservations and measured stack peaks remain equal. A smaller image can change
branch-page timing in either direction; size and target cycles are reported
separately. See AgentWorking/DEAD_CPU_RESULTS_R198.md.
