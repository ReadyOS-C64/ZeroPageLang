# ABI

ZeroPage uses a byte-aligned, little-endian ABI designed for predictable 6502 code. Static frames are the default. A separate software-stack ABI is available for supported scalar functions and module exports.

A private word function may return with a different caller-clobbered
Y when every emitted continuation discards it. A frame selection
alone retains the routine and its parameter layout. The optimizer
still checks all callers, including indexed reads. A/X results, stack
balance and public entry contracts are unchanged. See
[R307](../AgentWorking/PRIVATE_Y_R307.md).

## Value representation

| Value | Representation |
| --- | --- |
| `bool`, `u8`, `i8`, `enum(u8)` | One byte |
| `u16`, `i16`, `usize` | Two bytes, low byte first |
| Near pointer | 16-bit C64 address, low byte first |
| Optional scalar | Present byte followed by payload |
| Optional pointer | 16-bit pointer; `$0000` is `null` |
| Tagged union | One-byte tag followed by fixed payload area |
| Fixed array | Contiguous elements |
| Struct | Flattened fields in declaration order |

All supported types have alignment `1`. Struct layout is recursive and contains no implicit padding.

## Return registers

- Byte values and `bool` return in `A`; X is unconstrained. A caller widening a byte result into A/X explicitly sets X to zero, matching ordinary byte-load widening.
- Word values and pointers return low byte in `A`, high byte in `X`.
- `void` has no return value.
- Static aggregate returns use compiler-owned return storage.

Callable functions are 6502 subroutines and return with `RTS`. The
compiler can inline a private function at its only call site. Its
allocated static-frame storage retains program lifetime, and the inlined body
preserves the caller's live stack and the function's return values.
An explicit static calling convention keeps that function as an ABI root;
other private static leaves may still inline while keeping their frame slots.
Fixed ordinary-RAM pointer accesses in an explicit static root may use direct
instructions. Addressing-mode selection itself retains the pointer cells and
initialization. A separate unused-storage proof can reclaim an unobserved private
constant-pointer local, including in an explicit static caller of stack functions.
Its complete declared pointer type, qualifiers and initialization value remain;
the callable entry, parameters and calling convention stay protected. An explicit
static convention pins the function ABI rather than requiring storage for every
unread private local. Exported/module/placement and frame/address observers retain
their existing guards.
The compiler may borrow Y across a private return when every internal caller
overwrites or ignores that value until a proven overwrite. Explicit ABI roots
and externally observable return state remain protected by the optimizer.

## Static frames

Static is the default frame policy. Parameters, locals, aggregate fields, loop captures, and return records live in labels owned by the function.

```text
function_param
function_local
function_return_field
```

Static calls copy arguments into the callee's parameter slots before `JSR`. Aggregate calls copy each flattened field. Static frames have program lifetime and are not re-entrant.

Near-pointer and nullable-pointer fields retain both representation bytes across
field access, nested aggregate copies, arguments and aggregate return storage.
This repairs the implementation of the existing representation; it adds no
module export or software-stack aggregate ABI.

A dynamic indexed store to a pointer-valued record field retains its pending
two-byte value in a distinct resident `zeropage_field_value_N` word while the
index is evaluated. Separate emitted sites cannot clobber one another through
compiler scratch reuse. These are static temporaries, not re-entrant storage or
a promise of disjointness from arbitrary native writes.

Function-owned static storage is emitted next to the function's code. Global compiler scratch and runtime state are emitted in the program tail.

## Software-stack frames

`callconv(.stack)` selects the ZeroPage software stack. `callconv(.static)` explicitly selects the default static ABI.

```zig
memory {
    region call_stack: c64 at 0xc800 size 0x0400;
    stack in call_stack;
}

fn worker(value: u8) callconv(.stack) u8 {
    return value + 1;
}
```

The stack grows upward in normal C64 RAM. Default zero-page pointer pairs are:

- `$F7/$F8` — stack pointer
- `$F9/$FA` — frame pointer

Call bridges reserve the callee frame, copy scalar arguments into frame offsets, issue `JSR`, restore the caller frame, and preserve scalar return registers through cleanup. Reservations are checked against the configured stack limit. Overflow enters
`zeropage_stack_overflow_trap`. A standalone stack-to-stack bridge can check
the saved frame-pointer pair and the callee frame together. The link normally
records the caller FP; a closed private call may omit its writes only under the
complete unread-link proof described below. Its two-byte reservation remains. Storage and pointer values at the terminal trap depend on the
bridge and the point where the reservation fails.

The same rule covers an anonymous saved-FP pair in a stack caller's bridge to
a static helper. Elision requires the original typed caller frame and source
call, exact native pointer bounds at both stores and the callee entry, and a
whole-program exclusion of reads of either link byte. The static helper still
enters with the original caller FP and reserved SP; its resident static frame
does not count as software-stack space. Parameters and reservations remain
complete. Unknown readers, entry contexts and public interfaces keep the writes.

A private standalone bridge may omit an exact emitted capacity check when
instruction-bound pointer analysis proves every reached incoming SP plus the
required bytes fits the declared arena without wrapping. Unknown contexts and
insufficient capacity keep the check. The CFG must also prove the check's
A/X/C/N/Z/V results dead after its success label; live outputs retain it.
Frame/link/parameter stores, guard IDs, allocations and the runtime trap remain.
This uses the existing closed-program, binary-mode and private-memory rules;
public/module and source code/arena/ZP/hardware observers keep fallback.

For a private standalone stack, a fitting stack-mode `main` may initialize
FP to the configured base and SP directly to base plus its frame size.
An undersized initial frame retains its runtime overflow check. This changes
neither the configured reservation nor local initialization order. Nested
reservations keep their guard IDs when the initial check is omitted.

The current stack subset supports scalar parameters and scalar or `void` returns. Aggregate locals, strings, arrays, optionals, unions, and opaque heap or REU handles remain static-only. Stack functions may call supported scalar static or stack helpers through generated bridges. Recursive and mutually recursive scalar stack calls are supported.

The 6502 hardware stack remains reserved for return addresses, status preservation, and KERNAL compatibility.

Complex indexed operations can hold a pending numeric word and/or a many-item
pointer base on the hardware stack across index evaluation. Each hold uses two
bytes and is released before the operation finishes. This preserves the existing
evaluation order and live caller stack; it does not extend the software-stack
array-store subset. Physical SP observers inside a called index expression can
see the temporary depth.

Compiler temporary pushes/pops may be optimized away. Unused hardware-stack
bytes at or below the current SP have no stable content guarantee; they are
private scratch, rather than source-visible storage. Optimizations preserve
live stack balance and the documented register/memory results.

Standalone software-stack word loads read the high byte into X and then
the low byte into A. Adjacent word stores use Y for both byte offsets.
These sequences retain the frame offsets, byte order and return registers.
An exact-fit reservation is allowed, including when the stack limit is
page-aligned. A standalone nested call can copy matching scalar parameters
and locals directly from the still-active caller frame once the reservation
succeeds. The callee uses the same parameter offsets. The compiler may
omit writes to its private argument scratch. For a standalone private stack
in `$C000–$CFFF`, the compiler may also omit scratch slots unused by all
staged calls in a frame. This reduces the size of live frames within the
configured stack reservation. Explicit observation of the stack region or
its pointers, retained inline assembly, and external entry points preserve
the original frame layout.

For a fitting private static-to-stack call, proven SP/FP base state may replace
runtime reservation arithmetic with constant end publication. Static caller
cycles preserve that fact only when every incoming context and runtime effect
is proved. Unknown/active-stack contexts and undersized reservations retain
general checks. Pointer bytes already holding the required value need not be
rewritten; parameter offsets, argument order and return cleanup are unchanged.

When that same proof fixes FP at the configured base, parameter copies may use
absolute stores at their typed frame offsets. Word copies write A low then X
high. Incoming A/Y contents and status are not stack-parameter ABI values;
parameters are in memory. The direct copy can therefore omit the indirect
copy's A/Y clobbers. Slot widths and frame/region bounds are checked, and
unknown or observable contexts retain relative addressing. This adds no
frame or zero-page storage.

Recursive software-stack expressions may keep a pending byte or word on the
hardware stack while evaluating another operand. These balanced saves add one
or two transient bytes per protected level, including any nested call depth;
they do not enlarge the software frame. A byte result widened to a word has
X=0, including when the producer is a byte-returning call with unconstrained X.
Signed widening remains outside the supported cast subset.

Stack returns evaluate in the declared return type, as static returns do.
Explicit narrow casts retain their wrapping point before a supported unsigned
widening. Word comparisons inspect both bytes and share the static operand
validation rules; signed ordering and boolean ordering remain unsupported.
The general word comparison uses one balanced transient hardware-stack byte
to preserve its low operand. A proven absolute comparison needs no such save.
Both comparison paths preserve decimal mode and do not depend on its value.
General word comparison staging needs two software scratch bytes. Arithmetic returned
in a declared word context also plans its word scratch, so a previously
undersized region can now correctly overflow instead of returning a truncated
or stale-high result. Public frame layouts retain their full staging slots.

Private stable word-slot/literal comparisons may compare high bytes then low
bytes directly, omitting RHS scratch and the transient hardware save. Fixed
and unknown FP offsets work inside the proven private RAM region. Effectful and public/observable expressions retain general staging. Guards
use the selected complete frame; an exact four-byte pair-comparison frame
can fit where the general six-byte frame does not.

A private `u8` operand in a word comparison may supply an implicit zero high
byte directly, in either operand order. The word operand still compares both
bytes; this does not narrow word parameters or induction variables. The shared
planner and emitter can omit now-unused compiler comparison scratch while
retaining every full source parameter/local slot. Known and recursive FP
contexts are supported. This mixed-width path additionally excludes hardware
stack observers because general staging and its call addresses can be visible
there. Signed bytes, character literals, casts, calls, dereferences and other
unproved operands retain their existing staging/diagnostics. Public/module
frames retain their original full layouts. See
[R227 evidence](../AgentWorking/MIXED_WIDTH_STACK_COMPARE_DESIGN_R227.md).

Private stack callees may use absolute frame-slot operands when all retained
incoming call contexts prove one FP offset. Static helpers contribute their
stable SP context; a stack caller contributes its frame end plus the saved-FP
link. Conflicting contexts, recursive frame growth and opaque effects retain
general addressing. Public/module entry points and observable memory remain
general. The selected complete frame and each slot must fit the application
region; no additional frame, data or zero-page reservation is required.

Private software-frame math scratch follows selected operations: zero bytes
for direct byte operations and word page literals, one for staged byte or
direct word work, and two for general word staging. The planner and emitter
share operand selection and expected widths. Raw observers, public entry
points and module/placement ABI contexts retain their prior layouts. A
smaller private frame can fit a region that previously overflowed; runtime
checks still enforce the selected complete frame and link extent.

A private scalar's final assignment may feed an immediate return directly
through A or A/X. Its private slot need not receive the final value after its
last source use. Return width, expression evaluation, low-result N/Z and
software-pointer cleanup retain their existing behavior; declared frame and
region sizes are unchanged by this forwarding.

For private word arithmetic with a literal whose low byte is zero, the
compiler may update only the high byte and load the unchanged low byte.
This preserves A/X results and arithmetic flags under the binary source ABI;
it does not change frame size or add a decimal-mode calling contract.

For private byte arithmetic, immediate values and stable scalar frame slots
may feed ADC/SBC directly. The compiler may omit the private RHS scratch
write; frame offsets, reservations and A results retain their ABI meaning.
Calls, unknown operands and observable frames retain staged evaluation.

When complete call contexts also prove FP, byte/word ALU operands and staged
word scratch may use absolute addresses. Page-literal arithmetic can load its
high byte directly. Selected scratch sizes and writes remain unchanged; word
results still establish N/Z from the low byte and preserve carry/borrow flow.
The private path may omit Y offset setup. Unknown and externally observable
frames retain relative operands and their original Y sequences.

A private word operation may keep its low result in Y when the intervening
high operand is immediate or proven absolute. The bounded TAY/TXA/high-op /
TAX/TYA span contains no call or Y-consuming addressing. The final TYA restores
low-byte N/Z and leaves high arithmetic carry/overflow intact. This may omit
private scratch writes without changing the selected frame or reservation.
Relative high operands and observable/public contexts retain memory saves.

The planner may omit private math scratch for selected word/literal add or
subtract operations: their Y-based low result is independent of FP. Mixed /
recursive staging and word-slot RHS operations retain their selected slots.
Guards use the new complete frame, allowing a two-byte word/literal frame
where the former three-byte frame did not fit. Public and observable layouts
retain their full scratch. Contexts are recomputed after selecting the layout.

Private static-to-stack bridges can restore the software stack pointer
using Y while the return value stays in A or A/X. Y and N/Z remain
caller-clobbered. Bridges that need resident return scratch continue to
use it. A private nested bridge can hold the low result on the hardware
stack while restoring the software frame link. The balanced spill uses
one byte after the callee's return, within the depth reached by its JSR.

## Image entry and placed-code gateways

`zeropage_entry` is the configured executable entry label. It runs startup memory copies before entering `main`. The traditional default remains `$080d`; custom images may put the label elsewhere and may omit the BASIC launcher.

A `.startup_copy` placement has distinct load-memory and run-memory addresses. The startup copier uses the selected general/string pointer pairs (`$fb/$fc` and `$fd/$fe` under compatibility) as source and destination pointers, copies the exact assembled placement size, and restores `$0001` and processor status. Its labels resolve to the run address, so internal calls and constant references need no relocation at startup.

Calls from resident code into a BASIC- or KERNAL-hidden placement go through a generated resident gateway. The gateway saves processor status and `$0001`, exposes the required RAM, calls the run-address label, saves returned `A` and `X`, restores mapping and status, then restores the return registers. Calls within the same placement are direct. Status flags after return are not an ABI result.

Placed functions currently require the static-frame ABI. Banked calls are limited to scalar, pointer, and enum boundaries; aggregate and software-stack placement are rejected until their ownership and re-entrancy rules are explicit.

## Pointers and volatile access

Pointer storage is one little-endian word. Dereference code materializes the address in compiler-owned zero-page scratch and uses indirect indexed addressing.

Many-item pointer indexes scale by element size. Word values remain low-byte first. Struct-pointer field access adds the compile-time flattened field offset.

Volatile pointers use the same representation, but every source access emits a load or store. There is no separate volatile calling convention.

## Arrays and aggregates

Scalar arrays are contiguous. Arrays of structs use array-of-records layout. There are no array bounds or ownership fields.

Exact-type struct copies move all flattened bytes. Small copies are emitted inline; larger contiguous copies may use a generated loop. Different struct names are never ABI-compatible merely because their fields happen to match.

## Compiler scratch

The backend uses named scratch for pending call arguments, arithmetic, shifts, pointer materialization, optional/union switches, stack returns, and runtime helpers. Scratch labels use their own namespace so adding an expression helper does not renumber structural labels such as `if_N` and `while_N`. Temporary value spills and runtime counters have no post-expression content guarantee; use declared return registers/storage. Optimizations can reuse or omit this private scratch, including replacing memory counters with registers.

Generated section markers identify code, static frames, scratch, runtime data, and read-only data. The markers are byte-neutral and feed `.zpmap.json`.

## Module ABI

A `module` declaration produces JSON and binary sidecars. Module exports must use the supported software-stack scalar ABI.

```zig
module math_core abi 1 {
    export add;
}

fn add(value: u8) callconv(.stack) u8 {
    return value + 2;
}
```

Exports receive stable zero-based ordinals in source order. The binary payload starts with one three-byte absolute `JMP` per export, followed by selected code, read-only data, and required scratch/runtime storage.

The `.zpmod` binary uses magic `ZPMD`, format version `1`, little-endian records, and an additive checksum. Its tables describe exports, dependencies, sections, relocation records, registry rows, graph edges, windows, state, and package data when those features are configured.

### Relocation

Relocation records are emitted from known compiler anchors, not discovered by scanning bytes. Supported kinds are:

- `abs16` — little-endian absolute operand
- `lo8` — low byte of a relocated address
- `hi8` — high byte of a relocated address

`.zpmod.relocsim.json` applies the same records to an in-memory payload at the configured window. It is the host-side oracle for runtime patching.

### Registry and ownership

Registry row `0` is the current module. Direct dependencies follow source order; transitive graph rows follow in deterministic first-seen order.

Each row has a loaded byte and a refcount byte. Loading ensures residency and initializes ownership to one. Repeated ensure operations do not increment. Explicit acquire operations increment up to `255`. Final release clears callability but does not erase cached or window bytes.

Each configured C64 load window has an active-row byte. Activating a row copies its REU cache payload into the assigned window, applies relocations, restores persistent ranges, records the active row, and dispatches through `window.addr + ordinal * 3`.

Dependency sidecars are compile-time inputs. The compiler validates ids, ABI versions, signatures, payload length, window compatibility, KERNAL safety, and relocations. The C64 runtime performs no name lookup, signature reflection, graph parsing, or sidecar parsing.

### Banked windows

Windows may use visible RAM, RAM under BASIC, or RAM under KERNAL.

- BASIC-bank operations save `$0001`, hide BASIC ROM, perform the operation, then restore `$0001`.
- KERNAL-bank operations also preserve processor status and mask interrupts while HIRAM is clear.
- KERNAL-bank exports must be KERNAL-independent or limited to the supported console trampoline path.

Returned `A` and `X` values survive bank restoration. Final status flags are not part of the export-return contract.

## ABI boundaries

The following are not ABI promises:

- compiler scratch addresses;
- generated helper presence or order;
- static storage labels not documented as compatibility labels;
- full status-flag preservation across calls;
- layout compatibility between distinct named types;
- runtime interpretation of module names or metadata.

The supported contracts are enforced by unit, Peddle, sidecar, section-marker, and VICE tests.

## Hosted application lifecycle

The current executable ABI has one `zeropage_entry`, but an application host may require a fixed public entry independently of the resident body's placement. The proposed ReadyOS profile keeps a small `$1000` trampoline and distinguishes cold entry, resume entry, and optional suspend handling without exposing ZeroPage's segment layout to the resident OS shim.

ReadyOS application switching is a terminal ABI transfer: F2/F4 select a logical application token and jump through `$c80f`; Ctrl-B jumps through `$c80c`. Physical REU banks and loaded state remain host-owned. ZeroPage DLL ordinals and relocation records remain compiler-owned. The full ownership boundary is in [ReadyOS Precog integration](readyos-precog.md).

## Optimization and public roots

Function pruning retains every declared DLL export regardless of resident call
sites, preserving export order, ordinals, signatures, state contracts, and
relocation metadata. Source exports, explicit function placements, and explicitly
configured ABI functions are roots too. Reachable opaque assembly conservatively
retains source symbols. Unused private code/static frames may be absent from
output; all declarations are still semantically validated. This does not change
calling conventions or reserve additional memory.

Scalar switch lowering may use Y for a table index and C/N/Z for bounds tests.
These are caller-clobbered implementation state, not return values; callers must
use the declared A or A/X result and establish their own condition flags. The
constant-result switch pass preserves I/D/V, stack balance, source storage, and
selector effects. Opaque assembly referencing `switch_expr_` dispatch labels
pins their original blocks, because coalesced debug anchors are not independent
case entry points.


A proved sequential loop may redirect a private static helper call to a
compiler-owned recurrence entry. The real `JSR`/`RTS`, original full parameter
slots/types and declared A/X result remain. Compared with the original call,
this specialization also preserves Y, N/Z, hardware SP and I/D; differences in
C/V require proof that the actual caller kills them before any observation.
The original named helper entry/body remains, and decimal mode continues through
that original calculation. The existing private word local may remain live
between iterations only when the complete source/native alias, mode, entry and
interrupt proof excludes intervening changes or observations. This is an
internal optimization, not a new calling convention or public entry point.
Explicit ABI/zero-page/placement policies and module/DLL/public boundaries keep
the ordinary path when this proof is unavailable.

## Configured zero-page ownership

Main-app `.zero_page` policy may relocate the two compiler indirect-pointer pairs
and place private compiler scratch in admitted ZP bytes. `.allocation = .scalars`
additionally permits eligible private scalar parameter slots there. Their aliases
and claims are recorded in the map; code must not assume `$fb/$fd` outside the compatibility
ABI. Literal source/asm addresses remain literal. Strict stack SP/FP claims use
the configured admitted set. DLLs/module loaders retain the compatibility ABI
until a shared host/module ZP contract exists.

Static calls and stack-to-static bridges still initialize the same named callee
slots before `JSR`; scalar returns keep the existing register ABI. Promotion
changes physical storage, not the parameter's type or call convention. Only
uniquely owned one/two-byte static parameter cells qualify. Entry/exported
functions, configured ABI roots, fixed placements, recursive SCC members,
software-stack frames and module/loader programs are excluded. Retained opaque
assembly disables parameter promotion globally; unresolved callees, slot-address
escapes, aliases and indexed references also prevent affected promotions.
Pointer values remain eligible when their slot address does not escape. Locals,
return cells and aggregates remain in their existing storage. Slots are never
overlaid, and capacity fallback preserves the original resident cell.

Code and external handlers using fixed addresses within the admitted pool must
reserve those bytes explicitly. Literal pointers and assembly addresses do not
track compiler aliases. Private parameter addresses may differ between builds;
exported/configured ABI frames retain their existing contract.

With lifecycle work, entry snapshots claimed system bytes before all startup,
initializes moved scratch and parameter cells, calls main, then restores system
bytes on normal return.
Source return/defer behavior completes first. Enter/leave preserve A/X/Y and
physical C/Z/I/D/V/N flags plus stack balance. This contract concerns the
lifecycle shim; ordinary source calls keep their existing caller-clobbered ABI.
Normal-return restoration does not cover forced warmstart/reset/NMI exits or make
user ISR code reentrant. Bare callers must establish IRQ/NMI ownership before
entry. Snapshot buffers are resident, not extra undocumented ZP claims.

Ordinary source arithmetic and address calculation use the binary-mode ABI
(D clear), as at normal C64 BASIC SYS entry. Foreign/bare callers must establish
that mode before running source code. Inline assembly saves/restores its analyzed
processor-status clobbers. Native helper tests under ambient decimal mode verify
machine transformations without adding a source BCD arithmetic/addressing contract;
relinking private frame addresses can affect decimal ADC of their bases.

Byte-bound word induction may omit high-byte operations after proving zero
initialization, the actual byte bound, canonical unit increments and all
entries/writes/call effects. It retains the word allocation, its high-zero
initialization and explicit static ABI root/frame layout. The optimized latch
preserves overflow with CLV; X is retained unless its output is proved dead.
This uses the existing binary-mode ABI and adds no new calling convention.

A static loop owner may also qualify beside private software-stack callees
when their actual fixed arena bytes and uniquely bound SP/FP fields are proved
disjoint from the resident counter. An instruction-specific emitted-code proof
may additionally certify SP/FP indirect-Y accesses: it starts at actual main
entry with unknown state, follows pointer arithmetic and saved links through
closed calls, and intersects byte constants at control joins. Unknown pointees,
indices, aliases or effects retain fallback. Only the exact canonical runtime
overflow edge may terminate a proved path. Software frames, both counter bytes
and public entries keep their allocated layout; this optimization saves code.

Late binary word-add packets may retain a stored A/X word and commute the other
ordinary owned-RAM/private-arena or literal operand into ADC, removing its two
reloads. Both temporary stores and final A/X/Y, C/V and low-byte N/Z remain.
Word self-add packets may use accumulator ASL/ROL only when final V is proved
dead; carry and all other outputs still match. The final CFG proof removes every
candidate ADC V definition before querying, restoring rejected packets in reverse
order so retained later arithmetic may kill earlier overflow. Public/module,
source observer, malformed pair, ROM/MMIO/unknown and unsupported addressing
paths retain fallback. This uses the existing D-clear ABI and preserves every
frame, store and reservation. Shrinking code may alter branch-page timing, which
is measured independently from arithmetic savings.

Actual SP/FP byte loads may use equal-width immediate LDA/LDX/LDY instructions
when an immutable emitted-byte proof establishes that byte in every reached
private source context. Singleton word bounds prove either byte; bounds within
one page prove high alone. All stores, destination register/N/Z, other flags,
frame layouts and pointer reservations remain. Unknown facts, public/module and
source physical/arena/image observers retain fallback. Packet and load plans may
share one proof only when both refer to that exact unchanged input assembly.

Tests entering a private routine directly must respect its source-reachable
SP/FP contexts after specialization. Exported/public entry controls must instead
retain valid arbitrary caller contexts and general addressing. Root retention
for an ABI policy does not by itself prove that an injected machine state is
reachable from actual source calls; source exports and module interfaces remain
protected independently. Timed ZP traffic can fall while the reserved fields
and lifecycle footprint remain unchanged.

A late private pointer pass may replace the exact emitted two-byte SP update
from SP/FP plus or minus a literal with immediate low/high loads. Actual incoming
pointer facts must agree across every reached context, and the nonwrapping result
must remain within the declared arena including its one-past end. Both SP stores
and their order remain. A and high-byte N/Z match; demanded carry is reproduced
with CLC/SEC and demanded false overflow with CLV. Demanded true overflow retains
the original arithmetic. Unknown/ambiguous pointers and public/module/source
observers retain fallback. This uses the existing D-clear source ABI and changes
no frame, memory reservation or calling convention.

Late private stack specialization may replace an SP/FP indirect-Y operand with
an absolute ordinary-RAM operand only when actual emitted-byte analysis proves
one effective address in every reached context. Memory operations and their
order remain. Literal LDY or INY/DEY setup may disappear only when final CFG
Y/N/Z demand permits it. Restoring an increment can expose an earlier Y read;
proofs reach a fixed point and are rebuilt after rejecting any growing block.
Each accepted basic block is non-growing, and labels, source frames, SP/FP
stores and reservations retain their layout. Ambiguous/unknown pointers,
public/module and source physical/arena/image observers retain fallback.
This is a private code optimization under the existing ABI, with no source flag.
Smaller blocks can still move branches across CPU page boundaries; target timing
must be measured separately from byte counts.

Late available-value forwarding may replace ordinary RAM reloads with an
equivalent A/X/Y transfer or known literal. A redundant load can disappear
when its N/Z result is dead in the final retained instruction set. Stores,
their order, frame bytes and protected static entries remain. Full frames
must fit permanently visible RAM; unknown effects and control boundaries
invalidate facts. An unused software arena reservation can qualify when every
actual frame policy is static. Software-stack policies may also qualify for
fixed bytes in a proved private C000-D000 arena. Numeric arena bytes and
symbolic resident cells keep distinct identities, and complete symbolic frames
must lie outside that arena before the pass assumes disjointness. SP/FP fields,
unknown/indirect accesses, control entries and stack operations retain barriers.
An opt-in image audit recognizes only the complete compiler runtime overflow
BRK/self-jump packet while preserving every trap instruction and edge; arbitrary
BRK/RTI and source hardware/image/arena observers still reject the rewrite.

Under the existing D-clear source ABI, word add/subtract by a multiple of 256
may omit its unchanged low-byte arithmetic. Carry/borrow is established for the
high ADC/SBC; its C/V result and the final low-byte N/Z match. Physical saves,
stores and frame layouts remain for this zero-low specialization. General stack
literal expressions may separately omit pending saves and compiler math-scratch
publication after proving that software frames, executable bytes and physical
stack bytes cannot be observed. The ordinary operand is evaluated once; a pure
literal may commute across addition. Absolute and FP-relative recipes retain
the Y conventions of those recipes. Private frame planning may omit an unused
math-scratch slot after the same operand and observer proofs. Remaining nested
operations retain their required width. A result offset can retain the relative
recipe's Y value without allocating a memory cell. Parameters and locals retain
their slots; later compiler scratch and actual callee frame addresses are
recomputed from the smaller layouts. Arena reservations remain explicit and
unchanged. Public/module/observer paths keep their protected layouts and staging.
Private relayout does not promise unchanged incidental register values; explicit
register/stack observers prevent it. This does not
promise equivalent arithmetic for arbitrary ambient decimal mode.

Private literal-left subtraction may instead evaluate the ordinary RHS once,
complement it and use SEC/ADC with the literal. Both low and high additions
execute, including a zero low literal: the complemented low byte still needs
the +1 from SEC. High ADC supplies C/V and the final low result supplies N/Z.
The absolute word recipe leaves low in Y; the relative recipe restores its
offset in Y and uses ORA #0 to restore low N/Z without changing C/V or adding
a hardware spill. Byte reverse subtraction retains its old relative Y offset
even when the frame address is known. Shared operand selection/planning and
the same private frame/image/physical-stack guards control scratch omission.
Public/module/observer paths keep staging. This uses the existing D-clear ABI.


Private static scalar calls may eliminate an earlier compiler capture/copy after
proving that later instructions cannot access its parameter destination or the
removed temporary. Left-to-right argument evaluation and all source parameter
writes remain. A final word argument, including a single-argument call, may be
stored directly with STA/STX after its expression is evaluated. At the old final
copy position, a high-byte reload preserves the exact pre-JSR A/NZ result,
X/Y/C/V/I/D and SP. Any retained earlier copies finish before that reload.
When canonical RAM analysis proves X still holds the same byte, TXA may establish
the identical state instead of LDA. A final byte argument keeps its original copy.

The complete destination and capture frames must have proved unique ownership
and visible, readable/writable RAM; MMIO and RAM beneath visible ROM cannot
justify replacing a capture load. Actual typed storage, canonical interval disjointness, and suffix checks
cover both destination and removed temporary. Unknown or aliasing effects retain
staging. A private helper with explicit `callconv(.static)` remains an ABI
root with its own physical parameters. Its caller may apply the same scheduling
proof in a standalone program after checking retained source addresses and
indexing, machine controls, image movement and page-one observers. Exported
helpers, recursive or escaped parameters, source ASM, managed zero page,
software-stack, module and placement paths remain excluded from this extension.
The high-byte reload describes the immediate result of scheduling. Later
liveness analysis may discard a register setup that the callee overwrites
before use. The actual JSR and typed formal bytes remain required. This introduces no source setting or public
calling-convention change. The store/load transformation itself also preserves
decimal mode; ordinary source arithmetic retains its documented D-clear ABI.

Retained `@intFromPtr` and nonliteral `@ptrFromInt` expressions currently exclude
otherwise eligible private parameters from zero-page relocation. A numeric
literal passed directly to `@ptrFromInt`
does not trigger this extra exclusion. The map records `layout_observer`;
unreachable functions do not taint retained code. This conservative guard covers
observations through another object's address, rather than assuming that only
references spelling the parameter's own label can reach it. Existing export,
address-escape, storage and calling-convention exclusions take precedence.
Private frame adjacency remains an implementation detail. This guard is not a
complete proof for arbitrary literal-address, indexed or external pointer aliases.

The additional `unproven_memory_domain` exclusion covers bounded cases that can
reach borrowed zero-page bytes without an explicit address cast: a retained
public/configured pointer-bearing input together with a possible pointee access,
unproved C64 endpoints/counts of REU transfers, heap-free metadata effects and
potential pointer/index/screen address wrap. Pointer-bearing inputs include
supported nested optional/record/union shapes. Pure pointer-value forwarding
alone does not trigger this exclusion. Earlier owner/storage reasons and
`layout_observer` retain precedence. This is a conservative rejection rule;
absence of the reason is not a whole-program alias certificate.

Argument-store motion may independently prove a fixed resident write safe under
`layout_observer` or `unproven_memory_domain`; this does not make the parameter
eligible for relocation.
The compiler validates the entire scalar capture/copy phase against actual
typed parameters, unique compiler captures and the matching direct callee.
Only the exact scalar copy chunks and byte-free comments may occur during the
copy phase. Labels, stack/status observations, extra operations, malformed or
duplicate metadata and unknown calls decline the rewrite. The machine suffix
proof must still exclude every intervening access to either the destination or
discarded capture. Later indirect/unknown reads retain staging; a volatile word
read completed before capture remains two byte reads in its original order.


R169 may replace private arena loads with immediate values only when the closed
emitted-byte analysis agrees at every reachable occurrence. Unknown values,
unsupported effects and public/module/source observers retain fallback. This
retains all parameter/local/link stores, frame sizes, reservations, destination
registers and status semantics. Private helpers can specialize source-fixed
arguments; exported entries retain their supported external caller domain.
[Verification and memory measurements](../AgentWorking/ARENA_LOAD_VALUES_R169.md)
include original actual-main programs, separate runtime-input private probes
and all prior exported arbitrary-prefix controls.


R170 applies the same agreed-byte rule to ordinary managed static storage from
actual unknown main-entry state and real call/control contexts. Missing software
stack pointers remain absent. Parameters, locals, return slots and all stores /
allocations remain; forwarding changes only loads to equal immediate values.
Unknown or differing values and public/module/observer/alias cases retain
fallback. Exported calling domains remain covered by unchanged native controls.
[Measurements and proof scope](../AgentWorking/MANAGED_LOAD_VALUES_R170.md) include
both conventions, all original benchmark sources and target memory footprints.


R171 may omit plain stores to complete unread private static scalar locals after
typed source/object, closed memory-effect and observer proofs. Parameters, saved
links, return buffers, source allocations and all register/status outputs remain.
Public/module/DLL/placement and ambiguous coalesced objects retain fallback.
The physical contents of specifically unobservable private locals need not track
source assignments. Original typed inventory describes pre-optimization storage
events; zero-byte assembly assignment records permit source-value verification.
No source-visible pointer or observer is permitted to expose an elided cell.
[Measurements and proof](../AgentWorking/PRIVATE_LOCAL_STORES_R171.md) compare
actual computed values at every omitted write and logical bytes at JSR/RTS,
with every other resident/external byte still exact.

R172 extends private scalar-local store elimination to software-arena frames.
Actual typed slot ownership, singleton FP and fully allocated SP are required;
all retained reads and writes are audited for aliases. Parameters, saved links,
scratch, source allocations, CPU outputs and public/module calling domains
remain. Source-value records refer to the actual active frame/activation even
when an unobservable local is no longer physically published. Unknown contexts
retain normal stores. [R172 measurements and verification](../AgentWorking/PRIVATE_ARENA_STORES_R172.md)
include both calling conventions and precise checks on every other arena byte.

R173 may also reclaim an exact canonical byte/word allocation for a completely
unread private static scalar local, after repeating the full typed/ownership/
alias/observer proof. Parameters, returns, scratch, software frames and public
module/DLL interfaces retain storage. An elided object keeps logical source
assignment records and has no physical assembler symbol; the map omits its
bytes and label. Other objects retain their identities at compacted addresses.
[Proof and measurements](../AgentWorking/PRIVATE_STATIC_STORAGE_R173.md) compare
all retained physical bytes and logical source values independently.

R174 can replace a general AX word shift with a zero-high register packet only
when a local reaching definition proves X zero and C/N/Z are dead along every
continuation. A/X/Y, other flags, SP and all memory/source assignment events
remain. Calls/returns keep all raw outputs live in the proof; exported entries
need no fixed-input assumption. Modules, placements, physical observers and
unproved packets retain fallback. [R174 proof and measurements](../AgentWorking/ZERO_HIGH_SHIFTS_R174.md)
distinguish the supported TAY/TYA form from the unchanged public PHA/PLA form.


R179 may omit the physical stores and exact canonical byte/word backing of a
private static parameter after its only call has been completely inlined and
no real entry, address, call, read, alias or observer survives. Explicit ABI
policies and public/module/placement roots retain their interface. Actual
argument evaluation, producer values, registers/flags and stack events remain;
verification records typed logical parameters at their real caller-side setup.
This extends private storage elimination, not the public parameter ABI.
[Proof and measurements](../AgentWorking/PRIVATE_INLINE_PARAMETERS_R179.md).


R180 may omit a private static function's first byte load when every actual
incoming JSR already supplies the identical register byte and the load's N/Z
effects die on every path. All argument stores, frame allocations, source labels,
raw calls/returns, registers/flags and actual stack events remain. Default static
selection makes no register-passing promise; explicit function ABI/public/module/
placement roots retain their interface and entry load. Whole-image and physical
stack observers still prevent this relocation. [Proof and measurements](../AgentWorking/PRIVATE_ENTRY_LOADS_R180.md).


R181 extends private caller byte availability through every predecessor path
inside acyclic helper CFGs, keeping stores, allocations, labels, raw calls/returns
and stack events. An earlier local reload cannot substitute for the all-caller
proof. Register changes, aliases, unknown effects, external interior entries and
backedges reject the transformation. Explicit ABI/public/module/placement roots
stay protected; no new register-passing promise is added.
[Proof and measurements](../AgentWorking/PRIVATE_CFG_LOADS_R181.md).


R182 can substitute a real TAX/TAY/TXA/TYA for a private static load after
proving its source byte at every actual caller and internal predecessor. The
transfer retains the exact destination and N/Z definition, including live flags;
all other registers/flags, stores, frames, calls and physical stack events remain.
No X↔Y transfer or new register-passing ABI is introduced. Root/observer guards
remain those of R181. [Proof](../AgentWorking/PRIVATE_TRANSFERS_R182.md).


R183 can omit an indirect read in a source-private software arena when every
local predecessor path loaded the same byte and preserves it in A. It assumes
no incoming register value. Actual pointer addresses and simultaneous N/Z demand
are independently checked. All Y setup, parameter/local storage, stores, raw
entry/return state and physical stack events remain. Existing exported/arbitrary-
prefix and observer guards stay protected.
[Proof](../AgentWorking/STACK_AVAILABLE_LOADS_R183.md).


R184 omits a direct source-private SP/FP byte STA/STX/STY when the old field
and source register are both known and equal in every actual analyzed context.
Producer loads and their register/flag effects remain; real initialization,
required cross-page restores, parameters/locals, source assignments, frame
links and physical stack events stay. No calling convention or public/module/
DLL/placement interface changes. [Proof and measurements](../AgentWorking/IDEMPOTENT_POINTER_STORES_R184.md).


R186 may remove an idempotent TAX/TAY/TXA/TYA after proving byte equality and
same-byte N/Z provenance or simultaneous dead N/Z. Actual raw entry/return
registers/flags and every source assignment and hardware event remain. Static
code also retains physical-stack observation protection because code shrink
moves return addresses. Public/module/DLL/placement roots remain guarded. No
calling convention or source arithmetic decimal-mode contract changes.
[Proof and verification](../AgentWorking/REDUNDANT_TRANSFERS_R186.md).


R187 can delete unused pure register-copy results only before every physical
or logical source consumer. Virtual scalar/parameter/arena assignments consume
the declared register; unknown source events stop liveness. Fresh facts follow
each deletion stage, preserving raw calls/returns, A/X/Y/P/SP and actual hardware
stack events. Public/module/DLL/placement interfaces and observers retain their
guards. No language ABI or calling convention change.
[Source-aware proof](../AgentWorking/SOURCE_AWARE_DEAD_COPIES_R187.md).

R188 may coalesce a uniquely inlined private readonly word parameter with its
typed caller word, preserving the original LDX/LDA and every raw CPU/source
producer. The caller word must stay unchanged through all later arguments and
every inlined read. Logical parameter snapshots survive caller publication;
only certified snapshot stores and private storage disappear. Configured or
public callees, modules/DLLs, placements, observers, stack conventions and
unproved aliases retain their existing interfaces. No calling convention is
added or changed. [Proof and measurements](../AgentWorking/READONLY_PARAMETER_ALIAS_R188.md).

R189 permits balanced physical PHA/PLA inside the readonly-parameter stability
window. It retains every operation and proves no relative underflow, live
outgoing temporary, SP/flag-stack access or intervening control entry. Raw
registers/flags, hardware bytes/events and complete logical snapshots remain.
The new matched XOR samples measure both parameter conventions through the
same word-returning static API and shared static XOR core; the stack variant's
saved-FP link retains its exact runtime ABI checks. No calling convention or
stack-expression language support changes.
[Measured proof](../AgentWorking/BALANCED_PARAMETER_ALIAS_R189.md).

R190 also accepts a complete retained caller STA/STX publication immediately
before the readonly formal snapshot. Both actual bytes must exist before the
stability interval; all actual stores, raw producers, logical parameter values
and physical hardware operations remain. Private source/type/reference/escape
and public/module/DLL/placement boundaries remain. No calling convention or
return-state contract changes.
[Proof](../AgentWorking/FORWARDED_PARAMETER_ALIAS_R190.md).

R191 can omit an unread byte formal's store/allocation at a unique private real
JSR after entry forwarding. The complete adjacent logical snapshot retains the
old source register/value/order; real entry/call/return and raw register/flag
producers remain. All-static privacy and public/configured/module/DLL/placement
boundaries remain. No calling convention changes.
[Proof](../AgentWorking/UNREAD_REAL_PARAMETERS_R191.md).

R192 can eliminate a private inline word formal's physical storage when only
its low byte is read and equals a stable caller byte. Its complete declared A/X
snapshot, including a possibly different high byte, remains exact. Internal
read_mask=1 metadata certifies only the used byte; full-word aliases retain
full equality. Every producer, real hardware operation and public/configured/
module/DLL/placement boundary remains. No calling convention or type narrowing.
[Proof](../AgentWorking/BYTE_READ_PARAMETERS_R192.md).

### Late constant byte producers

For a closed private standalone image, the backend can fold `AND #0` and
`ORA #255`, specialize an adjacent literal load/copy/PLA into a destination
literal load plus the original PLA, and remove dead register producers under
source-aware liveness. Complete virtual parameter/local publications still
consume the declared registers and full word widths. Ordinary symbolic owned
RAM reads may disappear; numeric, indexed, indirect, zero-page and hardware
reads remain. This pass retains physical pushes/pops, stores and allocations.
Public/module/placement and image/hardware observer gates remain in force.


A late private-image pass can now remove exact balanced temporary PHA/PLA
packets. Their straight-line bodies must preserve A or be an exact neutral X/Y
round trip; source events, labels, memory operations and calls bound the packet.
Live NZ must already reflect A, be dead before any consumer, or be restored by
ORA#0. All removed flag kills are closed together before querying liveness.
Only the written free hardware cell loses its old content; active bytes,
stack balance, full parameter values and source register/flag results remain.
Public/module/placement and explicit hardware/image observers keep their gates.


The late register-temporary pass can loan Y for a bounded high-byte word
operation. TAY saves the low A, the unchanged high operation consumes no Y and
overwrites NZ before any reader, and TYA restores A/NZ. Original Y must be dead
until a real overwrite, or at a private return whose every actual caller is
proved safe. Loops with no Y reader are allowed; source Y events, joins and
unknown calls remain consumers/barriers. An explicit frame policy still retains
the function and fixes its ABI; private Y is caller-clobbered implementation
state. Public/module/placement and observer guards remain. Root Y and declared
A/A-X results are preserved; no parameter width or source word value narrows.

A removed temporary pop after ADC/SBC needs separate NZ reasoning under NMOS
decimal mode: the arithmetic flags can describe an intermediate result. Keep
ORA#0 where result NZ is live; omit it only after a genuine liveness proof.


A late known-byte pass can replace neutral A0 ORA/EOR or AFF AND with LDA using
the identical operand/addressing mode. All actual memory reads and physical
stack operations remain. Only dead pure A producers may disappear after staged
full-register/flag and source-consumer checks. Constants are block-local; source
word snapshots, parameter conventions, frame widths and public/module/placement
roots remain. No ABI or source-owned configuration changes are introduced.


Late private owned reloads exposed by inlining/aliasing may disappear when the
same destination already holds the byte and source-aware simultaneous NZ demand
allows omitting the refresh. Full source publications and ABI results remain.
Proof read points can then refer to the actual CPU register, checked against
owned RAM and complete logical parameter values. They cannot synthesize a CPU
value from a source shadow. Effective frame policies and public/module/placement
roots remain; no register-passing promise or formal width is added or narrowed.


A final pure CPU-result pass may remove arithmetic, comparisons, index updates,
copies and flag definitions only when every written physical register/status bit
dies before any real or source consumer. Candidate-own and later removed flag
kills cannot prove an earlier deletion. Complete source values and all memory/
stack operations remain; SP/mode/control effects and public/module/placement
roots keep their guards. No new return mask or ABI relaxation is introduced.


Late inlining may remove a private static function's single physical call and
final return after earlier cleanup, including bodies with closed internal
branches. Logical source entry/return and complete formal/local values remain;
static frames and source widths persist. Explicit function policies and public,
module/DLL, placement and native/hardware observer contracts remain protected.
New late bodies cannot touch SP/hardware stack or change processor mode. The
only physical stack difference is the proven deleted two-byte return frame;
caller/root/final SP and unrelated hardware behavior stay exact. This adds no
calling convention, return-register mask or source optimization flag.
See AgentWorking/LATE_CLOSED_INLINE_R200.md for the measured static/stack matrix.


After a successful late inline, source-aware CPU and owned-reload cleanup can
remove now-unconsumed argument transfers. Ordered complete source words remain
checked at synthetic inline entries/returns, including every formal high byte.
Synthetic markers do not add physical scratch-register consumers; each removed
result needs an independent physical/source def-use proof. Raw actual call,
return and root CPU/SP state and all hardware events remain exact. No new private
return mask or public/module/DLL ABI exception is introduced. R201's actual
read replacements check the real register against real RAM/source values.


Closed inline readonly parameter coalescing also permits mutable scalar locals and nested acyclic pure calls when actual control-flow and storage lifetimes are closed. It may reclaim private ordinary-RAM word snapshots while retaining complete logical parameters. Alias paths can pass through virtual formals; byte masks constrain physical reads without narrowing declared types or dropping high-byte publications. Physical/root CPU/SP, public/configured/module/DLL roots and stack conventions retain their contracts. R202 adds no source setting or private return-register mask. See AgentWorking/CLOSED_PARAMETER_ALIAS_R202.md.


Closed inline coalescing also permits exact matching u8/i8/bool one-byte parameters. Their full width1 publication is distinct from width2/read_mask1 word aliases. Early and word eligibility retain their rules; all producers and actual typed values survive, and source-owned stack/public/module/DLL contracts remain protected. Byte snapshots currently require an adjacent direct LDA. See AgentWorking/BYTE_PARAMETER_ALIAS_R203.md.


Late unread-parameter cleanup may remove the physical snapshot of a uniquely inlined private scalar parameter after complete reference/ownership/closed-window proof. The parameter remains a complete typed logical value through actual A/X publications, including both word bytes. This needs no caller alias and adds no return-register/flag mask. Logical nested caller and physical scope are distinct; public/configured/module/DLL and stack boundaries retain their contracts. See AgentWorking/LATE_UNREAD_PARAMETERS_R204.md.


A certified private inline argument packet may keep a complete u16 in actual Y/A instead of transient A/X while preserving both typed argument bytes. Such a logical inline entry is not a physical exported ABI. R208 restores identical raw A/X/Y/P/SP before following code, retains real call/root/public boundaries, and rejects configured/exported/module/placement or stack callees and intervening observers. No source calling convention changes. See [R208 evidence](../AgentWorking/INLINE_WORD_TRANSFERS_R208.md).


Internal readonly argument publications may use `memory=actual` with byte0/1 to capture a complete original u16 from actual mapped caller RAM at that source point. This is not a delayed live view or a CPU input from a shadow. R209 uses it only after full typed readonly alias/ordinary allocation/closed ownership proofs and restores identical raw CPU after immediate killing loads. Every allocation and real call/public ABI remains intact. Register-only source-aware liveness treats the RAM carrier as a boundary; later passes must model its memory dependence explicitly or fail closed. See [R209 evidence](../AgentWorking/READONLY_ARGUMENT_LOADS_R209.md).


R210 extends private inline u16 argument coalescing to a callee TAY/TXA low-save pair. The caller already keeps low in Y, so removing both that save and the round trip preserves the complete actual Y/A argument and exact raw CPU after the final TAX/TYA. Configured/exported physical callees remain protected. Existing RAM argument publications retain identical full types/values; the new rule adds no ABI or source syntax. See [R210 evidence](../AgentWorking/EXTRA_LOW_SAVE_R210.md).

R211's private widening fusion may publish the actual carry flag as `register=c`, exclusively for byte 1 of a complete original two-byte scalar parameter. The value is exactly 0 or 1 at that source point. It is a full high byte, not a narrowed parameter type or permission to mask public flags. Source-aware liveness consumes carry; other carry-publication positions fail closed. Exact zero-high producers, pure private inline ownership and raw packet endpoints are required. Public/configured/module/DLL and real stack ABIs retain their contracts. Late scalar-local cleanup separately retains original mutability/type and every complete assignment through actual A/X publications, including locals in sealed retained private bodies. RAM source carriers and alias roots remain storage dependencies. See [R211 evidence](../AgentWorking/CARRY_SCALAR_SELECTION_R211.md).


R212 summarizes only source-proved private pure word recurrences with unconfigured static interfaces. It preserves the complete original u16/u8 types, zero-trip behavior, final state/index and raw physical return ABI. Intermediate private computation values are explicitly unavailable during a replacement and available from actual RAM at its end; the compiler does not invent old helper snapshots. Public/configured/module/DLL/stack roots remain protected. The source integer domain is binary arithmetic; this rule does not promise decimal-mode backend equivalence. See [R212 evidence](../AgentWorking/LOOP_RECURRENCE_DESIGN_R212.md).


R213 preserves real stack calls, complete original parameter/local types and every frame/link/capacity/overflow write. Private literal frame stores may use an actually dead X/Y while returned A remains in its register; high arguments may store actual X directly. Zero-high byte bias may form its full word high byte from a constant0..8 plus actual low ADC carry. Live flags/Y get real restores, and raw physical call/return boundaries remain exact. No source narrowing, new convention, public ABI mask or synthesized source value is introduced. See [R213 evidence](../AgentWorking/STACK_REGISTER_PACKETS_DESIGN_R213.md).


R215 shares carry-based widened-byte selection with ordinary owned static RAM
and recognizes retained PHA/PLA word packets. It preserves complete formal
parameter cells, declared result types, real calls and raw physical call/return
state for the changed source families. Existing typed unused-local proofs may
then reclaim unread private u16 locals in configured static helpers; original
source types/mutability stay intact and assignment publications use actual AX.
Exported/module/placement and machine/frame observers remain guarded. Shift
strength reduction uses the binary source domain; the eligible packed-BCD
high-byte carry identity separately has native decimal/invalid-byte evidence.
See AgentWorking/BYTE_BIAS_WORD_PACKETS_R215.md for exact domains and limits.


R217's final pure-value cleanup can close a read-free CFG cycle while still
checking every reachable read, source publication, call and exit. Actual call
and return CPU state stays fully live, including X for byte/void returns; no
private return masks or new caller-clobber promises are used. Complete parameter
cells, frame/link behavior, typed values and physical memory/stack operations
remain. See [R217 evidence](../AgentWorking/UNREAD_CYCLE_VALUES_R217.md).


R218 may keep a complete explicitly typed private u8 local in actual X across
a closed inline selector, publishing each real assignment from X and replacing
its final byte add with TXA/CLC/ADC of the other operand. Original types and
parameter cells remain. X must be dead before any actual subsequent consumer,
call or return; byte return types never substitute for that proof. Public/module/
placement/stack and source/address observers retain their guards. No new calling
convention or private return mask is introduced. See
[R218 evidence](../AgentWorking/SELECTED_BYTE_REGISTER_DESIGN_R218.md).

The late ordinary RAM reload availability pass retains the full actual static call/return CPU contract. It removes a load only after proving the target register already equals the exact ordinary RAM byte on every admitted predecessor path and the removed N/Z definition has no actual source/native consumer. It infers no register preservation across JSR/RTS; complete original parameters and source types stay intact. Stack/public/module/placement admission remains conservative.


R221 extends the private source-proved closed recurrence to wrapping word s'=s+i+b. Original full parameter types and declared calling policies remain authoritative. Real public/configured/module/DLL/stack functions remain protected roots. The replacement restores actual complete loop-exit and physical-return CPU state under the existing D-clear source ABI; it introduces no return mask or callee preservation assumption. Only explicitly unavailable private intermediate computations may change. The independent proof enters actual enclosing physical functions and executes original caller prefixes and complete word aliases. See [R221 evidence](../AgentWorking/LINEAR_WORD_RECURRENCE_DESIGN_R221.md).


R222 may omit a complete two-byte saved-FP write only for a genuine source stack call whose full original caller/callee frames, exact source offsets and actual native FP/SP agree, and whose link has no possible reader/alias/source observer in the closed program. A live or unresolved byte retains both stores. Capacity, frame/parameter objects, overflow traps and real JSR/RTS remain; the existing source-aware dead-value proof may then remove the unused immediate loads. Complete actual call/return AXYP/SP and original typed parameter bytes stay exact. Public/module/DLL/placement/code/arena/ZP/hardware observers retain fallback. This does not promise arbitrary unwinding through an unobservable optimized private link. See [R222 evidence](../AgentWorking/SAVED_FRAME_LINKS_DESIGN_R222.md).

[R311](../AgentWorking/SHARED_LINKS_R311.md) also permits this
elision for a private callee with two known frame bases. The native
outgoing call must prove the exact child FP and full reserved SP.
Both frame contexts participate in the read exclusion. An unknown
offset or any possible reader keeps both bytes. The two-byte
reservation, complete parameter area and actual calls remain.


R228 can reuse existing RAM-register availability and exact word-load packets in
closed private leaf regions of an otherwise opaque application. Original full
parameter/local objects and every function entry/caller return address remain;
saved instruction bytes become unreachable tail padding. Source literal bounds
are combined with native complete-frame origin bounds, including forwarded owned
objects and dummy-read margins. Only bounded own-byte/color-border assembly may
coexist; unknown code/HW/IRQ/banking/public/module/placement/configuration observers
retain the prior emission. This changes no ABI, memory reservation or decimal-mode
contract. See [application proof and measurements](../AgentWorking/APPLICATION_LEAF_REGIONS_DESIGN_R228.md).

R229 also permits the existing pure internal affine-loop transformation in retained explicitly static roots. Their original real entries/calls, full parameter and local cells, declared policies and word A/X return contract remain. Every configured/default frame must be static; stack, module/DLL, public and placement guards remain. New root/repeated-addition admissions decline explicit CPU-register or hardware-stack observers. Y remains caller-clobbered: the full-source proof checks actual helper entry CPU, all other return bits, final program CPU and complete physical parameter bytes. No source type or calling convention changes. See [R229 proof and measurements](../AgentWorking/DECLARED_STATIC_AFFINE_DESIGN_R229.md).

R230 additionally recognizes an iteration-local full-word temporary initialized from the original index and repeatedly doubled. Its lexical lifetime ends in the pure replaced body; original count/seed/index/total cells, full types, retained static roots and real calls remain. The same physical observer and complete image guards apply. Only source index/total have restored RAM-availability claims at the exit; no final temporary value is invented. The current unused full2B declaration remains, adding2B working storage against prior downstream-reclaimed output. See [R230 ABI and measurement proof](../AgentWorking/SELF_DOUBLING_AFFINE_DESIGN_R230.md).

R231 reuses typed private word operands after computing a compound left expression and in word +=, preserving original operand evaluation order and full A/X word values. New routes require existing full source stack/image/hardware observer exclusion. Source slots, frame sizes, relative FP, capacity/traps and real calls remain. Scratch reservation stays; observed arena writes may shrink. Existing arena forwarding may publish a full source word in AX, with both bytes recorded, rather than RAM; no stale physical value is invented. Actual source/native proofs cover fixed and recursive changing frames, full parameter cells, raw call/return CPU and physical call/stack payloads. See [R231 ABI and measurements](../AgentWorking/STACK_WORD_OPERANDS_DESIGN_R231.md).

R232's closed affine stack sums preserve complete original byte-count/word-seed/index/total cells, full frames/capacity/traps and real entries/calls. Source all-context frame offsets must agree with actual native FP AND SP; unknown frames retain prior code. The matched word latch defines the nonzero exit's Y=count/C1/V0; zero-trip V/Y stays. Original source index/total are restored in full RAM, while summarized iteration intermediates are explicitly unavailable. Static recipe behavior is unchanged. See [R232 ABI/native proof](../AgentWorking/STACK_AFFINE_DESIGN_R232.md).

R233's bounded selector word-add leaf rewrite retains full original formal/local cells, actual static calls/return addresses and all raw AXYP/SP endpoints, including native decimal-mode controls. Original PHA/PLA values and all ordered source/HW writes stay. Interior debug anchors may merge, without renumbering source labels; external interior entries/addresses decline. Module/DLL/public/configured/stack conventions are excluded. Ordinary readonly table reads change, so this is not full bus-journal identity. [R233 proof](../AgentWorking/SELECTOR_WORD_ADD_DESIGN_R233.md).

R234 reuses existing pointer arithmetic in certified private default-static application regions when every physical JSR precedes every edit. Saved bytes become unreachable tail padding; actual call/return bytes, original function entries/frames and section maps stay. Internal branch operands can relocate while retaining widths and label names. At each matched setup's mapped endpoint AXYP/SP, full source/index/scratch/final-pointer words and pending PHA byte stay exact. Only two private transient pointer base-preload writes may disappear; source/HW/final-pointer writes remain. Public/module/DLL/configured/stack/unknown observer cases retain fallback. [R234 proof and measurements](../AgentWorking/REGIONAL_POINTER_FORWARDING_R234.md).

R235 may reserve the same proved complete private software frame once around a closed loop. Caller SP stays at the reservation top between calls and returns to its original base on the common loop exit. Every actual callee entry/RTS retains its original full FP/SP, parameters, frame capacity and raw call/return CPU contract. Stack callers retain parent-link accounting. Source/native contexts, address independence from SP, scratch/NZ death, closed control, overflow and physical-observer guards must all agree; public/module/DLL and unknown contexts retain fallback. Code and return PCs may relocate, so physical return bytes are validated against each image's own PCs. This is not a promise of old transient private SP snapshots. [R235 proof](../AgentWorking/LOOP_STACK_RESERVATION_R235.md).

R236's regional pointer consumer may certify absolute-indexed operands into storage structurally after the entire edited function, for the complete unsigned physical index domain. Real data and actual source entry/RTS raw CPU/full formal objects remain exact; original by-value Board stays nine bytes. Ignored NMOS wrong-page read values may differ only within independently bounded ordinary RAM under the existing physical-observer exclusions. Immediate/source pointer origins retain their previous proof. No calling convention or bus-value-journal guarantee is introduced. [R236 proof](../AgentWorking/INDEXED_ORIGINS_R236.md).


R237's private regional control simplifier retains all original source function entries, complete formal/frame objects and source calls. Internal JSR PCs may move under source/native physical-observer exclusion. Every actual call/RTS must retain its own PC/SP/high-low return payload; comparing different images uses precise real-call payload roles only, with all source/PHA/PHP bytes and raw observed AXYP/SP exact. Merged aliases may reorder code-label map lists, while section layout and membership remain. Public/module/DLL/configured/stack conventions retain fallback. [R237 proof](../AgentWorking/REGIONAL_CONTROL_R237.md).


R238 may carry a same-owned-byte register fact across a real private call only after proving the actual immutable native callee preserves that register and does not write an alias of the byte. Transitive unknown/recursive calls and indirect/indexed/numeric effects decline. No ABI clobber/preservation promise is inferred from source signatures or imposed on public/module/DLL/configured/stack conventions. Full original calls/formals/frames/source stores remain; precise per-image own-return payload proof is retained. [R238 evidence](../AgentWorking/CALL_AVAILABILITY_R238.md).


R239 may omit an intermediate private software SP/FP byte store only if every native path overwrites it before any read, address dependence, call, RTS, trap or unknown observer. Complete original FP/SP, full stack formals/frames/capacity and raw CPU remain at actual source entries/returns. Source/parameter/arena stores and real calls remain; only unobserved transient pointer values and dead producers disappear. Public/module/DLL/physical-observer contexts retain fallback. [Proof](../AgentWorking/TRANSIENT_STACK_STORES_R239.md).


### Private recurrence-prefix optimization

The late private loop-prefix optimizer may summarize unobserved pure iterations and retain the original complete final stack call. Declared conventions, full formal widths, frame/capacity and public/module interfaces remain. The retained call matches the original last logical call in raw CPU/FP/SP/formal state; dynamic private call count can decrease. Unknown observers/effects/contexts retain ordinary calls. Decimal mode retains the original loop. This is a loop transformation, not a per-call ABI change.


### Certified regional value/control optimization

Certified regional boolean, pure-value and jump-chain rewrites preserve complete source interfaces and raw call/return state. Real JSRs stay; internal call PCs can move within a fixed code extent, under the existing no-code/HW-observer proof and own-return validation. Public/module/DLL and unknown-observer contexts retain ordinary lowering.


### Invariant private loop arguments

A certified positive private loop may initialize an invariant full-word formal before its first iteration while keeping every real call, complete formal width/frame and raw call/return state. The private storage is not a source parameter value until the actual helper entry. The optimizer must exclude early observers and all alias/clobber paths; public/module/DLL/configured/stack/unknown contexts retain fallback. This changes no source arithmetic mode or calling-convention contract.


Private invariant byte parameters may be published before a positive fixed loop while retaining every real call and complete typed frame. Moving publication across an intervening private call requires actual transitive no-read/no-write proof for the early-initialized bytes; an unchanged parameter value alone is insufficient. Guarded indexed table reads also need disjoint NMOS dummy-read addresses. Public/configured/mixed/stack/module/DLL/unknown contexts retain their existing guards and fallback. This adds no source or ABI semantic exception.


Finite byte-membership strength reduction can retain the full private u8 parameter domain, every call and complete raw return CPU state. An exact source/native decision proof must preserve carry independently of the boolean result. The current bounded parity consumer retains physical zero-fastpath/return/call addresses and all ordered memory/HW effects. No ABI exception or parameter narrowing is introduced.


A positive fixed range can publish the high zero of a complete private usize capture before its loop, while keeping the full two-byte object and actual parameter calling convention. Original low capture writes and every real call remain; body/callee alias invariance and no-earlier-read proof are required. Removing the old zero producer additionally requires A/N/Z death before any consumer. No public/module/DLL or source ABI exception is introduced.

Private word-return cleanup may retain the complete returned value in A/X while a source-aware liveness proof borrows dead Y for fixed private frame/pointer stores. Both return-cell publications, their allocations, original calls, frames/reservations and actual FP/SP publications remain. A live old LDX-high N/Z result is restored with INX/DEX; otherwise the source-aware proof must establish its death. Unknown/public/observed cases retain the ordinary bridge. This is an internal native rewrite, with no change to argument/return widths, decimal-mode contract or public/module ABI. See `AgentWorking/WORD_RETURN_REGISTERS_R268.md`.

Private relative word arithmetic may use one balanced PHA/PLA temporary instead
of an indirect compiler-scratch result save/reload. The same existing private
software-frame, movable-image and hardware-observer checks as literal
arithmetic apply. Full source/formal slots and allocations remain; raw return
AX/Y/status/SP are preserved. The temporary can increase hardware high-water by
one byte, which measurements report separately. This adds no public calling
convention or source arithmetic exception. See `AgentWorking/RELATIVE_WORD_TRANSPORT_R276.md`.

A private counted loop may publish an invariant high component of an original full-u16 argument scratch word once before its proven positive first iteration. Both original formal bytes, low publications, real calls, frame layout and final scratch value remain. The optimizer must prove actual source/target ownership, no early observation or alias, stable value/writes, source-aware X/NZ death through the real callee entry and unchanged physical call/data layout. Public/module or unknown contexts retain the ordinary captures. This changes no public argument/return width or D-clear arithmetic/address ABI; existing supplemental D-set tests remain. See `AgentWorking/LOOP_WORD_HIGH_ARGUMENTS_R270.md`.


### Fixed-extent private recurrence copies

The compiler may inline a fully proved private recurrence call into existing unobservable caller padding while retaining its original normal/private entries, complete source parameters, storage and stride table. Binary RTS paths become jumps to the real caller continuation; the decimal tail becomes a real normal-helper JSR. D/I/Y and full result/source state retain the original contract. Original source arithmetic/address ABI remains D clear; supplemental decimal/status/SP behavior is still verified.

Removing a private JSR/RTS removes its physical return-address writes during that transaction. Raw hardware-stack or changed-code observers in source or native input prevent admission. Other real calls retain their own payloads, and complete CPU/SP equality resumes at the actual continuation. This supplies no new permission to alter public/module entries, allocations, arena/ZP policy, arbitrary call ABI or address-visible code. See `AgentWorking/RECURRENCE_INLINE_R271.md` for the exact consumer and original-domain evidence.


### Private call-input liveness

The compiler may omit pure incoming register/flag setup at a private source call when it proves every written output unread along the caller continuation and the actual callee prefix overwrites those outputs before any read, call, return or unknown boundary. This is an implementation-specific proof for that real edge, not a public register-clobber guarantee. Full source parameters and widths, memory effects, stack reservations, guards, FP/SP, return cells and actual calls remain. The normal call/return observer barriers, exported/module/DLL interfaces and D-clear arithmetic/address contract remain unchanged. See [R272 evidence](../AgentWorking/CALL_INPUT_DEAD_VALUES_R272.md).


### Exact native flag reuse

The compiler may remove a canonical CLC, SEC or CLV only when forward control-flow facts prove that the raw flag already has that instruction’s exact result on every incoming path. Entries begin with unknown flags; real call/status boundaries discard knowledge, and joins include all reachable predecessors and backedges. This is exact CPU-state reuse, not a new register-clobber or D-mode promise. The current complete-application consumer retains all original source parameter widths, source/memory effects, real calls and normal/private entries under its existing source/native/physical observation proofs. Decimal/direct-helper behavior remains checked. See [R273 evidence](../AgentWorking/FLAG_FLOW_R273.md).

### Repeated private stack calls

A call may reuse the two saved caller frame bytes and the low bytes of FP
and SP when all four stores would write the values already present on
every incoming path. Both full pointers must match the required child
frame and its end at the guard and JSR. Each removed immediate load must
have unobserved A/N/Z outputs through the caller and callee entry. The
callee can also be used at another frame address. The compiler preserves
all formal writes, frame sizes, reservations, overflow handling and return
behavior. Exported, module and DLL interfaces keep their existing contract.
See [the proof and measurements](../AgentWorking/REPEATED_STACK_SETUP_R278.md).

### Private arguments in counted loops

When the compiler proves that a private static helper receives invariant
pointer words, it may reuse their bytes while preparing a call. A later
argument can still read the old formal storage through an index or pointer.
The compiler keeps that read ahead of every formal write. It may interleave
writes to distinct parameter cells with the remaining independent loads
and scratch writes. It preserves the scratch values, complete parameter
bytes, incoming registers and flags, physical JSR and return address.
The rule excludes exported helpers, modules and custom stack or zero-page
configurations. See [R279](../AgentWorking/LOOP_CALL_SCHEDULING_R279.md).
