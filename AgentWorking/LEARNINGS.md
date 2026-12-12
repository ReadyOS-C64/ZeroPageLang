# ZeroPage Design Learnings

## Verify the base address as well as the board contents

[R326](RECORD_POINTER_R326.md) retains the actual record argument.
Exercise a second object at every low-byte alignment and check the
original object, canaries, return registers and flags. A fixed address
can pass every normal game scenario. Keep local reuse separate from
loop hoisting, which also needs proof across control edges and writes.
Recheck cycle counts on the linked image because a page crossing on a
hot branch can outweigh all the saved setup instructions.

For the current word stack helpers the two bytes below the nested
frame are unused. Check that both reads and writes there fail the
test, while retaining the saved-link check for historical binaries.

## Measure the whole program when compacting an initializer

[R325](RECORD_CLEAR_R325.md) preserves each private record byte and
initializes it again on reentry. Select only after call-capture pruning and
register cleanup. A 14-byte scalar clear can cost either 60 or 84
cycles depending on which loads remain. The loop takes 83 or 84.
Compare page-sensitive routines and zero-page claims in the linked
application. The smallest loop regressed both.
Keep dynamic pointer reads and read-modify-write operations separate
from plain video stores when checking for layout observations.

## Pack only the bits that the loop will consume

[R324](PACKED_DIVISION_R324.md) prepositions the six unused decimal
dividend bits before sharing a word with the quotient. At each back
edge compare the delayed quotient bit in C as well as the packed RAM.
A final word rotate publishes that bit. Require full state at return.

## Use flags at a join when all incoming paths agree on their meaning

[R323](QUOTIENT_CARRY_R323.md) carries a quotient decision in C
through both outcomes of a 16-bit comparison. Check the precise
flag producers on each edge, including decimal SBC. For packed
recurrences also check the relationship between both original
words after every iteration and reconstruct them at exit.

## Recheck the first consumer after operand commutation

[R322](REUSE_HIGH_R322.md) shows how the new operand order can make a
later reload unnecessary. Prove the value and the flag lifetime,
then retry the shorter original edit if the larger saving would
introduce a page crossing.

## Track each byte across the call

[R321](ENTRY_ADD_R321.md) commutes ADC separately for the low and
high bytes. Installing an inner frame kills A while preserving X.
Require every source and machine call to agree and keep the existing
stores. Check the changed ADC against the old access to the same
byte, even when the instruction order has changed.

## Separate pointer setup from the validity of its input

[R320](INDIRECT_ORIGINS_R320.md) binds listing addresses and typed
pointer carriers. Peddle can check the setup for every index while
assuming the carrier value. That assumption still needs independent
validation before a code motion or a change to observable RAM. Close
the owner at each section end, including before runtime code.

## Measure an enclosing application routine before expanding eligibility

[R319](SHEET_TRIAL_R319.md) times the real decimal display entry in
both Spreadsheet images. Keep adjacent code and data byte-exact.
Compare ordered display writes and residual hardware stack bytes
as well as the computed result. Separate decimal-mode arithmetic
from decimal formatting. Preserving every outside byte at return
still leaves indirect and asynchronous observers to prove.
A shorter routine in a fixed footprint saves no loaded RAM.

## Keep argument stores on the owning side of a call

[R318](ARGUMENT_COPY_R318.md) preserves the second word in registers
while the wrapper copies the first. Every incoming edge must prove
both the source value and a way to restore the borrowed register.
At fixed stack depth an immediate LDY can restore Y, provided the
next frame setup kills N/Z. Check the removed reads individually
and keep all writes in the comparison. Hoisting stores above the
current software stack can expose a future frame to observers.

## Convert a decimal-sensitive countdown before using DEY

[R317](COUNTDOWN_R317.md) handles a count of $10 by subtracting one
with the original decimal flag and adding one back in binary with
INY. The two results correspond to 16 and 10 trips. This works
because all remaining decimal decrements are single-digit. Check
the original overflow result on every path that skips arithmetic.
A larger count may cross another decimal boundary.

## Verify dead hardware stack writes at the original sites

[R316](REGISTER_REMAINDER_R316.md) removes a pair of temporary pushes
after register allocation. Require a closed program with no physical
stack observers. Bind the original push PCs, validate the order,
values and number of removed pushes, and compare every retained push.
Each image must still return through its own addresses. When reporting
peak depth, distinguish harness JSR bytes from the program's own peak.

## Separate loop-carried values from return-only state

[R315](EXIT_STORES_R315.md) recovers the final subtraction decision
from quotient bit zero. This frees Y for the counter. A scratch word
may still be live at return even when no next iteration consumes its
intermediate contents. Prove the absence of other readers and list
each deferred byte in the paired checker. At exit compare everything,
including flags and hardware stack contents. Decimal-mode behavior
can rule out a cheaper decrement even for a constant trip count.

## Recover carry chains across adjacent word operations

[R314](RESTORING_STEP_R314.md) uses the dividend's final outgoing
carry as the first remainder rotate input. AND and PHA preserve
carry. Preserve the old pushed bytes even when only a single bit
changes. INC implements OR with one only on a proved even byte.
A bottom-tested countdown needs the original exit carry and overflow
semantics, including callers with decimal mode set.

## Treat memory shifts as two writes on the 6510

[R313](PRIVATE_SHIFTS_R313.md) requires ordinary, disjoint private
words. Check both the old-value bus write and the result, and use
the second shift to prove which first-shift outputs are dead.
Keep the scratch high-byte stores. PHA and PLA variants have
separate hardware-stack obligations even when the SP delta is zero.

## Carry a proven selector result to final placement

[R312](FALLTHROUGH_R312.md) delays byte removal until the final
assembly is known. Keep the actual selected text and reject any
intervening changes. Check both layouts for code and stack observers.
Test page crossings from the PC after the branch operand. Distinguish
the selector's original extent from the final resident bytes.

## Keep disjoint frame addresses separate

[R311](SHARED_LINKS_R311.md) retains two exact addresses alongside
the conservative interval. Widen on any third distinct address,
including a value between the two endpoints. Check a call's incoming
frame at its own JSR. A shared callee's merged entry alone cannot
identify which caller supplied it. Validate the original saved bytes
and the new untouched bytes independently before comparing frames.

## Separate the first iteration from the rotated backedge

[R310](RECURRENCE_SEED_R310.md) checks the emitted counter and mask
setup against the typed producer. A decimal helper that can clear D
would invalidate specialization on the next visit. Preserve the
status-setting instructions on that path even when their branch
is gone. When moving stores across a leaf, reject intervening reads
and writes, compare the original store values, and audit every skipped
byte until its replacement write. Never waive the whole frame.

## Keep table data when deleting a recurrence helper

[R309](RECURRENCE_CLONE_R309.md) keeps both tables inside an otherwise
unreachable interval. Record the removed fill separately from the
object length in the map. Check each actual indexed load before
relocation, check the new last byte against the new page and check
the post-operand PC of every retained relative branch. Reconstruct
even the skipped operands. The binary backedge bypasses an old
nonzero-index load, so changing it can evade runtime corruption tests.

## Prove the first visit before folding private argument traffic

In [R308](PRIVATE_ARGUMENTS_R308.md), merging the initial zero counter
with backedge states invented a zero-trip path. Keep them distinct until
a counter write invalidates the initial fact. Track differences through
JSR and every return path, and test both sides of each branch. Check all
scratch bytes at GETIN and at exit. Compare branch page costs with the
image before deleting any bytes. A smaller intermediate image can put
the wrong branches across a page.

## Keep the frame root and prove the value at each caller

[R307](PRIVATE_Y_R307.md) follows Y across emitted calls and private
returns. A private frame setting requires the routine to remain.
Its caller-clobbered Y may still be dead. Retain flags independently
and recompute demand after deleting a definition. A single Y-indexed
read or branch observing N/Z can defeat a rewrite. In a comparison,
predict actual Y on each side and require the same logical input at
each consumer. Bind any differences to instruction addresses.

In complete applications, compare all argument slots by label at
keyboard stops. Screen and game-state checks missed three changed
scratch bytes in a deletion trial. Hoisting two invariant stores while
retaining the index publication preserved the observed bytes and
measured faster than deleting the three stores.

## Separate live frame bytes from dead entry points

[R306](PRIVATE_PLACEMENT_R306.md) finds no remaining native users
of the standalone predicate after mask inlining. The inlined code
still uses every formal. Recheck every control target in the deleted
interval and preserve the frame as a separate object. Check the
incoming branch guard and the actual table extent before shrinking
a full unsigned index window. When code moves, validate the real
return payload on each side before comparing logical call sites.

With whole groups and no padding, a subset of groups fixes the
next PC independently of order. Memoize failed subsets, preserve
PC+2 page costs and verify the resulting labels. Use real interior
labels from the emitted code in rejection tests. Equivalent source
variants can assign the same statement ID to different functions.

## Recover the last arithmetic flags when biasing a register

[R305](SCREEN_PAGE_R305.md) keeps the screen page in X. The final
SBC restores the offset and must reproduce the previous C and V.
TAX sets Z from the offset high byte while the old CPY always set Z.
Check this precise intermediate value, then verify equality after
DEY. Moving the initial pointer write across the mask update also
requires checking its actual address and value. Replaying the old
and new schedules through a shared emitter keeps that proof tied
to the real code.

## Check the read before an indexed store

The [R304 display trial](PRIVATE_WORD_WRITES_R304.md#separate-display-experiment)
showed why matching screen writes alone is insufficient. The 6502
reads the uncorrected page before an indexed store. Replacing Y zero
with a pixel index can change this read even when every written address
and value agrees. Check ordered reads with idle accesses enabled.

## Follow physical bytes across software frame reuse

[R304](PRIVATE_WORD_WRITES_R304.md) follows each nominated byte until
a retained write replaces it. A function return alone cannot establish
that a stack local is dead. A later invocation can reuse its address
for scratch, an argument or a link. Merge pending writes by union,
check both bytes independently and protect resident values on exit.
Bind skipped writes by instruction address and A/X payload. Check
indexed store dummy reads separately from real loads. Report distinct
bytes written separately from stack high water and reserved capacity.

## Keep an intermediate word on the hardware stack

[R303](EXPRESSION_STACK_R303.md) removes TAX, PLA, PHA and TXA only
when a preceding PHA owns the top byte and LDX kills X and NZ after
the high push. For direct scratch stores, prove the high operation
cannot read the earlier low write. An old FP reload establishes the
index after TAY. Removing both requires a separate proof that Y still
holds FP low at the earlier store. Check indexed dummy reads, caller
decimal mode and all final page crossings. Compare hardware stack
journals at the specific old push sites, including wrapped SP.

## A loop can carry X while its counter stays in RAM

[R302](WORD_LOOP_LAYOUT_R302.md) proves the high state byte separately
on both incoming edges. Keep both initialization stores and check the
zero-trip exit. Try ordering closed functions with their frames before
spending bytes on page padding. Reprice branches from the following PC
and bind frame comparisons by owner and offset. The NMOS RTS sequential
fetch can land in the next frame after padding disappears. Check that
fetch separately from actual frame reads.

## A varying frame base can still have a constant page

[R301](INDEXED_FRAMES_R301.md) uses FP low as an index and adds each
slot offset to the page address. Prove the endpoints of every effective
address range and exclude page carry, including dummy reads on stores.
A caller's decimal flag can invalidate arithmetic used to infer a page.
The mode-independent proof treats ADC and SBC results as unknown.
Measure each contiguous sequence separately. A later sequence can be
profitable even if it uses a byte saved by an earlier one. Use signed
layout shifts because the first instruction can grow before later
deletions pay for it. Recheck the final layout and all pointer ranges.

## Verify the removed reads individually

[R300](WORD_RETURNS_R300.md) keeps a returned word in A/X even while
publishing a low SP byte with Y. Bind each old reload to its exact PC
and storage address. Check its value against the saved return before
excluding it from a differential trace. Compare relocated static cells
by owner and offset and keep the arena addresses literal. An incorrect
Y restoration can leave the result and memory unchanged, so capture
flags and registers at the next JSR as well as each RTS. An edit can
save cycles while giving all its bytes back as branch padding.

## Separate the entry edge from the repeated edge

[R299](LOOP_CARRY_R299.md) proves register equality from the last store
on each incoming path. After a call the next store establishes a fresh
fact regardless of the callee's arithmetic. At a counter compare the
flags from a reload can be dead even when the accumulator is live.
Check NZ demand with all proposed deletions visible simultaneously.
A private stack reservation may kill A before the first iteration.
Move its load just before the label so every backedge skips it, including
when the entry path cannot prove the same byte. Extra body or exit
predecessors independently prevent using X there. A removed LDX must
still have its flags killed on every path. Rebuild both layouts and price
taken branches from the PC after the operand.

The word trial also showed why checking the full memory trace matters.
The current word checker detects even a redundant read missing from
private RAM. Model the precise omitted event in a future differential
check and continue comparing all other memory operations.

## Reuse argument registers only after meeting every call edge

[R298](STACK_ENTRY_R298.md) uses the typed frame to locate a formal and
the native packet to establish the incoming CPU state. A private stack
helper can retain its explicit convention and physical parameter bytes
while consuming a register. A source convention alone proves nothing
about which register survives the call setup. Require a real caller and
exclude escaped labels, alternate entries, external roots and memory
observers. An intervening compare can invalidate N/Z without changing A.
Check SP and FP at both ends and replay placement after shortening.

Search beyond overflow guard labels. Earlier stack reservation can erase
all of them. The branch case had no guard left and accounted for 48,400
of the 49,942 cycles saved in the paired domain. Separate a register
known on the first loop entry from one known only on the backedge. The
stack reservation itself clobbers A in the branch loop.

## Runtime code can occupy unreachable call padding

[R297](DISPLAY_SLOTS_R297.md) uses one gap for data and another for
returning routines. Split the surrounding code markers at both edges
so the new data keeps its owner and its exact byte count. Recheck
the entire indexed read window, including changed address operands.
Color and screen stores can come from X after display compaction.
Limit that recognition to the final address check. When moving a
GETIN call, check both concrete return words at each input including
the last suspended call. A replay that stops before checking the
last input misses a live return address.

## A call can preserve staged arguments

[R296](DISPLAY_CALLS_R296.md) checks scratch, source and formal
bytes independently. A leaf that preserves scratch can still leave
the wrong A/N/Z for a removed reload. Verify the last surviving load,
every intervening store and the real CPU at the join. Moving a formal
store before a loop also requires checking nested helpers and the
loop's own argument reads. Use varied inputs when mutating operands.
Two different argument bytes can both be zero on an empty board.

## A loop can narrow its own state

[R295](MASK_SHIFT_R295.md) exposes a smaller range after one
iteration. Prove the bound for every possible input and verify the
actual initialization through the loop entry. Reject external jumps
past the initializer. Check the flags and removed high-byte writes
at each shift, and charge for the extra seed jump once per loop.

## Forwarding across a private stack call

[R294](NESTED_FORWARD_R294.md) checks the physical word over all
frame lifetimes. A callee's parameter can remain usable after return
when no other instruction can write it and no alternate path can
bypass its definition. Check the caller's local separately for aliasing
and observers. Validate its old concrete value and new untouched
bytes on every call. Record touched bytes, high-water mark and
reserved capacity separately.

## Placing code after a branch changes width

[R293](DISPLAY_LAYOUT_R293.md) tracks the original source row of each
branch when whole routines move. Compare the page of the PC **after**
the operand with the page of the target. A branch ending at a fill
boundary stays put while a target starting there moves. Repeat the
checks after conditional alignment. Count padding in resident bytes
even when a section map assigns it to the preceding frame.

## Moving private stores to a loop exit

[R292](ROTATE_PUBLICATION_R292.md) uses the low pointer byte as a
loop-carried value. Track writes to both pointer bytes independently
and price a reload of the surviving index after Y addresses memory.
Preserve the inlined formal at each call boundary. Verify all deferred
bytes and CPU flags at the single exit. An entry branch outside the
rewritten region can change its encoded target. Check that operand
for observers too. Charge code inside alignment padding to instruction
size even when loaded size stays constant.

## Relocating code near address-taken records

[R291](INDIRECT_DISPLAY_R291.md) proves a counter bound from mutation
and alias rules. Include temporary writes and callbacks in the proof.
A loop bound on one reader cannot protect the pointer stored next to
the record. Check every writer, address escape and indirect reader.
Recheck native read ranges and branch pages after choosing the layout.
Exercise complete render calls as well as board drawing. The latter
misses every shared display path. Charge a shared jump once in elapsed
target cycles and validate each relocated JSR against its own PC.

## Using a proven gap for a second loop

[R290](GAP_CLEAR_R290.md) reuses the unused end of an earlier placement.
Keep the original proof alive and validate the exact remaining fill,
the separate redirect site, all old labels and the final section map.
A JMP can replace a three-byte store without moving the caller's JSR
or its return bytes. Include the redirect in the cycle budget.
When reusing a differential checker after a transformation lands on
both sides, carry its source checkpoints onto the common path too.

In the two game fixtures a legal count of seven can already alias
the count itself when the O-history offset uses decimal ADC. Keep
the binary occupancy proof tied to the D-clear ABI. A passing board
grid supplies regression evidence only. Require a compiler proof
before narrowing any unchecked index.

## Spending fewer bytes on a faster clear loop

[R289](DISPLAY_COMPACTION_R289.md) prices the whole image against
the already compacted previous layout. Sharing a prefix can free
enough space to duplicate a hot loop. Try smaller factors when a
larger one introduces a branch page penalty. Keep the original
iteration order, including the overlapping writes at the bottom
of the screen. An X restore can move past a store only when the
following instruction kills the affected flags and accumulator.
Check both arms separately and compare the caller's register state
at every real call and return.

## Sharing the ends of display runs

[R288](DISPLAY_RUNS_R288.md) compares actual emitted instructions.
Match the incoming X value, preserve the original X in each arm and
join on a load that replaces A/N/Z. Charge both the jump to the join
and the destination exit against the less profitable incoming path.
A source literal can already have fewer loads than stores. Count
physical loads when pricing candidates. Even an improved whole-game
cycle total can hide a new page crossing on an independent loop.
Check every branch against the post-operand PC. Give VICE plans unique
manifest paths when running short cases back to back.

## Carrying proof across layout passes

[R287](ROTATED_LOOP_R287.md) builds a binary loop only from a successful
private recurrence rewrite. Capture the original instructions, replacement
and all label fragments in storage that outlives the inlined image. A
direct pass test can keep borrowed slices alive accidentally. Run the full
pipeline after intervening passes free their input. Recheck the original
body, all labels and the final program extent before committing a plan.

Keep a mode test on entry and move the repeated counter check to the
latch. Prove that no operation in the specialized path can change D and
that the next index is nonzero. For masked writes, compare the effects
per pixel and measure both arms. A fixed cycles-per-board claim can hide
the different costs of empty and filled pixels.

## Keeping an index through a control-flow join

[R286](STRIDE_INDEX_R286.md) ties the register choice for the stride
load to a later reload of an equal capture. Match the last two physical
stores of A, protect the captured byte from aliasing writes and check
all incoming edges by PC. If a helper may clobber Y, place the reload
on its return path. Check the exact instruction killing N/Z after the
join. Compare register state at real calls and compare operand traces
even if the final frame bytes agree.

## Packing private storage into an initializer

Protect each changed instruction operand as well as the source and
destination bytes. Moving a whole section can change early operands
inside the reach of a record pointer. In [R285](STARTUP_PLACEMENT_R285.md)
only the last four call words qualify. Check copy loop entry and
backedge independently. To test that a copy bound matters, put a
relocatable operand inside its full indexed range and beyond the actual
copy length. An unrelated long copy may still permit a safe suffix.
Keep section markers balanced across both parts of the entry function
and compare the assembled map against the original section extents.

## Preserving A across a two-way predicate

When A holds the low byte of a word, move a short ordinary byte copy to
Y if both successors overwrite Y before using it. Check the addressing
mode of every replacement, physical destinations of intervening writes,
all entry edges and the flags of the skipped reload. The [R284 replay](SELECTOR_REGISTER_R284.md)
compares both conditional paths up to the first shared register state.
Preserve inlined argument checks inside the window even when physical
registers differ. Record unreachable padding separately from size gains.

## Reusing a mode check's carry

A test for binary arithmetic can double as a carry definition. For the
[R283 guard](CARRY_GUARD_R283.md), $99 plus one needs proven clear carry.
The binary result provides clear carry to the update. The decimal call
needs the old A and status restored. Compare every exit separately.
A different seed carry is safe only until a proven overwrite with no
intervening reader. Check taken branch pages from the instruction after
each branch and keep actual call PCs stable.

## Forwarding loop captures at an inlined call

A store and reload of the same private byte may leave the same A but
different N/Z. In the [R282 recurrence](CAPTURE_FORWARDING_R282.md),
the inlined guard's immediate load kills both flags before their first
use. Require that real definition and check for intervening observer
notes, labels and instructions. The call before inlining has a different
entry contract. Retain both stores and the later load used by a separate
predicate. Compare exact registers and status after the common load.

## Preserving low results across word updates

LDX preserves carry and INX wraps. A binary byte stride can therefore
propagate carry into X while leaving the low result in A. Keep both
stores. Prove N/Z dead as well as C/V at the real continuation, including
source observers. A caller that branches on the returned low byte would
otherwise see flags from the high byte. The Peddle comparison tracks the
four flags separately until the actual instruction that overwrites each.
See [R281](BINARY_STRIDE_R281.md).

## Moving private tables into padding

A 6502 load such as `table-1,y` pays the page penalty from the encoded
base. Even a table that begins at a page boundary can cost an extra cycle
for every valid index. Solve the actual index range at the instruction.
Verify that each element belongs to that object and check the biased base
against the highest reachable index. Independently exclude unrelated
indexed operations over their full possible span, including accesses into
previously unused bytes. In the section map the next label closes the
preceding extent, so leave residual fill **before** the relocated section.
See [R280](CONSTANT_PLACEMENT_R280.md) for a measured counterexample.

Typed current-module `load()` and `acquire()` share AST variants with dependency
operations. The early payload scan must recognize those variants when
`from_binding` is set and the target id matches the current module. The
disk-backed path can mask a missing embedded-payload scan because it requests
the same payload labels. Keep an embedded-only typed example in assembler and
host-emulator coverage.

## Posting examples

- Keep the row in `screen.putAt` a compile-time value. The 64tass backend
  emits row-specific screen and color RAM base addresses and can index the
  column at runtime. The posting demo draws both rows in one range loop.
- Render the posting image directly from `examples/zeropage_demo.zp64`.
  The source was assembled and checked in a host 6502 emulator against the
  full screen RAM contents, frame colors, and VIC-II border register.
- In inline assembly, a byte field of a by-value struct parameter can be
  referenced through its flattened path. `@actor_pos_x` reads `actor.pos.x`
  when `Actor.pos` is a nested `Position` and `Position.x` is a `u8`.
- For a materialized REU range, `local.get(0)` selects the record at the
  range's far start index. Flush with that same start before resetting the
  scratch arena. The posting example checks the edited record and both
  neighbors directly in emulated REU, along with the reset cursor and the
  console output from a separate far read.
- The physical zero-page control demo saves and restores its reserved `$20`
  byte explicitly. The compiler's normal-exit wrapper restores its own
  claims. Verify the distinction by preloading the full candidate range with
  nonzero values, running from `zeropage_entry`, and checking every byte on
  return. The example does this for `.off`, `.scratch`, and `.scalars`.

## ZeroPage Sheet

- The evaluator stays below BASIC ROM and executes cold overlays under it.
  The BASIC ROM bridge restores `$01`, the BASIC error vector and zero-page
  work area on successful and failed calls. Assert raw screen bytes when
  verifying errors in a selected cell. The VICE text decoder obscures
  reverse-video letters.
- A nested function call can reuse the compiler's call argument scratch.
  Stage the ROM comparison result in a local before passing it alongside
  the comparison operator. VICE should check both branches with floats.

- Screen-code character literals and PETSCII keyboard/KERNAL bytes are
  different. A ZeroPage `'A'` emits $01; GETIN returns $41 or $c1. Use the
  correct encoding at the boundary, and give host fixtures production byte
  values. See [the spreadsheet notes](SPREADSHEET.md).
- Keep hot app code in normal RAM and cold work behind one execution window.
  Large REU data structures pay off when a view fetches small batches or
  records, and a cached value avoids recomputing a transitive dependency.
- The ReadyOS D81 releases can be nearly full. Package the documented boot
  order and the advertised apps, leaving room for the largest workbook. For
  VICE with a mounted disk, use `disk:entry` autostart so PRG autostart does
  not substitute a temporary disk and fail to find the program.

## Optimization Measurements And Export Roots

VICE launch diagnosis: use the established isolated harness bridge from the
sibling compiler projects. The default test scripts prepare it through
`scripts/prepare_vice_harness.py`, pinned and checksum-verified under `build/`.
The unpatched bridge can fail TCP-listener enumeration on macOS and report
`binary monitor not reachable` even though the emulator is running. Check
the working project's connection path before diagnosing a broken VICE install.
Border-only plans must observe the expected register value with bounded
retries; an injected SPACE and a one-second delay can run before autostart.

Optimization is the current priority; use `OPTIMIZATION_ROADMAP.md` for research
and sequencing. Keep one transformation per measured round, with unchanged
source/import hashes and immutable before/after data under `optimization/`.
Generated-artifact scans can include stale PRGs from earlier names/runs; use
the fresh host-metrics corpus for aggregate claims and list missing/new rows.

Peddle's `executeInstruction()` does not advance `clock`; its integration host
must do that per microcycle. The ZeroPage shim now steps through `execute()` and
advances the clock, with indexed and branch page-crossing tests. Counters exclude
intercepted KERNAL/test calls and are not VIC/CIA/REU/ROM timing.

For DCE, DLL `.exports` are external roots even when no resident application
calls them. Sidecar ordinals/signatures, relocations, state, bank policy, fixed
placements, startup routines, and opaque assembly boundaries constrain pruning.
Unify the emitter/map reachability walkers before relying on them for broad
pruning: the emitter's current walker misses nested call arguments and several
statement families. Record root reasons and traverse all AST variants explicitly.

Bounded source replay has to use the emitter's storage and calling widths.
ZeroPage currently admits a Boolean initialized from 256 and stores its low
byte, zero. A source interpreter that treats 256 as true can specialize the
wrong pointer. Apply byte width to declared returns before inferring the
caller's local type. Reject cross-domain conversions and incompatible pointer
shapes unless the replay explicitly models their lowering. Check both the
current and older consumers of a shared proof against executable regressions.

An adjacent indexed store can retire the previous address setup's scratch
only when the intervening instructions and the next setup read no affected
scratch or registers before redefining them. Prove physical disjointness
after zero-page allocation, including partially overlapping aliases, and
keep the full overwrite as the proof for the first store. When switching to
hardware Y indexing, prove that the NMOS wrong-page dummy read stays in
ordinary RAM as well as proving the final address. Test the exact emitted
bus accesses at carry boundaries.

Full-page loop selection can keep X as the actual index high byte and Y
as the low byte. That makes wrap the only point needing a high-byte update.
Bind the entry and trip count to the emitted initializer, comparison and
backedge. An aggregate span across repeated accesses proves range and
storage, but cannot alone identify a loop's entry. Preserve the final
pending stack byte with one balanced PHA/PLA. Protect relative branches
across each splice, even if the sum of code sizes decreases. When index
scratch already lives in zero page, its two bytes can serve as a pointer
until the exit restores the captured index.

An unsigned half-open interval with aligned endpoints depends only on
the high byte. When folding its materialized Boolean into a literal
selector, preserve the carry of the final CMP #0 separately from the
carry used to branch. Keep movable-label and raw image observation checks.
The ordinary placement scan deliberately declines unknown indexed spans.
Reuse closed source replay when it can prove the actual accessed RAM
domain for the whole program.

A full indexed store can close an earlier read's scratch lifetime.
Preserve the loaded A/N/Z and the gap's exact byte operand. CLC or SEC
must dominate any arithmetic that reads carry. Bitwise operators can
leave the changed C/V live until the store setup overwrites them, since
the gap does not read those flags. A whole-loop variant that keeps the
index in registers also has to prove the direct byte operand disjoint
from the source counter, whose resident bytes no longer change on each
iteration.

Full-page loop analysis must recognize the unit increments produced by
earlier passes. For an INC backedge, final V comes from the preceding
destination-high ADC, whose operands and sum stay positive in the proved
RAM span. The final loop compare still sets C/Z. Preserve the internal
increment label and reject outside references before moving it. Record
PRG growth separately when recognizing the shorter original backedge
makes a large timing win cost a few bytes.

For simple instruction selection, use typed operand identity before serializing
assembly. Literal RHS add/sub and literal LHS add can avoid global scratch while
preserving operand effects; constant-left subtraction cannot be commuted. Word
carry/borrow must survive low/high transfer instructions. Reuse source-label
counters only for source control flow; this immediate pass needs no labels.

This file captures durable guidance for future agents. `SESSION_NOTES.md` is the timeline; this file is the compass.

## Keep Contracts Separate From History

Public reference pages should answer what works, how to use it, and where its boundaries are. Do not turn them into chronological lists of every demo or milestone. Keep proof in tests and examples, architecture and future direction in the spec, and implementation history in `AgentWorking/`.

Dependency docs must distinguish packages, external tools, and vendored source. In particular, the vendored Zig parser is a reference copy rather than a linked dependency, while Peddle is compiled only into host tests.

## Loop And ALU Optimization Guidance

Oscar64's `InterCode.cpp` loop prefix/dependency analysis is a useful model:
move loop work only after proving source and scratch stability across every
write and callee. A positive bound alone does not make a conditional read
unconditional. Keep target reads in place, prove first-read dominance, and
track scratch clobbers through callees. Unknown/recursive calls and asm remain
barriers. Preserve label namespaces with explicit metadata rather than guessing
loops from label spelling alone.

Canonical frame offsets prove aliases within a section. Separate sections are
disjoint only within one monotonic origin domain. New origins/logical mappings
can overlap physical storage and must revoke that cross-section proof. Numeric
rodata may be RAM, but an indexed RAM base is insufficient near IO/wrap: bound
the full index range. DLL and software-stack loops remain separate work.

Direct ADC/SBC/AND/ORA/EOR operands are selected from typed scalar values.
Evaluate LHS effects before reading a mutable RHS. For commutative compound
assignments, preserve RHS effects before reading the destination. Low/high
word carry and decimal flags need native equivalence, not just result checks.
Byte-return ABI does not define X: A/X expression widening must explicitly
zero-extend, as ordinary byte bindings do. Never rely on a callee accidentally
leaving X zero. Preserve explicit unsupported syntax diagnostics.

Use the bounded Peddle run-to-RTS API for large paired matrices; it uses the same
microcycle stepper and excludes only the final top-level RTS. It is not suitable
for fixtures that need intercepted hooks. The normal host runner retains its
hook-aware stepping. Keep partial reports explicitly partial, and never reuse
old metrics with a new compiler hash without rerunning the measured cases.

## Bounded Ranges And Shift Selection

A loop-invariant *store* needs stronger proof than a moved pointer copy: it can
change earlier alias reads. Check every pre-capture read against the protected
byte, including the complete indexed range. Track small register upper bounds
through LDY/ASL/TAY/INY for byte/word foreach prefixes. Keep low capture stores
and complete frames so hidden read aliases remain correct; unknown writes must
reject hoisting, even if source captures are immutable. Module/stack lowering
remains separate. Pure numeric low/high extraction in .byte directives has a
known byte count; unresolved symbols or assembler vectors do not.

For shifts, preserve full A/X and carry plus the old final NZ-from-high-byte
behavior in native proofs. Right-shift by eight needs original low bit 7 as
carry even though only the high byte becomes the result. Larger right shifts
get carry from the residual high-byte LSR. Left eight must recover original
high bit 0 before discarding that byte; residual left shifts above eight get
carry from the original low byte. STX/LDX flag restoration can be intentional,
not redundant, when PLA or LDA #0 last changed NZ to describe the low byte.

Use X after spilling input A/X to count memory shifts: DEX costs fewer cycles
than absolute DEC and keeps carry intact. The final load restores result X/NZ.
Shared literal-count entries remove per-site staging; one-bit/byte extraction
forms are inlined under a 14-byte bound. Counts 14/15 on the left still use the
shared loop under that size bound, leaving a measured speed/size decision for
a later pass. Private count slots need not finish at zero. Prune only unused
nonmodule directions/count storage; retain legacy DLL sections and relocations.

## Zig Syntax First, ZeroPage Subset Second

ZeroPage should keep using Zig's own parser as the syntax front door. If source is not valid Zig syntax after ZeroPage's documented preprocessing steps, reject it before lowering. After that, ZeroPage may still reject valid Zig constructs when they are outside the supported subset or do not yet have a clear 6502/C64 lowering.

The preferred shape is "real Zig syntax, smaller semantics." Do not invent C-like shortcuts just because they are easy to parse.

Concrete example: `c64.console.print` uses Zig's formatter convention:

```zig
c64.console.print("LINE {x}\n", .{line});
c64.console.print("READY\n", .{});
```

Do not accept or add new examples using variadic-looking calls such as:

```zig
c64.console.print("LINE {x}\n", line);
```

That call shape is not Zig-ish, even though it would be easy for a tiny compiler.

## C64 APIs Should Reveal Machine Constraints

The `c64` module is not a generic host abstraction. It is a C64-facing library with APIs that should make the machine model visible without making normal code needlessly awkward.

Rules of thumb:

- Ordinary value arguments should accept the currently supported expression grammar, including nested function calls when codegen can preserve values safely.
- Arguments that are really compile-time placement, fixed screen addresses, or 6502 addressing-mode choices may stay narrower. Keep those restrictions explicit and tested.
- If a helper exists mostly for observability, such as `screen.hexAt`, favor predictable lowering and test clarity over pretending it is a general UI library.
- Keep unsupported-but-valid Zig forms rejected with direct diagnostics instead of guessing.

Current examples of this balance:

- `c64.vic.border = expr`, `c64.screen.putAt(x, y, expr)`, `c64.screen.hexAt(x, y, expr)`, `c64.console.print("{x}", .{expr})`, and `c64.time.sleepTicks(expr)` accept value expressions.
- `c64.screen.putsAt(x, y, "TEXT")` keeps the text as a compile-time literal because it lowers directly to fixed screen/color writes.
- Coordinate forms remain intentionally limited where they map to direct or indexed C64 screen addressing.

## Inline Assembly Is An Intentional Exception

Inline assembly is the clearest place where ZeroPage straddles two languages. The user-facing form is Zig-like:

```zig
asm {
    lda #$00
    sta $d020
}
```

The block body is not Zig syntax. ZeroPage extracts asm blocks in a preparser, replaces them with placeholder calls for Zig parser validation, then lowers the original block with 6502/6510-specific validation.

This exception is acceptable because it is named, scoped, documented, and tested. Future exceptions should meet the same bar:

- The syntax boundary is obvious to the programmer.
- The parser/lowering behavior is documented.
- Invalid forms fail clearly.
- Host/unit tests cover both accepted behavior and rejected unsafe cases.

## ABI Simplicity Is A Constraint, Not A Style Preference

ZeroPage currently uses static locals/params, scalar returns in `A`, and compiler-owned scratch slots. This makes generated PRGs simple and inspectable, but it means features such as nested calls need deliberate codegen support.

When broadening expression support, check whether evaluation order can clobber:

- callee static parameter slots,
- `A`, `X`, `Y`,
- zero-page pointers,
- helper scratch bytes,
- C64 memory-mapped registers.

The nested-call fix uses depth-indexed `zeropage_call_arg_N` scratch bytes before copying into callee param slots. Keep that pattern in mind before accepting richer expression forms in more C64 APIs.

## Ownership Metadata Comes Before Physical Colocation

Section ownership markers are the first REU/module roadmap slice. They make ownership visible in generated assembly without moving bytes: function code, function static frames, compiler scratch, runtime data, and module rodata are wrapped in comment-only `zeropage_section_begin` / `zeropage_section_end` markers.

Keep this distinction clear:

- marker ownership is observable metadata for tests and future map output;
- params, locals, returns, hidden payloads, and scratch still have static lifetime under `c64_static`;
- comments must not change PRG bytes, so representative PRG hashes should stay identical;
- physical colocation is the next slice and should build on the marker coverage rather than mixing both changes together.

Use `zig build section-marker-test` for the durable marker proof. It checks marker presence, strips only those comments, reassembles with 64tass, and compares PRG bytes. VICE cannot observe comments directly, so pair this with `zig build vice-test` at major phases to prove the full generated programs still run through the headless VICE UI automation harness.

## Function Static Frames Are Colocated, Not Stack Frames

The second memory-roadmap slice moves function-owned static frame storage to live immediately after each function's emitted code. This is physical placement only. Params, locals, mutable string buffers, fixed local arrays, hidden loop/payload slots, and storage-backed return records still have static lifetime and are still non-reentrant.

Keep this distinction clear:

- scalar returns stay in `A` or `A`/`X`; do not invent static return slots just to satisfy section shape;
- compiler scratch, call-arg temps, runtime data, module strings, and module arrays remain global tail storage;
- PRG bytes and symbol addresses are expected to change after colocation, so compare against a saved baseline and document the movement instead of treating byte differences as regressions;
- this is still not the software stack ABI, heap model, REU far storage, or dynamic module loader.

## Section Maps Are Observability, Not Linker Policy

`.zpmap.json` is emitted from assembly section comments plus 64tass labels after the PRG assembles. It is a concrete address map for tooling and future memory validation, but it does not drive layout yet.

Keep this distinction clear:

- map sections should mirror real emitted labels and addresses, including function-colocated static frames;
- unsectioned helper routines can sit between sections, so map range ends must use the first label after a section end marker, not merely the next section start;
- empty sections are allowed and should use `null` start/end with size `0`;
- adding or changing map output must not change PRG bytes.

## Source Module RoData Uses Real Owners

Module-scope string constants and fixed array constants now carry source-module ownership in the AST. Imported constants use the import alias as their owner, while main-source constants use `main`.

Keep this distinction clear:

- labels stay prefixed exactly as before, such as `zeropage_str_assets_title`, so existing references remain stable;
- rodata is physically grouped by source owner, which is intentional preparation for future module images;
- this is still static linking, not `.zpmod`, relocation, REU caching, or dynamic module loading;
- PRG size should not grow just because ownership becomes more precise, even when label addresses move.

## Local Const Is Not Comptime

ZeroPage local `const` should feel like Zig source syntax, but under the current ABI it is immutable scalar storage in the same static-slot model as `var`. It is not a promise of full Zig comptime evaluation, value propagation, or address-free constants.

Consequences:

- Enforce immutability at ZeroPage lowering/codegen boundaries (`=`, `+=`, `-=`), even though the backing slot is ordinary memory.
- Keep top-level scalar constants and local string/struct constants rejected until the compiler has a real semantic model for them.
- Keep inline asm conservative: `@name` operands should refer to mutable byte locals or params until the asm layer can distinguish read-only operands from write targets.

## Layout Comptime Is ABI Introspection

ZeroPage `@sizeOf`, `@alignOf`, and `@offsetOf` are host-known layout facts over the current static 6502 ABI, not general comptime execution. They should disappear into immediate scalar values and must not become a back door for arbitrary constant evaluation.

Keep the boundary crisp:

- `@sizeOf(T)` returns flattened storage bytes for supported ZeroPage types.
- `@offsetOf(T, "field.path")` follows flattened struct field paths and reports byte offsets from the aggregate anchor.
- `@alignOf(T)` is currently `1` because the ABI is byte-aligned.
- Array lengths can use literal/layout arithmetic, but runtime values, local constants, type reflection, `@TypeOf`, and `comptime {}` stay rejected until a real semantic/comptime model exists.

## Scalar If Expressions Need Explicit Branch Rules

Expression-valued `if` is Zig-shaped and useful immediately after local `const`/inference, but ZeroPage does not yet have Zig's peer type resolution or comptime model. Keep v1 scalar-only and make branch compatibility explicit:

- A bool condition is required, just like statement `if`/`while`.
- Matching bool or matching signed branch types are accepted.
- Unsigned byte/word scalar branches may widen to a word result, with `usize` preserved when either branch is `usize`.
- Mixed signed/unsigned, strings, structs, and payload-capture forms stay rejected until there is a richer semantic layer.

This avoids silently inventing type coercions that would later fight real Zig behavior.

## Block Expressions Are Still Static-Slot Code

ZeroPage scalar block expressions make source look much more like ordinary Zig, but they are not a full lexical-scope model yet. A block-local `var` or `const` is still emitted as a function-static slot under the current ABI.

Consequences:

- Use block expressions for scalar control flow and result selection, not for hiding storage lifetime or enabling shadowing.
- Require explicit `break :label scalar_expr` results so codegen can route all result paths through internal labels.
- Keep string/struct results, payload captures, standalone block scopes, and mixed signedness rejected until a semantic layer can model them deliberately.
- Treat `_ = scalar_expr;` as scalar side-effect evaluation only; pointer, tuple, and string discards stay out of scope.

## Signed Arithmetic Needs Explicit Semantics

Do not treat `i8`/`i16` arithmetic as "just the same bytes" when adding operators whose meaning depends on signed interpretation. Equality and storage can preserve byte patterns, but ordered comparison and multiplication need deliberate signed lowering and tests.

For multiplication v1, ZeroPage supports unsigned `u8`/`u16`/`usize` `*` and `*=` with low-byte/low-word wrap behavior, and rejects signed operands. Future signed arithmetic should define result width, overflow behavior, and 6502 lowering explicitly before enabling `i8`/`i16` operators.

Unsigned bitwise and shift operators are highly useful for C64 code because registers, screen/PETSCII bytes, packed flags, and address math all want masks. They still need explicit type boundaries. ZeroPage supports `u8`/`u16`/`usize` `&`, `|`, `^`, `~`, `<<`, and `>>`, but keeps signed `i8`/`i16` operands rejected until signed integer semantics, casts, and intent are modeled deliberately. Do not enable signed bitwise or shifts just because the same bytes could be manipulated on the 6502.

## Codegen Labels Have Two Audiences

Generated assembly labels are both machine plumbing and human/debug/test anchors. Structural labels that describe source statements, such as `while_N` and `if_N`, should have their own stable counter when tests or debugging workflows rely on their shape.

Internal helper labels introduced by expression lowering, comparison branches, bool materialization, string loops, or other scratch code should use a separate internal counter. This keeps adding one internal branch from renumbering unrelated statement labels.

When unit tests fail on label numbers after a codegen feature, first distinguish "assembly anchor changed" from "behavior changed." If the behavior is fine, preserve the stable structural anchors and move the new helper labels to an internal namespace/counter.

## Language Tests Should Not Depend On The C64 Library

Fast emulator tests now have two jobs, and keeping them separate matters:

- `tests/fixtures/emu/lang/` tests the ZeroPage language subset with only `@import("test6502")`.
- `tests/fixtures/emu/smoke/` and `examples/small/` test C64-facing behavior such as screen RAM, KERNAL calls, VIC/CIA hooks, and convenience libraries.

When adding a language feature, first write a pure `test6502` fixture that asserts values directly. Then add C64 smoke coverage only if the feature changes an IO-facing contract. This keeps the fast suite about compiler semantics instead of accidentally proving that a demo happened to draw the right text.

For low-level compiler contracts such as inline asm preservation, it is acceptable for `test6502` to grow small host-only control hooks. `primeRegs` is the model: it makes the precondition explicit, has no production meaning, and exists so tests can prove the compiler restored `A`/`X`/`Y`/`P` rather than guessing from startup state.

## C64 Keyboard Input Has Two Layers

Buffered PETSCII input and physical keyboard-matrix state are different APIs. `c64.keyboard.readPetscii()` and `waitPetscii()` are KERNAL `GETIN` helpers: they return PETSCII/control bytes from the input buffer, with `0` as no key. They are right for menus, prompts, and simple command input.

Do not describe this as full key-up/key-down matrix scanning. A future held-key or game-control API should read the keyboard matrix or joystick state explicitly and document repeat/debounce behavior separately.

## Arrays Are Fixed Storage First

ZeroPage fixed arrays should look like Zig source where that is useful, but v1 is deliberately storage-oriented. They are C64 lookup tables and small mutable buffers over the existing static-slot ABI, not slices, pointers, stack lifetimes, or full by-value Zig arrays.

Consequences:

- Keep array params, returns, assignment copies, address-of, slices, sentinel arrays, nested arrays, and non-scalar element arrays rejected until the ABI and semantic layer can model them deliberately.
- Use module-scope `const` arrays for lookup tables and local arrays for function-static mutable buffers.
- Keep each fixed array within 255 bytes while runtime indexing lowers through simple 6502 `,Y` addressing.
- Literal indexes should be bounds-checked at compile time; runtime indexes are unchecked until ZeroPage has a runtime-safety story.

## Pointers Are Explicit Storage Addresses

ZeroPage pointers are a narrow bridge to fixed storage and C64 memory-mapped IO. They are word-sized addresses over the static-slot ABI, not a full Zig pointer/slice/lifetime model.

Consequences:

- Keep pointer targets deliberate: scalar and `enum(u8)` pointers cover direct machine addresses; nonvolatile `*Struct` covers mutable flattened struct storage and in-place helpers. Whole arrays, strings, pointer-to-pointer, volatile struct pointers, and many-item struct pointers remain out of scope until their semantics are explicitly designed.
- Keep address-of narrow and obvious. `&local_scalar`, `&array[literal]`, `&local_struct`, and `&local_struct.nested` are stable fixed-storage addresses; `&const`, runtime-index address-of, and temporary address-of should remain rejected.
- `@ptrFromInt` should require an explicit pointer destination type and should stay scalar/enum-only for now so MMIO intent is visible in source. Inferred integer-to-pointer casts and raw integer-to-struct pointers are too easy to misread.
- `*volatile T` means each source dereference emits a real load/store. It is useful for VIC/CIA/KERNAL-facing MMIO, but it is not a substitute for a richer memory model, alias analysis, or runtime safety.
- `[*]T` and `[*]volatile T` are unchecked fixed-address indexing tools. They are for C64 screen/color/MMIO tables and explicit pointer-backed buffers, not slices, array decay, provenance, or lifetime semantics.
- `*Struct` uses Zig-style auto-deref field access over flattened byte offsets. It enables in-place helpers like `applyMove(game: *Game)`, but it does not imply struct-valued field copies, explicit `ptr.*.field` syntax, pointer arithmetic, or full lifetime/provenance semantics.
- Prefer `@intFromPtr` for observability and tests. Do not add pointer comparison or arithmetic until there is a deliberate semantic model beyond indexed fixed-address access.
- Be careful choosing MMIO readback proofs. Host hooks may model simple register reads as RAM-like for test convenience, while real C64/VICE register read semantics can differ by chip/register. For VICE-visible examples, prove volatile reads through known readable memory such as screen RAM unless the specific hardware register's read behavior is part of the contract being tested.
- In-place source shape and smaller output are related but not identical. Pointer-to-struct field lowering can be more verbose than copy-compacted value flow until the backend learns to cache/materialize pointer field addresses more efficiently.

## `@as` Is Type-Shaping, Not Reinterpretation

ZeroPage should accept `@as` where it makes already-supported Zig-shaped source clearer, especially because Zig's behavior tests use it constantly to pin widths. It should not become a back door to casts the compiler has not modeled.

Consequences:

- Allow fitting numeric literals, unsigned widening, matching enum values, bool no-op annotations, and exact same-type pointer annotations.
- Keep runtime narrowing, signed reinterpretation, bool/integer conversion, raw integer-to-enum conversion, enum-to-integer conversion, pointer child/volatile conversion, aggregate casts, slices, strings, and other cast builtins rejected until each has a deliberate semantic model.
- Treat exact pointer `@as` as documentation for an existing pointer type. Pointer provenance, array decay, pointer casts, and lifetime semantics are still out of scope.
- Prefer diagnostics that say "unsupported @as cast" for cast boundary failures; reusing arithmetic or pointer helper errors hides the actual source construct the user wrote.

## For Loops Follow The Storage Model

ZeroPage `for` should feel Zig-shaped where arrays and small count ranges are already supported, but it is still built over static slots. The v1 model is fixed-array and `0..N` iteration, not slices, pointers, iterator protocols, expression-valued `for`, or full lexical scoping.

Consequences:

- Treat payload captures as read-only scalar copies. Mutating the source array should go through `array[index]`, not a pointer payload.
- Keep `for ... else`, pointer captures, labels, string iteration, and general zip iteration rejected until their semantics are deliberately modeled.
- Avoid reusing payload/index names in the same function until ZeroPage has a true lexical-scope model or unique scoped storage mapping.
- Keep `for_N` labels structural and separate from internal scratch labels, like `while_N` and `if_N`.

## Switch Is Scalar Dispatch, Not Full Zig Switching

ZeroPage `switch` should be useful for byte tables, PETSCII commands, state machines, and small word dispatch, but v1 is deliberately scalar. It evaluates the operand once into compiler-owned static scratch storage and compares constant prongs in source order.

Consequences:

- Keep selectors compile-time and scalar: literals, chars, bools, C64 key/PETSCII constants, lists, and unsigned ranges.
- Require `else` for integer switches until a richer exhaustiveness model exists; bool may cover both values directly.
- Reject pointer captures, payload mutation, type/error switches, switch loops, labeled switch control, signed ranges, non-scalar results, and peer-type cleverness until those semantics are explicitly designed. Optional and tagged-union switches are now narrow special cases with explicit payload-copy rules, not a general Zig switch model.
- Keep switch comparison/helper labels internal so adding switch lowering does not perturb structural `if_N`, `while_N`, or `for_N` anchors.

## Composites Are Flattened Storage

ZeroPage structs and enums should unlock useful Zig-shaped state models, but the ABI is still static storage. `enum(u8)` is a named byte tag type, and supported structs flatten their scalar, enum, fixed-array, and nested-struct fields into labels such as `main_game_board_cells`.

Consequences:

- Treat enum tags as typed bytes. Qualified tags and context-typed `.tag` literals are fine, but raw integer assignment, mixed enum comparison, casts, payloads, methods, and reflection stay rejected.
- Treat struct variables as storage aggregates with a narrow value surface. Field-path reads/writes are supported; exact-type struct params, returns, assignment, and const snapshots copy flattened static storage byte-for-byte; and nonvolatile `*Struct` can mutate flattened field paths in place. Arrays of structs, layout-compatible conversion between different struct names, struct-valued pointer-field copies, and full Zig value lifetime semantics are not.
- Const composite locals make all flattened fields immutable. That is source-level immutability over static slots, not a full Zig comptime constant model.
- When adding composite tests, include both direct field paths and nested indexed field paths such as `game.board.cells[i]`, because that is where parser flattening, type lookup, storage labels, and array lowering all meet.
- Include word-sized nested fields in composite tests. A field path such as `board.row.weight` still needs the normal `A`/`X` word convention; otherwise low-byte-only field loading can hide until a host-emulated `expectEqualU16` checks the actual machine result.
- Fixed arrays of structs are array-of-records storage, not parallel field arrays. `items[i].field` must lower as `base + i * @sizeOf(Item) + @offsetOf(Item, "field")`; flattening it to `items_field[i]` would silently change layout and would make later interop/layout builtins lie.
- Keep struct-array payload captures conservative until scoped aggregate payload storage is designed. `for (items, 0..) |_, i| { items[i].field ... }` is the v1 idiom; `for (items) |item|` would imply a read-only struct copy payload and a new static-slot naming story.

## Optionals Use Explicit Presence Storage

ZeroPage optionals are Zig-shaped syntax over simple storage, not the full Zig optional model. Scalar and enum optionals are `{present, payload}` records. Optional pointers use `$0000` as `null`, which is practical on C64 for ordinary user objects but must stay documented: ultra-low-level zero-page code that truly needs address `$0000` should use a non-optional pointer and a separate flag.

When adding optional payload captures, materialize the optional expression exactly once before branching. This matters for call-return optionals because checking presence and then loading payload by re-emitting the expression would call the helper twice. Use compiler-owned scratch storage and emu tests with call-return optionals to prove the capture semantics.

Payload captures are read-only copies under the current static-slot model. Reusing the same payload name multiple times in one function can collide with static labels until ZeroPage grows real lexical scopes, so fixtures should either use unique capture names or add compile-negative coverage for the boundary.

Optional switches use the same exact-once materialization rule as optional `if`: copy the optional into `zeropage_optional_tmp`, switch on presence, and only allow an `else` payload capture when a separate `null` prong handles the null case. This keeps `else => |value|` from accidentally treating `null` as a payload-bearing case.

## Tagged Unions Are Tag Plus Fixed Payload

ZeroPage `union(enum)` is a small static-storage construct, not the full Zig union/comptime/reflection model. Store byte 0 as the tag, reserve fixed payload bytes for the widest scalar/enum/pointer payload, and expose payloads only through `switch` captures.

Consequences:

- Keep union fields out of structs and arrays for v1; nested aggregate storage would need a separate layout and copy audit.
- Reject payload field access like `event.key`. A switch capture is the source contract because it proves the active tag before exposing the payload copy.
- Allow destination-typed `.{ .tag = value }` where the destination union is explicit, but do not generalize anonymous aggregate literals into full peer type resolution.
- Keep payload captures read-only and exact-copy. Mutating a captured union payload would imply references into variant storage, which this ABI deliberately does not provide.

## Unit Tests Need Runtime Pudding

Assembly-shape unit tests are useful, but any unit source snippet that embeds observable `test6502` behavior should have matching host-emulated coverage. The unit can prove labels, helper emission, or absence of bloat; the emu fixture proves the generated machine code actually does the thing.

When auditing a unit test, ask: "If this source contains a value assertion, where does emu execute that assertion?" If the answer is nowhere, add or extend a pure `lang/pass` fixture. This catches stale expectations in unit-only snippets before they fossilize as misleading documentation.

Keep parity fixtures categorized by language area once they grow beyond a focused scenario. Broad catchall files make it harder to tell whether a new compiler-unit behavior has an emu proof, and they make failures harder to bisect. Prefer `parity/scalars`, `parity/control`, `parity/calls`, `parity/arrays_for_switch`, `parity/composites`, `parity/pointers`, `parity/strings_asm`, and `parity/unit_lowering` over new `zig_behavior_recent_*` accumulators.

Keep doing the same after each language pass against Zig's own behavior tests. The valuable misses are often edge shapes rather than headline features: empty fixed arrays, zero-iteration loops, bool switches without `else`, exact-once operands, immutable element writes, and discarded expressions with side effects. Those are cheap to emulate and good at catching lowering assumptions.

## First Optimizations Need Behavioral Proof

Once optimization is enabled, PRG byte identity is no longer the contract. The contract becomes: the host and VICE behavior stays the same, existing PRGs do not grow without an explicit tradeoff, and the size report explains what changed.

Consequences:

- Take a size baseline before changing output, including sample apps and host-emulated fixtures. Keep the generated PRGs, assembly, labels, and VICE plans untracked for diagnosis.
- Add emu fixtures around any pattern the optimizer touches. Unit tests can prove a peephole or helper-pruning rule, but generated machine-code behavior still needs pudding.
- Peepholes must be local and conservative at first. Do not optimize across labels, calls, branches, stack operations, inline asm, volatile pointer accesses, or `test6502` hooks.
- Helper pruning should be driven by feature-use flags, not by hopeful assumptions about which library calls are "nearby." For example, console output should not drag in hex formatting unless a hex formatter is actually referenced.
- Aggregate copy compaction is a backend size optimization over the existing static-slot ABI. It is not hidden return-slot aliasing, not in-place mutation, and not a new struct pointer model.

## Refactors Preserve Bytes First

Before optimization work, backend refactors should treat current PRG bytes as the contract, even when the current assembly looks redundant or suboptimal. Capture a baseline manifest for generated `.prg` files, perform the smallest mechanical moves possible, and compare post-refactor hashes before committing.

Do not fix discovered codegen bugs or clean up inefficient output inside a behavior-preserving refactor. Write the finding down, keep output byte-identical, and handle the bug or optimization in a separate pass with its own tests and intentional output delta.

When splitting the 64tass backend, preserve `tass64.emitProgram(...)` as the public API. It is fine for the first split to keep behavior-bearing methods on the `Emitter` while extracting stateless type/layout helpers, binding data shapes, inline-asm helpers, and literal runtime routine text. Deeper statement/expression/storage extraction should stay mechanical and be guarded by PRG hash comparison.

For the optimization seam, add a pipeline layer before adding the optimizer: `emitUnoptimizedAssembly(...)` should produce the existing assembly, and `finalizeAssembly(...)` should remain a no-op until a dedicated optimization pass. This keeps the API shape ready for peepholes without mixing refactor risk with intentional output changes.

When moving recursive backend helpers out of `Emitter`, avoid wrapper-to-wrapper recursion through inferred error sets. Let extracted modules call their sibling extracted functions directly, and keep `Emitter` wrappers as compatibility shims for existing call sites.

The final pre-optimization refactor should leave expression lowering in place and only isolate low-risk library/runtime call-site emission. Put the optimizer behind an explicit module even while it is a no-op, then make the first real peephole pass a separate intentional output-changing commit with focused tests and PRG diff review.

## Inline Asm Should Use Stable Symbolic Operands

Do not teach users to reach for generated labels such as `zeropage_str_name` or `main_msg_data` from source. Those names are backend details. When inline asm needs compiler-managed storage, add a narrow symbolic operand surface and test the rewriting.

String interop follows that rule: `@name.data`, `#<@name.data`, `#>@name.data`, `#@const.len`, and `@buffer.len` are source contracts. Module string constants stay read-only; mutable string buffers expose raw data and length bytes because that is exactly the fixed storage model the C64 programmer is asking to touch.

## Sample Apps Can Be Larger Than Examples

Use `sampleapps/<name>/` for app-scale ZeroPage programs that are meant to be played or driven end-to-end, and keep `examples/small/` focused on compact language/runtime demonstrations. Give each sample app its own verification path so app flows can use longer VICE automation without slowing or cluttering the small-demo loop.

When a sample app has meaningful pure logic, mirror that logic in a `tests/fixtures/emu/lang/pass/integration/` fixture that imports only `test6502`. ZeroPage cannot yet share arrays of structs, slices, or multi-file app modules ergonomically enough for a single reusable game-core module, so duplicating a one-file core between the playable app and pure fixture is an acceptable v1 tradeoff when the test fixture asserts the duplicated rules exhaustively.

## Future ABI Metadata Should Be Visible Before It Is Executable

For memory-roadmap work, introduce the Zig-shaped source contract before changing generated code. `zeropage_options` now accepts stack region and frame-policy metadata, but only `.static` is executable; `.stack` and `.auto` intentionally fail until the scalar stack ABI exists. This keeps future-facing examples honest and gives diagnostics, import/module boundaries, and tests a stable place to grow.

Keep metadata parsing narrow and strict. Unknown fields, duplicate function overrides, invalid stack regions, imported-module options, and unknown function names should fail loudly rather than silently compiling under the current static ABI.

## Stack Layout Should Be Validated Before Stack Codegen

For the memory roadmap, planning and diagnostics can land before executable ABI changes. The scalar stack planner now proves effective frame policies, offset ordering, slot sizes, hidden loop/payload slots, and scratch reservations while `.stack` still fails before 64tass emission. This gives negative fixtures a real compiler path and keeps `.static` programs byte-stable until the prologue/epilogue slice intentionally changes output.

Keep planner metadata internal until there is a runtime stack implementation. Frame offsets are not C64 addresses and should not be documented as a `.zpmap.json` contract until the stack pointer, growth direction, and bridge rules exist.

## Software Stack Vocabulary Matters

When implementing stack ABI work, say "ZeroPage software stack" for compiler-managed frames in normal C64 RAM, and reserve "6502 hardware stack" for `$0100-$01ff` return addresses and KERNAL compatibility. The first executable stack slice deliberately initializes `sp`/`fp` zero-page pairs, grows upward from the configured base, and supports only leaf `export fn main`; that wording keeps future bridge, recursion, interrupt, and module ABI discussions from blending two very different stacks.

Keep stack slices behavior-first. Unit tests should prove emitted prologue/epilogue and frame-relative load/store shape, but every executable stack feature also needs host-emulated fixtures and at least one C64-visible small demo through VICE. Negative fixtures are just as important: calls, runtime helpers, bad zero-page reservations, oversized frames, and aggregate stack storage must fail before codegen can accidentally produce half-valid assembly.

## Static-To-Stack Bridges Must Preserve Returns While Releasing Frames

The first static-to-stack bridge keeps stack helpers leaf-only and lets the static caller own frame setup/release. That means scalar return registers are live exactly when the caller still needs to restore `sp = fp`; releasing the ZeroPage software stack clobbers `A`, so byte and word returns must be saved in compiler-owned scratch before the release and reloaded afterward.

Do not use the 6502 hardware stack as the easy answer here. Keeping return preservation in explicit compiler scratch matches the current static ABI, keeps KERNAL/hardware-stack assumptions narrow, and makes the memory reservation visible in section markers, docs, and tests.

## Stack-To-Static Bridges Must Save FP On The Software Stack

When stack code calls a static helper, one global `fp` scratch slot is not enough. A static callee may itself use the existing static-to-stack bridge, which rewrites `zeropage_stack_fp`; the original stack caller frame must survive that nested path. Save the caller `fp` pair at the current ZeroPage software-stack `sp`, advance `sp` by two bytes before `jsr`, then pop/restore `fp` after the static call. Scalar returns still need compiler scratch while the bridge pops/restores `fp`, because those pointer operations clobber `A`.

Keep the v1 boundary narrow: scalar params and scalar/void returns only, and no nested call expressions in bridge arguments until nested argument evaluation has a stronger temporary model.

## Stack-To-Stack Bridges Must Evaluate Before Switching FP

Direct stack-to-stack calls need a different ordering from stack-to-static calls. Evaluate bridge arguments while `zeropage_stack_fp` still points at the caller frame, store them in caller-frame compiler scratch slots planned by `frame_layout`, then save the caller `fp` pair on the ZeroPage software stack. Only after those values are secure should the bridge copy args into the callee frame through `zeropage_stack_sp`, set `fp = sp`, reserve the callee frame, and `jsr`.

As with the earlier bridges, return registers cannot be trusted across frame cleanup. Save scalar returns in `zeropage_stack_ret_lo` / `zeropage_stack_ret_hi`, release the callee frame, pop/restore the caller `fp`, then reload `A` or `A`/`X`. This keeps nested stack frames explicit and still avoids the 6502 hardware stack.

## Recursive Stack Calls Need Checked Growth

Recursive ZeroPage software-stack calls should land with overflow guards, not as an unchecked curiosity. Every stack reservation must verify the next-free `sp` against `.stack.base + .stack.size` before writing frame bytes or saved `fp` state. Use a nearby guard-local branch target followed by an absolute `jmp` to the shared trap; direct conditional branches to the trap can exceed the 6502 branch range in larger generated programs.

## Raw REU Must Be Tested Through The Real Register Path

The first REU surface should stay bulk-transfer-shaped and register-driven. `ZeroPage.reu` calls now lower through `$DF00-$DF0A` helper code, and the Peddle host runner models command execution on `$DF01` writes against a 16 MB buffer. That catches the same setup-order mistakes as real code better than a host-only shortcut API would.

VICE REU tests should use the existing full automation harness, not a one-off runner. The sibling harness already launches with `-reu -reusize 16384`; keep future REU demos on that path so host, e2e, and VICE all exercise the same generated PRG.

Do not let raw REU convenience blur the memory model. REU addresses are far storage and not ordinary near pointers; v1 intentionally accepts literal addresses only and rejects zero-length transfers until the 64K hardware special case has a designed source contract.

## Near Heap Allocation Starts Explicit And Nullable

The first near heap slice deliberately exposes only named arena heaps, `allocBytes`, `reset`, and `?[*]u8`. That keeps allocation visible in source, gives out-of-memory a normal `null` result before ZeroPage has error unions and `try`, and avoids promising typed allocation or slices before the ABI can represent them cleanly.

Metadata-only heap declarations should not perturb assembly. Emit heap state and helper code only when a heap API is referenced, and validate final PRG overlap from parsed metadata after assembly instead of relying on emitted heap labels.

Optional pointer test hooks need normalized presence values. A successful pointer like `$9000` is truthy for source `if`, but `test6502.expectSomePtr` should pass `1` for present rather than the pointer high byte; otherwise host tests can fail even when the generated optional pointer value is correct.

Under the current static ABI, repeated optional payload names in one function still collide in generated storage labels. Use distinct payload names in demos and fixtures until lexical static-slot scoping improves.

## Fixed Pools Use Explicit Free Without Ownership Checks Yet

Fixed-block near heaps are useful enough to justify explicit `free`, but the first implementation keeps validation out of runtime code. A fixed free writes the old free-list head into the freed block's first two bytes and makes that block the new head. That gives LIFO reuse with tiny helpers, but wrong-heap pointers, unaligned pointers, double frees, null frees, and non-heap pointers remain documented invalid behavior.

Keep tests honest about that boundary. Positive fixtures should prove allocation order, OOM, reset, and free/reallocate reuse. Negative coverage should reject bad metadata and source-level misuse such as `free` on an arena heap or `free` of a non-pointer. Runtime ownership checking can be a later debug-profile feature if the code-size tradeoff is worth it.

## First Far Handles Stay Opaque And Transfer-Only

The first far REU heap slice should not make REU memory feel like near RAM. `FarBytes` is useful only because it is opaque: it can be captured from `?FarBytes`, copied to or from C64 RAM, and reset through its owning heap, but it cannot be dereferenced, indexed, cast with pointer builtins, assigned to `[*]u8`, or freed through near heaps.

There is still no public `u24` or user-namable far-handle type in ZeroPage. Internally, the compiler can carry a far allocation as a plain storage record: `reu_addr_lo`, `reu_addr_mid`, `reu_addr_hi`, `len_lo`, and `len_hi`. Existing optional machinery is enough for this as long as `?FarBytes` is treated as presence byte plus that non-pointer payload, rather than trying to pretend the handle is a near pointer or a Zig integer type.

Keep the byte arena deliberately boring. Nullable `allocBytes`, explicit transfer helpers, on-demand runtime-owned cursor state, and 16 MB host/VICE coverage establish the memory tier without promising typed far pointers, slices, or direct field access too early. The next typed storage-view slice can add `get`/`set` on top of this handle discipline instead of weakening it.

## Typed Far Views Are Structured Transfers, Not Far Pointers

The first typed REU view layer should make arrays of structs convenient without weakening the far-handle boundary. `ZeroPage.reu.view(Enemy, far, count)` is a compiler-known opaque view over a `FarBytes` allocation: it carries the same internal five-byte payload plus compile-time element type/count metadata, but source still cannot name it as `FarPtr`, index it as `view[i]`, dereference it, cast it, or pass it to near APIs.

`get` and `set` are explicit record transfers. They compute a far address, stage exactly one flattened struct record through runtime-owned C64 storage, and reuse the raw REU copy helpers. That keeps the cost visible and sets up the next bulk `materialize`/`flush` slice, where hot loops can work in near RAM and copy back in larger REU-friendly chunks.

## Far View Materialization Is Explicit Heap-Backed Near RAM

Whole-view materialization should stay explicit: `FarView.materialize("main")` allocates `count * @sizeOf(T)` bytes from a named near arena heap, returns opaque `?NearView(T)`, and copies the full REU view into normal C64 RAM only after allocation succeeds. `NearView(T)` is internally just a two-byte C64 address plus compile-time struct/count metadata, not a user-namable pointer or slice.

`NearView.get` and `NearView.set` use direct C64 RAM loads/stores through pointer scratch and must not invoke REU transfers. `FarView.flush(local)` copies the whole compatible near view back to the original far base. Users own heap lifetime: materialization performs no hidden cleanup, and demos/tests should reset or otherwise manage the chosen near heap explicitly.

## Range Materialization Keeps Near RAM Pressure Honest

`FarView.materializeRange("main", start, count)` should be the default shape for working on large REU collections in small near-RAM windows. It preserves the explicit transfer cost model, but avoids allocating an entire far table when gameplay logic only needs a page-sized working set. Literal bad ranges fail at compile time; runtime out-of-bounds materialization returns `null` before near heap allocation, while runtime out-of-bounds `flushRange` is still documented invalid behavior because the API returns `void`.

Keep `NearView(T)` opaque even for ranges. Its payload remains a two-byte C64 address plus compile-time struct/count metadata; the reduced count is what lets `flushRange` copy exactly the materialized window back to `far_base + start * @sizeOf(T)`. Tests should prove both literal and runtime starts, OOM/null behavior, and high REU addresses so the range path stays a transfer API rather than a disguised far pointer.

## Module Metadata Before Module Loading

Dynamic-module work should start with validated, inspectable metadata before binary `.zpmod` loading. `zeropage_module` now proves the source contract, scalar stack-export boundary, dependency ids, section references, and empty relocation-table shape through `out.prg.zpmod.json`, while deliberately avoiding loader/runtime behavior. That keeps errors compiler-side while the ABI is still cheap to adjust.

Keep the export boundary narrow until executable module objects exist. Stack-frame scalar functions are allowed because their call lifetime is explicit; static-frame-only helpers, aggregate storage, far handles, far views, near views, and heap-owned opaque values stay rejected so a future jump-table/export ABI does not inherit hidden global-storage assumptions.

## Binary Modules Start As Format Contracts, Not Loaders

The first `.zpmod` binary writer should be treated as an observable file-format contract. It now records deterministic little-endian metadata, a simple additive checksum, exported jump-table entries, and selected code/rodata bytes, but it does not relocate, reserve a RAM window, allocate REU cache, or make exports dynamically callable.

Keep tests focused on inspectability: magic/version, counts, offsets, checksum, export order, jump-table `JMP absolute` bytes, dependency/section parity with JSON, and no sidecars for non-module programs. Loader work can then evolve from a locked binary shape instead of trying to debug format and runtime behavior at the same time.

## Relocation Discovery Should Be Explicit Compiler Metadata

Do not discover module relocations by scanning payload bytes. ZeroPage controls codegen, so the compiler can emit zero-byte labels plus `; zeropage_relocation ...` comments immediately before supported absolute operands such as module-local `JSR helper`. 64tass preserves the labels for address calculation, ignores the comments for PRG bytes, and the sidecar writer can compute `payload_offset` from labels instead of guessing from opcode patterns.

Export ordinals are now generated from `zeropage_module.exports` declaration order. Keep that order stable and visible in JSON, binary export records, and the jump table until there is a deliberate explicit-ordinal source syntax. Module-export call graphs should stay narrow: reachable helpers must be scalar stack functions, and static-frame helpers, runtime/C64 helper calls, inline asm, and opaque storage boundaries should fail before the sidecar silently omits a relocation.

`#<label` and `#>label` must be modeled as separate byte relocations, not fake `abs16` records. The loader will patch distinct operand bytes, so ZeroPage now records `lo8` and `hi8` independently with their own `payload_offset`, target, and addend. Keep address-taking inside module export call graphs deliberately narrow until loader-owned mutable state exists: immutable module rodata scalar/enum array element addresses are valid, while locals, static-frame slots, mutable string buffers, compiler/runtime scratch, heap state, and labels outside the selected payload should fail before sidecar emission.

## Loader Windows Should Be Validated Before Loading Exists

`zeropage_options.modules` now records the future C64 load window and REU module cache as source-level ABI metadata, but still emits no loader code. That is the right order: page alignment, reserved-memory overlap, stack/heap overlap, REU-heap overlap, final PRG overlap, and selected `.zpmod` payload fit are all cheap compiler-side checks and painful runtime surprises.

Keep loader records as contracts until relocation application is proven. JSON sidecars expose readable load-window/cache requirements; binary `.zpmod` files set a loader flag and append a fixed loader record before the payload. The next useful proof is an off-target relocation-application simulator that can patch a window image from sidecar records before any KERNAL disk IO, REU cache population, banking, registry, or dynamic calls land.

Relocation patching should be proven off-target before loader code exists. The non-executing simulator now builds the same jump-table-first payload image as the binary writer, applies `abs16`, `lo8`, and `hi8` records against the configured load-window base, and reports target math plus before/after operand bytes in `.zpmod.relocsim.json`. Keep this as the debug oracle when the runtime loader starts copying bytes into RAM; if simulator and loader disagree, the loader is suspect first.

## Runtime Loader Must Stay Matched To The Simulator

The first `ZeroPage.module.load("id")` implementation should use the relocation simulator as its contract, not as adjacent documentation. The runtime helper now stages the current module's jump-table-first payload through the configured REU cache, copies it into one C64 load window, and applies `abs16`, `lo8`, and `hi8` patches with the same target formula as `.zpmod.relocsim.json`.

Keep this loader intentionally single-module and current-module-only until registry state exists. It returns `false` for missing REU and `true` after copy/patch, but it does not resolve dependencies, unload, expose `isLoaded`, dispatch dynamic export calls, stream from disk, use UCI, or bank ROM out. Host tests should compare loaded window bytes against simulator-predicted patches before trusting broader VICE smoke results.

## Registry State Before Module Calls

Make the loaded window observable before generating export-call stubs. The first registry is deliberately one current-module record: a loaded byte plus a reserved refcount byte, with ids still validated at compile time rather than stored on target. `load` is idempotent once the loaded flag is set, and `isLoaded` reads that flag; unload, dependency ownership, refcount decrement, disk loading, banking, and dynamic calls remain separate future slices.

## Unload Clears Lifecycle State, Not Memory

The first `ZeroPage.module.unload("id")` should be honest about what it owns. It clears the one loaded byte and reserved refcount byte so `isLoaded` becomes false and a later `load` takes the full copy/relocation path again, but it does not erase the load window, reclaim the REU cache, snapshot mutable state, or imply dependency ownership. Tests should prove reload repairs stale or corrupted window bytes so the registry flag, not leftover memory contents, remains the callability contract.

## Dynamic Calls Must Use The Relocated Window

The first `ZeroPage.module.call` path must not accidentally call the original statically linked export label. Runtime `load` now patches the copied jump-table operands in the load window, and dynamic call sites `JSR` through that window entry only after checking the registry loaded byte. Unloaded calls return `null`, so stale bytes left behind by `unload` remain non-callable. Keep host tests proving `$c000` jump-table operands point at relocated payload addresses, not original PRG labels.

## Disk Loading Starts With Explicit Staging

The first `ZeroPage.module.loadFromDisk("id", "filename")` path uses an explicit C64 staging buffer, not direct disk-to-REU magic. The compiler emits a `.zpmod.disk.prg` whose load address is the configured `.modules.disk_staging.addr`; runtime KERNAL `LOAD` places bytes there, then the existing REU-cache-to-load-window relocation path takes over. This keeps file IO, REU transfer, and relocation patching as separate observable contracts.

Host emulation should not lag behind VICE once a loader path is meant to work. The Peddle runner now models enough KERNAL disk state for modules: `SETNAM`, `SETLFS`, successful `LOAD` from a virtual mounted file table, carry-set failure for missing files, C64 staging bytes, REU-cache bytes, and registry/load-window assertions. Keep both paths: host EMU should prove deterministic success and failure quickly, while VICE remains the proof that the same generated payload works through the real mounted-D64 harness.

Separate module-payload host tests are useful before the runtime can load arbitrary external packages, but they are transitional. The target still never consumes sidecars; the compiler may consume them to prove export ordinals, relocation records, and ABI shape, so `zeropage-emu-module` fixtures must mount separately compiled payload sources that match the sidecars supplied to the host build. This is still valuable: it proves the host app really loads disk bytes from another compiled source instead of its own embedded sidecar.

## KERNAL Disk Filenames Are C64 Bytes

`loadFromDisk("id", "enemyrt")` should let source stay readable, but the bytes handed to KERNAL `SETNAM` must match the CBM directory entry. `c1541` stores that filename as uppercase PETSCII/CBM bytes (`ENEMYRT`), so emitting lowercase ASCII made the mounted-D64 VICE proof fail with a real file-not-found path. Keep disk filename encoding explicit and tested at the assembly-byte level whenever expanding KERNAL file APIs.

## Preload Is Startup Policy, Not Autoload

`.modules.policy.current.mode = .preload` should lower to one explicit startup call to the existing disk loader before `main`, not to hidden dynamic-call autoload. `ZeroPage.module.call` must stay checked against the registry loaded byte, so host tests can still observe the unloaded path when the Peddle runner starts at `main` and VICE can prove the BASIC-entry preload path with a mounted D64.

## On-Demand Loading Belongs At Explicit Calls

`.modules.policy.current.mode = .on_demand` should be lazy only at explicit `ZeroPage.module.call("id", "export", .{...})` sites. The call site checks the current-module loaded flag, invokes the existing disk loader only when needed, rechecks the flag, and still returns `null` if loading fails. Do not hide this behind ordinary dotted-call lowering; the source should keep module-loading cost and failure visible until a real multi-module resolver exists.

## Dependency Metadata Can Precede Dependency Loading

Dependency ids are now valid, ordered, inspectable module metadata before they are executable loader inputs. Keep source-order dependency ordinals stable in JSON and binary sidecars, reject duplicates early, and continue making `load`, `loadFromDisk`, `isLoaded`, `unload`, `call`, `.preload`, and `.on_demand` require empty `.deps` until a real multi-module registry and resolver own dependency lifetimes.

## Registry Shape Before Dependency Loading

The first multi-module registry should be a validated, inspectable plan before it owns runtime rows or file IO. `.modules.registry.capacity` now commits source to enough rows for the current module plus dependencies, rejects self-dependencies, and emits JSON/binary current/dependency rows plus edges. Keep dependency loading, D64 search, refcount ownership, and dynamic dependency calls separate so tests can prove the ABI shape without pretending dependencies are executable.

## Package Filenames Before Dependency Resolution

Dependency filenames and package order should be validated and inspectable before a resolver owns loading. `.modules.disk_manifest` now records the current module filename and exactly one filename per declared dependency, emits JSON/binary plus `.zpmod.diskmanifest.json` rows in dependency ordinal order, and keeps executable APIs empty-deps-only. This gives tooling and future D64 packaging a stable contract without implying dependency REU cache slices, target registry rows, or dynamic dependency calls exist yet.

Dependency graph shape should be validated before it owns runtime behavior. `.modules.dependency_graph` now proves direct/transitive ids, deterministic row order, manifest coverage, self-dependency rejection, and cycle detection entirely in parser/sidecar/fixture coverage. That keeps future graph loaders from discovering bad package shape on a C64 target where diagnostics and rollback are expensive.

## 2026-05-17 - Dependency Rows Can Be Observable Before They Are Loadable

Target-side registry rows are useful before dependency loading exists. Row `0` remains the current module and keeps the legacy `zeropage_module_registry_loaded/refcount` labels; dependency rows follow dependency ordinals, start unloaded, and can be read by `ZeroPage.module.isLoaded("dep_id")`. Each row records planned REU cache slot math from the manifest and load-window size, but only current-module load/unload/call mutate row `0`. Keep this separation: dependency rows are observability and ABI shape before later slices give them loading, activation, call, and refcount behavior one step at a time.

## Dependency Cache Residency Is Not Callability

Manifest-driven dependency loading should stop at the REU cache boundary first. `ZeroPage.module.loadDependency("dep_id")` can prove filename lookup, KERNAL staging, loaded-length calculation, staging-to-REU copy, and dependency row loaded/refcount state without implying the dependency is relocated, resident in the C64 load window, export-resolved, or dynamically callable. Keep host and VICE tests checking both sides of that boundary: REU bytes and row flags may change, but row `0` and the shared load window remain current-module territory until a dedicated activation design lands.

## Dependency Dispatch Is Compile-Time Known, Not Reflection

The DLL path should stay small enough for 6502 realities: dependency export names, ordinals, scalar signatures, stack-frame offsets, payload length, and relocation patch bytes are compiler-side facts from sidecars. Runtime late dispatch should only check whether a registry row is loaded, activate that row from REU into the shared load window when needed, and `JSR` through `load_window + ordinal * 3`. Do not add target-side method-name lookup, signature parsing, JSON/binary metadata parsing, or reflective dispatch tables; the source-visible `ZeroPage.module.call("dep", "export", .{...})` is checked at compile time and remains nullable only because loading/activation can fail at runtime.

## Typed Module Bindings Are The Ergonomic End State

The current string-literal `ZeroPage.module.call("dep", "export", .{...})` shape is a useful bring-up surface because it makes late dispatch, sidecar validation, nullable failure, and loader cost obvious while the ABI is still moving. It should not be mistaken for the final user-facing style. The long-term goal is a typed binding such as `const EnemyAI = ZeroPage.module.import(.enemy_ai, .{ .score = fn (u8) u8 });` with calls like `EnemyAI.score(value)` lowering to the same compile-time-known row/ordinal/signature path. Module ids can become comptime identifiers/tags in source; target code still must not store or compare names. Now that dependency unload and active-window ownership have concrete semantics, typed bindings are the right next ergonomic layer as long as they do not change the underlying ABI.

## Dependency Unload Clears Callability, Not Bytes

`ZeroPage.module.unloadDependency("dep_id")` should release dependency ownership and clear `zeropage_module_registry_active_row` only on the final release when that row owns the shared load window. It must not pretend to erase the C64 load window, REU cache slot, staging buffer, or payload bytes. Tests should prove the sharp edge directly: after final release, stale bytes can remain visible, but dependency calls return `null` until `loadDependency` or `acquireDependency` restores the row state.

Typed module bindings must stay compile-time sugar, not a second module ABI. `ZeroPage.module.import(.dep_id, .{ .method = fn (T) U })` is useful because it removes stringly source calls and catches signature drift against dependency sidecars, but the generated target code should be the same row/ordinal/relocation path as `ZeroPage.module.call`. Do not let bindings introduce target-side method-name strings, signature tables, JSON parsing, or reflection; the C64 runtime should still only manage loaded rows, active-window ownership, and jump-table dispatch.

Typed dependency lifecycle methods should be boring aliases, not new state. `Binding.load()`, `Binding.acquire()`, `Binding.isLoaded()`, `Binding.release()`, and `Binding.unload()` are clearer source spelling for the same dependency ensure, explicit acquire, loaded-byte read, and release helpers. Tests should keep proving that final release clears callability while leaving stale bytes alone, and that reload restores the same row/active-window behavior as the low-level API.

Typed current-module bindings should be the same kind of boring alias over row `0`. `Binding.load()`, `Binding.loadFromDisk("file")`, `Binding.isLoaded()`, `Binding.unload()`, and typed export calls are easier to read than the stringly bring-up API, but they must still lower to the existing current-module helpers and checked ordinal dispatch. Keep proving the generated assembly does not contain binding names, because that is the easiest way to catch accidental target-side reflection.

Persistent module state needs an explicit byte-range contract before runtime copying. `.modules.state.current` records load-window-relative ranges and an REU snapshot slot, while code and rodata stay immutable payload bytes. Keep snapshot ranges nonzero, non-overlapping, and sidecar-visible before adding save/restore helpers, so unload semantics remain honest about which mutable bytes are preserved and which stale bytes are merely leftovers.

Current-module state must be saved before losing active ownership of the shared window. The runtime now snapshots row `0` ranges before current unload clears callability and before dependency activation overwrites the window, then restores those ranges after current load/loadFromDisk/reactivation patches the payload. Keep that order: payload copy and relocation rebuild immutable code/rodata, then the saved mutable ranges overlay the restored module image.

Dependency state should become sidecar-visible before it becomes executable. `.modules.state.deps` reserves deterministic per-dependency snapshot slots in dependency ordinal order and records explicit load-window-relative byte ranges, but runtime hooks should land separately so dependency activation does not start guessing which stale bytes are meaningful.

Executable dependency state must be saved before the shared load window changes hands. Dependency activation should save the currently active persistent row, rebuild the target payload and relocation patches, then restore the target row's saved ranges. Active dependency unload should also snapshot before clearing callability. This keeps explicit byte ranges meaningful without dirty tracking, runtime metadata parsing, or pretending stale bytes are authoritative.

Dependency preload should mean REU-cache residency, not callability. Startup dependency policy should call the same manifest-driven row loaders in dependency ordinal order, set loaded/refcount bytes on success, and leave the shared C64 load window inactive until an explicit dependency call performs activation and ordinal dispatch.

Dependency on-demand should live only on explicit dependency call paths. A low-level `ZeroPage.module.call` or typed binding call may run the manifest-driven row loader when its direct dependency row is unloaded, but it must recheck the loaded byte and still return `null` on failure; the target runtime still does no name lookup, signature reflection, transitive dependency resolution, or ordinary dotted-call autoload.

## Dependency Refcounts Are Ownership, Not Call Counts

Direct dependency rows now separate idempotent residency from explicit ownership. `loadDependency`, typed `Binding.load`, dependency preload, dependency on-demand, and `loadDependencyGraph` are ensure paths: they load an unloaded row and set refcount `1`, but already-loaded rows stay unchanged. `acquireDependency` and typed `Binding.acquire` are the only repeated ownership increment paths, capped at `255`; `releaseDependency`, typed `Binding.release`, and compatibility `unloadDependency` decrement, with only final release clearing callability and active-window ownership. Keep this split: goals/policies should make modules resident, while ownership APIs should be opt-in so ordinary calls and graph/policy helpers do not silently consume refs.

## Graph Loading Stops At REU Residency

Manifest-driven dependency graph loading should reuse the ordinary ensure row loaders in topological order and roll back only the rows newly loaded by that API call. It must not imply transitive exports are callable: `loadDependencyGraph` gets prerequisite payloads into REU cache slots, while activation and ordinal dispatch remain limited to direct dependencies with compile-time sidecars. Separate module payload fixtures also need ABI-equivalent loader metadata, including the same staging address, because KERNAL `LOAD` honors the payload PRG's load address in both host EMU and VICE.

Idempotency is worth preserving as a first-class loader contract. Policy-driven loading and graph loading are about satisfying residency goals, not claiming ownership, so they should be small and fast no-ops when rows are already loaded. The target runtime can still support explicit ownership through one refcount byte and acquire/release helpers; there is no need for goal bitsets, target-side names, or reflection to make those concepts coexist.

## Module Scratch Must Relocate With Payload Code

When a module payload uses compiler stack-return scratch such as `zeropage_stack_ret_lo` / `zeropage_stack_ret_hi`, those operands must be relocation records and the compiler scratch section must be selected into the module payload. Otherwise relocated dependency code can write to the original PRG address range instead of payload-local scratch, corrupting the host program after activation.

## Graph-Aware On-Demand Is A Cold-Path Policy

Graph-aware dependency on-demand should not make every dependency call pay for graph logic. The call site should first read the direct dependency row's loaded byte; only the cold unloaded branch should run `loadDependencyGraph`, and even then it activates only the direct dependency for ordinal dispatch. That preserves the fast already-loaded path and keeps transitive prerequisites as REU-cache residency, not target-side names, reflection, or transitive callability.

Graph-aware dependency preload is still a residency goal, not callability. Startup may use the graph loader to cache prerequisites before the direct dependency, but it must leave `zeropage_module_registry_active_row` alone and wait for an explicit direct dependency call to copy the row into the shared window and dispatch by ordinal.

Typed `Binding.loadGraph()` should stay as boring as the other typed lifecycle methods. It is source ergonomics over `loadDependencyGraph`, not a new graph binding ABI: the target still sees only row bytes, manifest filenames, graph loader scratch, and ordinal dispatch after an explicit direct dependency call.

## Graph Acquire Is Ownership, Not Residency

Keep `loadDependencyGraph` idempotent as the fast residency goal: it ensures graph rows are cached in REU and leaves already-loaded rows alone. `acquireDependencyGraph` is the explicit ownership path and must increment every already-loaded row in the requested graph, roll back only refs acquired by that call on failure, and still avoid target-side graph names, reflection, or transitive export callability.

## Graph Release Clears Ownership, Not Bytes

`releaseDependencyGraph` should mirror graph acquire in reverse topological order and delegate final-release behavior to the existing row release helpers. It clears callability and active-window ownership only when refcounts reach zero; it must not erase REU cache slots, staging bytes, or stale load-window bytes, because registry state remains the authority for whether a dependency can be called.

Typed graph ownership bindings must stay boring sugar. `Binding.acquireGraph()` and `Binding.releaseGraph()` lower directly to the low-level graph ownership helpers, so the runtime still sees only row indexes, refcount bytes, REU cache slots, and jump-table ordinals. No target-side binding names, graph names, signatures, or reflection tables are introduced for the ergonomic form.

Graph-node callability should begin with compile-time sidecar acceptance, not runtime behavior. Accepting sidecars for transitive graph rows lets the compiler validate ids, load-window compatibility, scalar signatures, payload size, and relocations before any dispatch path exists. That keeps the eventual call path row/ordinal-known and prevents graph metadata from becoming target-side reflection.

Low-level graph-node calls should be explicit and cold-path honest. A transitive row can be dispatched only when source names it, compile-time sidecars validate its scalar export ABI, and some earlier residency path has loaded the row into REU. The runtime still only checks the row loaded byte, activates the row into the shared window when needed, patches known relocation bytes, and jumps by ordinal; it should not autoload transitive rows or inspect graph metadata on target.

Typed graph-node bindings are just compile-time sugar over explicit graph-node calls. Allowing `FixedMath.bias(value)` improves source readability, but the binding must still be module-scope, sidecar-validated, and row/ordinal-known; lifecycle roots stay on direct dependencies so transitive-only bindings cannot secretly become loaders, graph owners, or target-side reflection points.

## Multi-Window Metadata Is Residency Planning, Not Banking

Extra load windows should land first as validated, sidecar-visible C64 RAM contracts. `.main` stays the compatibility window and current-module home, while dependency rows can be assigned to named ordinary RAM windows before runtime activation uses them. Keep the mental model clean: this is compile-time row/window planning for future relocation and dispatch, not target-side window names, reflection, ROM banking, or automatic allocation heuristics.

Window-aware activation should stay row/ordinal-known and per-window small. A dependency assigned to `.aux` should save only the row currently active in `.aux`, copy and relocate into `.aux`, set `zeropage_module_registry_active_row_aux`, and dispatch through the configured visible-RAM aux base plus `ordinal * 3`; it should not evict row `0` from `.main` or make the target parse window names. Multi-window support is ordinary RAM residency planning, not banking.

Typed multi-window bindings must remain exactly the ergonomic layer, not a second ABI. `MathCore.add(value)` and `FixedMath.bias(value)` should lower through the same assigned-window activation helpers as low-level `ZeroPage.module.call`: compile-time sidecars pick row/window/ordinal, runtime checks loaded and active bytes, then jumps through the assigned window. Tests should keep looking for leaked binding names so this never drifts into target-side reflection.

VICE caught the important distinction between "RAM exists underneath" and "RAM is currently visible to the CPU." Extra load windows must use ordinary visible RAM until a banking slice explicitly owns BASIC/KERNAL ROM mapping. `$a000` is tempting for a large window, but without processor-port banking a `JSR $a000` enters BASIC ROM in VICE; use visible RAM such as `$6000` for current multi-window tests.

BASIC-under-RAM support should start as explicit metadata, not implicit address magic. `.bank = .ram_under_basic` makes the `$a000-$bfff` contract sidecar-visible and testable before runtime helpers toggle `$0001`; default `.visible` windows keep rejecting ROM ranges for extra windows so accidental BASIC ROM dispatch stays caught.

Current-module `$a000` execution needs banking around every CPU-visible touch, not just the final `JSR`. The row-`0` loader has to expose RAM under BASIC for REU copy, relocation patches, state save/restore, and ordinal dispatch, then restore `$0001` immediately. Banked dispatch must preserve returned `A`/`X` while `$0001` is restored, and tests should assert the processor port returns to `$37` so the rest of the program is not left in a surprising memory map.

Dependency BASIC-bank windows should be treated as just another assigned-window mode, not a separate dispatch ABI. The compiler still chooses row/window/ordinal at compile time; runtime only wraps that window's activation, state save/restore, and `JSR assigned_window + ordinal * 3` in local `$0001` save/restore. Host tests should inspect underlying `$a000` RAM, while VICE should mostly prove behavior and port restoration because monitor reads after restore see BASIC ROM again.

KERNAL-under-RAM support should start with the same explicit metadata discipline as BASIC banking. `.bank = .ram_under_kernal` is a sidecar-visible `$e000-$ffff` contract first; executable support then has to prove HIRAM toggling, interrupt-state preservation, return-register preservation, and `$0001` restoration around every CPU-visible copy, patch, state, and dispatch operation.

Current-module KERNAL-bank runtime has a stricter stack hazard than BASIC banking. Because `php` leaves status on the 6502 hardware stack until the wrapper restores it, banked dispatch must preserve returned `A`/`X` in runtime scratch bytes rather than pushing them above the saved status. Keep any KERNAL-call surface from `$e000` explicit and metadata-gated; the first accepted surface is the narrow console trampoline ABI.

Dependency KERNAL-bank windows should reuse the same compile-time assignment model as visible and BASIC windows. The runtime only needs the assigned active-row byte, REU cache slot, relocation patch bytes, and ordinal; the HIRAM wrapper is local around activation/state/dispatch and must leave `$0001` plus processor status restored before returning to ordinary program code.

## KERNAL-Bank Export Safety Is Compile-Time Metadata

Exports that execute from `.ram_under_kernal` cannot call KERNAL-backed helpers while HIRAM is hidden unless a dedicated trampoline ABI exists. Keep this as compiler-known metadata: JSON and binary sidecars record `requires_kernal_rom` and `kernal_trampoline_safe`, dependency sidecar readers default older metadata to false, and current-module/dependency validation rejects unsafe KERNAL-bank placements before codegen. The C64 target should never inspect export safety flags at runtime.

Shared KERNAL-bank wrappers must not leave saved processor status on the hardware stack across a module `JSR`. Save status into runtime-owned data before entering hidden-KERNAL code, then restore it with `pha`/`plp` after `$0001` is restored. Banked dispatch can preserve returned `A`/`X` in runtime scratch across wrapper exit, but that restore changes flags; do not document final status flags as an export-return guarantee until a later ABI explicitly preserves them through optional-result packaging.

## KERNAL Console Trampoline Relocation

KERNAL console trampolines are not just alternate `JSR` targets. Once a console helper body executes from `$e000-$ffff`, every absolute data operand and every internal helper `JSR`/`JMP` in that helper body must be relocation-tracked against the assigned KERNAL-bank window. Selecting only the export function code is not enough; runtime console data such as cursor slots and saved status must be selected into the module payload too.

The trampoline wrapper itself must be bank-stable. It runs while HIRAM remains hidden, so it cannot restore `$0001` before returning to code that still lives under KERNAL ROM. Let the outer KERNAL-bank dispatch wrapper own `$0001` restoration after the export returns.

Module-local console output has module-local console state. Current and dependency exports that print through the KERNAL-bank trampoline use payload-local cursor/string state, independent from the caller's ordinary console runtime. Demos that need both banners visible should position output deliberately rather than assuming shared cursor state.

Runtime loader relocation patchers may see anchors that belong to the main program as well as selected payload anchors. Guard patch stores so only addresses inside the active load-window payload are written; otherwise a main-program relocation anchor can corrupt KERNAL-bank window bytes during activation.

## Product Renames Include Protocol Surfaces

A complete compiler/language rename is broader than user-facing prose and executable names. Treat source extensions, package names, built-in imports, options/module declarations, environment variables, generated sidecar suffixes and schema ids, binary magic values, test directives, assembly/runtime symbol namespaces, C bridge names, VICE plan ids, fixture paths, and sample-app slugs as one coordinated compatibility surface. Audit both file contents and filenames after the change, while excluding the host Zig compiler's own legitimate terminology.

VICE disk automation must put the owning demo PRG first in generated D64 directory order. The harness autostarts `LOAD"*",8,1` when a disk is mounted; if a module payload is the first entry, VICE loads that payload and returns to BASIC instead of starting the test program. Write a `boot` entry first, followed by the module payloads that the running demo loads through KERNAL.

## Named Regions Are Shared Reservations, Not A New Allocator

Keep one declarative region table and make stack, near/far Memory Arenas, resident placement, DLL windows/staging, and REU caches consume it. The region layer owns names, address spaces, bank visibility, range validation, and overlap rejection. Each consumer still owns its lifecycle and runtime semantics. This prevents arena configuration and DLL configuration from becoming competing memory planners.

Load address, entry address, load-memory address, and run-memory address are separate concepts. Preserve that distinction in source options, generated labels, maps, tests, and documentation. Startup-copy placement can stay tiny on 6502 when labels are assembled at VMA with a logical segment and the runtime only copies exact LMA bytes before `main`.

Banked resident placement needs the same discipline as banked module dispatch: save status and `$0001`, expose RAM only for the copy or call, preserve returned `A`/`X`, then restore the machine mapping. Do not allow resident code to retain an ordinary pointer to a hidden constant; keep hidden references within the same placement until a bank-aware data access API exists.

Sparse direct placement and relocatable DLL payloads should not be conflated. A contiguous PRG must represent the gap to a far direct segment, while a DLL payload must remain compact and relocatable. Use direct placement for genuinely resident absolute bytes, startup-copy for compact fixed-VMA resident bytes, and the module/REU cache for loadable or evictable code.

## Hosted REU Allocation Must Have One Authority

ReadyOS compatibility proves that a ZeroPage application can reimplement TUI/input micro-modules and use the resident shim's terminal vectors without linking the C modules. The harder boundary is REU ownership: schema-5 logical tokens, physical-bank mappings, resource types, loaded status, and eviction are ReadyOS state. A hosted ZeroPage loader must consume opaque ReadyOS allocations and map module acquire/release to the ReadyOS registry; it must not reserve a parallel fixed `.reu_cache` range or maintain competing loaded bits.

ReadyOS snapshot restore and application resume are different operations. Restoring `$1000-$c5ff` followed by an unconditional cold `main` produces a clean restart, which is correct for the current sample but not stateful resume. Keep a fixed `$1000` host trampoline, distinguish cold/resume lifecycle hooks, and resolve any per-app REU tail through the logical-token mapping rather than caching a physical bank number.

## ReadyOS Visual Tests Must Wait For A Completed Frame

ReadyOS-style 40-column screens with live mode/state read best with the common three-row title window: title embedded in the top edge, one status row inside the box, and a continuous bottom edge. Use one coherent content structure and bottom command text rather than an application-wide border plus unrelated panel fragments. Help should use the established F8 centered-window vocabulary and keep ReadyOS navigation visible.

Screen automation can match a header while the remainder of a ZeroPage frame is still being painted. Gate visual captures on content emitted at the end of `render`, such as the final status or command row, rather than on the first title/subheader text. Keep UI/gameplay, cached F2/F4 switching, and Ctrl-B return in fresh VICE sessions when the remote monitor is prone to cumulative REU-transition pipe failures; this isolates transport state without replacing real key inputs.

Do not stride a C64 screen column with an 8-bit index until it reaches a guessed wrapped sentinel. A +40 sequence cycles through offsets modulo 256 and can paint unrelated rows before termination. For fixed ReadyOS popup rectangles, either use a true 16-bit address/row counter or make the fourteen interior row addresses explicit and audit all four edge endpoints.

## ReadyOS Gameplay Rendering Should Be Damage-Driven

On a 1 MHz C64, clearing and repainting a 1000-cell text screen after every key is both visibly wrong and unnecessary. Keep a tiny previous-state snapshot and make the normal input path update only changed board cells, the one-character turn value, or the one status row. Reserve a full render for initialization, mode replacement, and restoration after a destructive overlay.

Persistent game-over overlays need their own redraw boundary. Paint changed game cells first, then the modal once; after that, suppress board damage until restart. Otherwise an ignored queued key can still redraw the selected cell through the popup even though game state no longer changes.

## Frame Polling And Static Display Accounting

For one video-frame event, poll the ninth raster bit in `$d011` through a low/high transition. The current `sleepFrames` helper polls only `$d012 == 0`, which also matches line 256; do not assume it counts full video frames. `examples/repeated_hello.zp64` avoids that helper without changing the runtime. A future helper fix needs dedicated timing coverage.

When comparing tiny display programs, derive instruction/table spans from assembled labels as well as section maps: the current console runtime is not separately mapped into code and row-table sections. Count the PRG header only on disk, writable static slots only once inside the loaded image, additional zero-page scratch separately, and screen/color storage explicitly. Console output currently folds letter case. A direct console example cannot substantiate a buffered reference's visual timing or cycle claims through static inspection alone; see `AgentWorking/REPEATED_HELLO_ANALYSIS.md`.

Compile-only C comparisons need memory interval accounting. cc65 can overlay BSS on discardable ONCE startup bytes, so adding BSS size to the whole loaded image double-counts those addresses. Oscar64's map ZEROPAGE section does not include native pseudo-register scratch: inspect its native listing too. Keep stock software-stack budgets separate from actual usage, and provide an additional capacity-inclusive total when reporting reserved RAM.

Imported micromodules currently expose two relevant limitations: unqualified internal function calls do not automatically gain the import prefix, and raw inline-asm `@string.data` names are not prefixed with the importing alias. The repeated-greeting module avoids both by exposing separate functions to its caller and using immediate glyphs plus arithmetic row addresses. Its build checks compile under a second import alias and compare PRG bytes. Do not silently tie a reusable asm module to a particular caller alias or generated label namespace.

Standalone inline `asm { sei }` cannot persistently disable IRQs: the compiler restores the saved processor status at block exit. A self-contained display module can instead mask its owned CIA/VIC interrupt sources and document the takeover. Do not remove preservation wrappers or use forbidden stack operations to escape the inline-asm contract just to match a handwritten listing.

Reducing handwritten asm and reducing generated code are different objectives. The repeated-greeting high-level alternative reduces module source mnemonics from 202 to 10 while growing the PRG from 592 to 2,247 bytes and resident RAM from 3,628 to 5,275 bytes. Keep this as a separate variant and preserve the assembly-heavy baseline. Typed state may live in an initializer's static frame and be returned by pointer under the existing static-lifetime ABI; document singleton/non-reentrant lifetime explicitly. A tiny row-copy asm kernel can coexist with high-level ring/state orchestration without pretending the higher-level code preserves the original timing.

The third, balanced greeting variant keeps the typed high-level state machine but moves bulk fills and the complete screen copy into asm: 66 handwritten module instructions, 1,836-byte PRG, 4,865-byte resident RAM. It is 411 file bytes smaller than the mostly high-level variant while remaining far larger than the specialized assembly-heavy one. Treat fixed screen high-byte fields as machine-constrained page selectors, not generic pointers, and keep all three baselines visible when documenting the tradeoff.

For the buffered C comparison, inspect I/O reads in optimized listings rather than trusting a discarded volatile expression. cc65 -O forwarded a CIA ICR write into a following read; Oscar64 removed a discarded ICR read. A separate read helper plus a volatile result byte retains an actual load in both final builds. The four BSS bytes are counted once (cc65 overlays ONCE; Oscar64 extends the image). An integer-cast ROM function-pointer call crashed Oscar64 1.32.268 at compile time; one explicit terminal `JMP $fe66` avoids that call-graph/ABI issue. These observations do not establish general volatile semantics or target behavior beyond the inspected output.

Keep the original portable buffered Oscar64 build (593-byte PRG, 3,632 resident bytes) beside the idiomatic native-API variant (656/3,702). Oscar64's named VIC/CIA registers, screen-code literal, `vic_waitFrame`, and memory intrinsics improve source expression; two variable-length `memcpy` spans link a native helper and need more pseudo-register bytes (20 versus 13). Compare the emitted result, not a presumption that idiomatic code must shrink. cc65's corresponding buffered build is 1,249/4,297 with its 2 KB software-stack capacity reported separately. None were executed.

## Private-Function Pruning Uses Shared Exhaustive Reachability

`src/codegen/tass64/reachability.zig` is the common executable/DLL call-graph
walker. Keep its AST switches exhaustive. Traverse call arguments even when the
callee is already in the visited set. DLL roots are every manifest export,
independent of resident callers; root traversal also protects fixed placements,
source exports, and explicit ABI policies. Reachable opaque inline asm keeps
all source functions until explicit reference metadata is available.

Do not silently skip semantic errors in dead declarations. The initial pipeline
validates the full program through a dry emission, then re-emits a shallow
function-filtered program when anything is dead. All referenced AST data remains
owned by the original parsed program. Fresh emitter state ensures helper/storage
liveness is recomputed. This may cost host compilation time; separate semantic
validation is the eventual cleaner boundary. Global data remains unpruned.

Use `ZEROPAGE_TEST_COMPILER=/absolute/saved/zp64c` for controlled host baselines.
Otherwise `zig build emu-test` can install a newly built compiler while measuring
an alleged old baseline. A saved binary hash alone is insufficient unless that
binary actually compiled the measured cases. Compare against local ZeroPage
baselines first; competitor like-for-like benchmarks are deferred by user request.

## Measure Consumer Width And Branch Costs Separately

Constant multiplication can use byte Horner chains only for an A-only consumer
and byte-valued operand. A declared u8 expression is not automatically proof
that an A/X intermediate can be truncated: existing widening multiplication
paths intentionally retain high bits. Word volatile accesses must retain their
full read width even when the final product is zero or discards a high byte.
Keep value evaluation for factors zero and one, and validate unsupported types
before choosing an optimized path. Prefer a target byte/cycle cost bound over
blindly unrolling every constant.

A parallel build's redirected output can lose metric rows while leaving the
suite completion footer. Require the metric count to equal language-pass plus
smoke counts, capture a dedicated emu-test stream, and pipe through tee rather
than trusting a mixed parallel size-report log. Keep incomplete attempts out of
the durable comparison corpus and preserve them under ignored build artifacts.

The pure Tic Tac Toe profile in round 5 matches normal Peddle totals exactly.
Its largest function cost is winner's condition-heavy scan, not multiplication.
Direct comparison/short-circuit branching should precede speculative register
or pointer-cache work. Retain the normal behavior suites as the proof; an
analysis-only hook-skipping profile is not a test harness replacement.

## Page Layout Can Reverse A Small Speed Win

Round 6's smaller code moved clearScreenLoop's BNE across a page (+255 cycles)
and mul16's loop/skip branches across pages (+29). Instruction counts fell while
cycles rose. Exact per-PC Peddle profiles identified the causes. Conditional
padding with a jump over filler corrects them, at an explicit PRG-byte cost.

Check the taken branch's PC after its operand, not just the instruction bytes.
For a 15-byte loop ending in BNE, low-byte start $f1 already incurs a page-cross
penalty, so the safe threshold is $f0. After inserting a skip JMP at $fd-$ff,
recheck whether padding is still needed: the JMP may already cross to a usable
next-page address. Otherwise a naive alignment can add 257 bytes. Sweep all
256 origins per helper; the round-7 accepted caps are 15 and 41 extra bytes.

On the proved exact 257-byte copy, four-way unrolling removes 64 taken
branches per full page. Those branches cost 192 cycles even before
accounting for branch page crossings. The new loop can pay at most 63
extra page-cross cycles, so its speedup survives every branch placement.
The 14 bytes for two extra copy packets fit within the 39 bytes recovered
from unreachable dispatch and exit paths. Keep the original read/write
order within the unrolled loop because overlapping copies can observe
the previous store.

An exact copy count and a fixed destination also determine the final
index, last index and last destination. Publish those values in the
original store order. Reuse the exit liveness proof for changed
registers and flags, and keep the Y value observed by the return.

When several indices are staged before a run of indirect reads, the
first index can stay in Y while its store remains in place. The other
table loads must use X and their stores must be disjoint from the first
index slot. The first indirect LDA then overwrites A and N/Z. This
preserves later reads of the index slot and leaves the indirect access
sequence intact even when the pointee is I/O.

Removing those index stores needs a separate alias proof. The eager
winner-loop prototype matched every board state at its two actual
origins, yet returned a different result when a synthetic ABI caller
pointed the board at an index slot. Track forwarded record arguments
through tail-call jumps as well as JSR, and include wrong-page reads
when checking the indexed address range.

## Direct Comparison Operands Preserve Evaluation Boundaries

Selecting immediate/static CMP/CPX operands removes staging, but a mutable RHS
must be read after the LHS is evaluated: an LHS call may change that very slot.
Do not preload or hoist it based only on its simple syntax. High-first word
comparison can omit the low-byte read for compiler-owned ordinary RAM, but an
indirect/volatile RHS must keep its complete access before either comparison.
The direct path is currently disabled for module programs until absolute
comparison operands have explicit relocation coverage. Preserve word guard
label allocation even when operand staging disappears.

Prog8 is a continuing primary reference, including AST width-aware expression
simplification, root/call-graph unused-code removal, and IO-aware assembly
scratch/load/store cleanup. Borrow the proof boundaries as well as the shorter
sequences; ZeroPage's typed operand selection avoids needing to infer those
identities back from arbitrary assembly text.


## Use Shift Carry Without Leaking It Into Addition

General multiplication can shift its multiplier before the conditional add,
using carry instead of a separate LDA/AND test. Always clear carry before the
low-byte ADC: the shifted-out selector bit is not an arithmetic carry-in. Keep
carry propagation between low/high additions intact. This saves five native
bytes, 32 instructions, and 96 cycles per 16-bit multiply in the current helper.
Update page-span tests alongside instruction changes (41 -> 36 bytes, safe start
threshold $d6 -> $db), preserving the nested near-page-end padding guard.

The durable runtime product verifier accepts saved runtime sources and timing
bases. It checks 69,888 host-calculated products, incoming carry variation,
consumed scratch, preserved Y/SP, and per-product cycle/instruction formulas.
Use this together with normal compiler fixtures and the all-origin sweep;
standalone helper correctness alone does not prove calling, placement, or
relocation behavior. Source expected arrays must fit the existing 255-byte
aggregate bound; keep larger exhaustive tables in the host verifier instead
of weakening language constraints for a test.


## Pointer-Base Reuse Needs Storage Identity And Dead Output Proofs

`instruction.zig` is the small NMOS register/flag/memory-effect model.
`storage_model.zig` derives frame offsets from actual emitted storage rather
than guessing aliasing from label text. Root and field labels can share an
address; `frame+offset` writes must resolve canonically. Unknown layouts revoke
RAM bounds, and source slots must be ordinary RAM above $01ff and outside IO.
The current same-frame restriction makes disjoint local stores provable without
pretending an arbitrary symbolic store is harmless.

A pointer copy also defines A/N/Z. Removing it is valid only when those outputs
die before a consumer; LDY alone does not kill A, and PHP/branches/TAX/stores
can observe removed outputs. Typed read markers identify exact compiler-owned
read sequences; malformed/changed sequences fall back instead of being guessed.
Only nonvolatile struct reads get this provenance. Preserve every target read
and full word byte order. Module programs bypass this pass until relocation
anchors and operands can be removed as one operation. Keep all unknown calls,
control-flow joins, scratch aliases, indirect writes, and opaque assembly as
invalidation boundaries.

`scripts/verify_pointer_reuse.py` checks real saved/current PRGs with 6,656
native paired cases, including aliases the source subset cannot spell directly.
It compares full A/X/Y/P/SP and memory effects, not just a final word. Normal
fixtures remain the language proof. Round 10's larger-than-instruction-cost core
win was traced to a shifted trial board avoiding indexed page crossings; its
small +4-cycle internal deadBoard regression is also recorded. Keep operand
layout/page effects separate from the direct transformation's fixed cost.


## Flag Facts Describe Retained Instructions Only

Round 11's stack/reload cleanup preserves N/Z or proves it dead; removing a
reload/PLA does not make its hypothetical flag outputs available to subsequent
rewrites. Decimal ADC/SBC is deliberately excluded from N/Z-to-A correlation.
Forward only canonical ordinary-RAM frame/scratch bytes; unknown aliases, calls,
IO/volatile reads, and asm revoke facts. Run this pass after legacy peepholes,
which cannot safely be re-triggered by arbitrary newly exposed adjacency.
The exact masked page filler is bounded by 255; count conditional bodies
conservatively and revoke RAM bounds on conditional origins/unknown fills.

For native comparisons, private frame addresses move with code. Compare such
pointer scratch by owner/byte offset, while comparing fixed RAM/IO literally
and A/X/Y/P/SP exactly. The value verifier also compares full current-function
frame bytes. Dead hardware-stack bytes are private ABI scratch, not stable
results. Keep actual CIA reads in tests, including decimal flag cases.

The user now explicitly prioritizes fast Peddle checks and substantial aggressive
optimization batches, with VICE deferred until several passes/milestones. Do not
return to one full VICE run per small pass. Label deferred gates honestly and
retain the last green checkpoint; reuse hash-identical measured baselines.

## Costed Switch Results (Round 16)

Oscar64's pinned `InterCodeGenerator.cpp::BuildSwitchTree` normalizes intervals,
uses short chains for small switches, and balanced tests for larger ones; it
also merges adjacent intervals sharing a destination. Constant-result tables
are our further specialization, not a claim about that inspected Oscar64 code.
Account for the complete guard/default/data cost, keep high-byte word checks,
and use raw-low-byte slots for cross-page windows (including exactly 256 keys).
Guarded biased absolute operands avoid SBC's decimal behavior. Force `@w` so
64tass cannot silently narrow a biased operand and invalidate modeled bytes.
Custom images below $0200 need unbiassed prefix storage or the legacy path.
Keep indexed-read RAM proof separate from strict object/alias resolution.

Evaluate every selector once even for known/uniform outputs, and validate every
constant prong through the ordinary cast/enum path. Avoid probing arbitrary
expressions: they may allocate labels or mutate helper-use state. Put lookup
data in compiler-owned rodata, outside function instruction blocks, so earlier
callee-effect/loop passes continue to work. Preserve source-label allocation and
coalesce old switch anchors; opaque asm mentioning `switch_expr_` must pin old
blocks. DLL relocation paths remain unchanged. The native switch proof checks
ABI outputs, source storage and I/D/V, explicitly recording clobbered Y/C/N/Z;
this differs from earlier passes' stronger full-register equivalence matrices.

## Large Shift Entry Sharing (Round 17)

Left-15 can fall through a left-14 entry, sharing six ASLs and the exact-flag
result sequence. Model whole helper/kernel usage, not just each call site's
setup: removing the last loop user can save more bytes than an inline budget
predicts. Keep the measured +5/+6-byte mixed-one-count tradeoff visible instead
of claiming universal size wins. Count-14/15 outlines retain full A/X/Y/P/SP;
private shift scratch contents remain outside the return contract.

## Cache Values In Their Actual Registers (Round 18)

Winner's repeated `LDA index; TAY` sequences survived earlier A-only forwarding
because intervening table loads replace A but leave Y intact. Track Y's canonical
ordinary-RAM cell separately, retain it only through proven RAM reads/disjoint
writes, and invalidate on aliases, unknown/IO accesses, Y writes, calls, joins
and asm. TYA preserves the removed load's complete A/NZ outputs; remove a whole
load/TAY pair only with A/NZ dead. Never forward the hypothetical outputs of a
removed instruction. Existing strict object resolution, physical RAM bounds and
NMOS effect modeling are reusable proof infrastructure; DLL lowering stays
separate. Native alias cases should point directly at the cached source slot,
normalizing only explicitly seeded moved private-frame pointer bytes after
checking their owner/field identity.

## Source Ownership And Measurement Boundaries (Round 19)

Oscar64's low pseudo-register workspace is borrowed BASIC state; its ordinary
KERNAL workspace is separate, and its actual default global ZP range differs
from stale manual wording. Verify compiler/runtime and original ROM sources.
Safe BASIC and KERNAL profiles differ; do not equate ROM bank state with ownership
or use RS-232 F7-FA bytes silently. Normal return needs a snapshot of all claimed
system bytes, not the narrower historical CRT repair. Bare takeover must happen
before entry initialization, not later in main; SEI cannot mask NMI. Keep forced
warmstart/stock RESTORE limitations explicit.

A PRG does not initialize disjoint zero-page data. Moving private cells requires
runtime initialization and complete pointer remapping (startup copies too).
Use 64tass address($xx) to export typed address aliases through normal VICE labels;
plain numeric equates are omitted. Place after old memory proofs initially,
exclude indexed/escaping/opaqueASM-sensitive objects and preserve source labels.
Main+three available workers used isolated files and private compiler outputs;
main alone installs/freezes shared corpora. Late policy errors must not free
assembly already consumed by finalization. ROM checks must handle opcode case,
numeric expressions and symbol offsets, not only one parsed literal spelling.

Test pass hooks stop before cleanup! Keep host counters explicitly early-pass,
and separately execute all the way through main RTS/exit for restoration and
complete timing. Short kernels can improve while whole-app lifecycle overhead
regresses. Keep both in history. Same-syntax before policy compiler plus exact
reference PRG hashes gives an honest baseline when the older compiler cannot
parse a new metadata field; do not compare changed source as if unchanged.

## Exact Fixed Strides And Global Helper Cost (Round 20)

The new AoS workload exposed generic multiplication for every nine-byte record
field, bypassing expression-level constant strength reduction. Count exact
compiler-owned address setups before helper emission; size their complete shared
bodies and credit generic-helper removal once for the whole portfolio. Preserve
unmatched users, prepared placements, opaque assembly and namespace collisions.
Keep LHS/result scratch when the generic flag drops; only RHS/loop become dead.

On NMOS, generic zero-plus-source ADC adjusts invalid BCD digits. Plain copy then
shift/add is not equivalent even for some power-of-two factors. Skip only empty
multiplier rounds, retain the exact ADC-zero/add sequence and recover original
low bit0 for the generic loop's final carry; high-byte reload restores NZ, ADC's
V and entry I/D survive. Exhaustive actual emitted helpers verify full state.

A source-level D matrix also changes private frame base immediates when code
shrinks; decimal ADC of those addresses is layout-sensitive before this pass.
Keep production binary sweeps and normalized-frame flag probes separate, retain
all diagnostics and never claim full production-D parity from normalized data.
Ordinary source ABI is binary mode. Save probe generators/verifiers durably,
not only build-directory scripts; exact PRG hashes can reuse the existing proof.


### Round21: parameter placement needs typed provenance and lifecycle accounting

Do not infer private scalars from `.byte 0`/`.word 0`: aggregate aliases and hidden
fields share those shapes. Match actual ASTparameters to one exact owned static
cell, then prove no alias/index/address/ASM escape and retain ABI/graph exclusions.
Parameter map checking must distinguish source eligibility from removed-storage
facts; never manufacture a post-relocation storage proof. Semantic marker replay
checks widths, graph/root identity and allocation status separately.

Caller stores and reads benefit from ZP, but normal-return preservation scales
with actual claimed bytes. Keep entry/body/leave partitions; early-pass hostcounts
exclude leave. Round21core improves17119cycles, but tiny entries can lose hundreds
of cycles despite faster bodies. Preserve alternate `.scratch` policy, saved
baseline sources and unfavorable rows. Numeric app addresses inside declared
compiler-owned pool require explicit reserves; relocation cannot preserve an
unreserved alias accident. Stock KERNAL/IRQ behavior needs actualROM checkpoints
with private values live after calls, plus BASIC state and real SYS/RTS verification.


### Round22: optimization metadata must not block existing optimizers

Strip transient call store/copy proof comments before adjacency-based passes,
including unselected candidates. Byte-neutral assembly comments can still change
optimizer output. Marker-only UI regressions disappeared only after checking
full PRG comparisons, not local transformed sequences. Keep candidate records
separate and regenerate native proof when a pipeline correction changes PRGs.

When removing a temporary capture, prove suffix effects disjoint from BOTH its
old temporary and early parameter destination, with full canonical widths. A
second read of the old temporary outside the matched copy invalidates removal.
Source-only expression effects cannot account for all lowered helper calls or
shared scratch; require explicit lowered checks before accepting such plans.

Shrinking code can move a hot taken branch across a page and increase cycles.
Record actual branch PC/target/counts and full entry/body/leave timings. Do not
infer runtime improvement from bytes alone or erase unfavorable rows.


### Round23: a materializer branch fold must preserve physical carry

Replacing CMP#0 after LDA#0/1 requires C=1, not just the same boolean and branch.
SEC preserves that carry alongside the identical A/N/Z and unchanged V/I/D/X/Y.
Fold only the exact materializer/consumer and reject extra join-label uses;
retain source labels and all producer evaluation. Module/placement relocation
anchors and opaque ASM stay outside the first pass. Prove actual eligible and
ineligible backend cases, not fixtures with no opportunity. Keep whole flag
matrices and independent invariants as well as production host assertions.


### Round24: deadness is per register/flag bit and per control-flow path

Track the remaining A/X/Y/N/Z/C outputs, reads-before-writes and both branch
successors. Killing NZ with LDX does not make an earlier A value dead. Calls,
returns, unknown syntax, ambiguous targets and unresolved cycles expose all
remaining outputs. Reverse progressive deletion avoids using removed kills.
Keep every memory read even when its loaded value is unused: overwritten X/Y
CIA reads still advance the device. Fixed-address graph probes supplement real
source endpoints; preserve named storage and full CPU state without blanket masks.

Source-only constant parameter unanimity is not enough for specialization:
callee/descendant indirect writes may alias the slot, and existing arbitrary
private native-entry tests leave the closed-source-call domain. The measured
strict census is small; final-word call staging is the next broader opportunity.


### Round25: final-word capture can avoid staging without changing entry CPU state

A final STA/STX into an owned visible-RAM parameter followed by LDA high at the
old copy position reproduces A/NZ exactly after every earlier retained copy.
Word-only admission is profitable even after old low-load forwarding; byte-last
is often neutral and stays staged. Prove the new reload's readability, whole-cell
ownership and all suffix/temp/destination disjointness, not just store validity.

Keep tests scoped to their purpose: new caller reloads can invalidate a global
count intended to measure one callee's pointer reuse. If all word captures vanish,
ZP allocation fixtures need a real remaining capture, while a separate test must
verify the newly absent scratch claim/lifecycle. Native raw pre-JSR CPU checks
plus a real-ROM live-value/SYS-return gate are stronger than size estimates.


### Round26: zero uses of one label is not a physical liveness proof

Neighbor expressions arg0+2 or arg1-1 can reach a cell with no own-name uses.
Frame bounds are insufficient when a large scratch frame contains many objects;
use per-object extents and conservative family address/index/data/indirect/unknown
escape guards. Respect 64tass case-insensitive symbols. Never let pruning hide a
duplicate/invalid layout. Post-ZP declarational aliases backed by actual claim
metadata are not address-taking; independent verifier must model that stage.

Store-only references are a stronger next target than byte packing: if ordinary
owned capture bytes are never read anywhere, their register stores have no source
observable effect, but producers/formal writes/volatile reads still do. Share
ownership/alias facts between passes so safety contracts cannot drift. Source
arrays' unchecked runtime indexes do not justify arbitrary no-alias assumptions;
compiler-private scratch ownership is the explicit narrow ABI boundary.


### Round27: byte-level private scratch dead stores compose with prior forwarding

A stage store can become unobservable when its matching load was already
forwarded. Analyze complete program bytes, not whole-word only: an unread low
byte can lose STA while high STX/LDA and the word remain. Preserve all producers,
source/formal writes and volatile reads. Scope private-scratch exclusions to exact
validated unread bytes, adversarially seed still-read bytes and check raw CPU.
Claim elimination can change lifecycle code and allocator ranking; independently
validate map-derived masks/ranges/text and execute the components rather than
requiring an obsolete identical physical pool layout or masking whole runtime.

Size reductions also move DATA across indexed-read pages: R27's sole +23cycle
row is +42-7 indexed penalties-12savedstores, not a branch issue. Classify from
actual traces rather than assuming every layout effect is a branch penalty.

### Register facts need actual intermediate compiler buffers

A final assembly file cannot establish facts for an earlier pass: later CFG,
private-store/data and ZP transforms can remove the very read that originally
made a byte live. Record actual stage buffers in a private coherent CLI copy,
preserve source hashes and the instrumentation diff, and require complete PRG
identity to the pinned real compiler before accepting those buffers as evidence.
Recompute byte-read obligations after independently validating forwarding.
Validate actual pointer aliases and ownership/lifecycle bindings explicitly;
never normalize arbitrary generated text or mask all scratch bytes/CPU flags.

### Unique-edge register reuse must restore physical flags

A loop header LDA/CMP/branch can establish A for the sole body entry, but CMP's
N/Z need not describe A. ORA #0 reproduces the removed reload's A/N/Z exactly;
measure its removal separately using actual all-path dead-N/Z proof. Check every
co-located label, header bypass, fallthrough and address/control reference.
Unsectioned compiler runtime/test hooks are real code: validate their reachable
instructions through returns/code entries instead of banning every unsectioned
label or accepting named raw-data entries. Opaque source ASM remains a barrier.

Source range-for captures can set N/Z again while clearing a usize high byte;
an ordinary source assertion then cannot honestly observe the earlier counter
reload's flags. Mark injected emitter-derived PHP controls as synthetic, and
use arbitrary actual-pass native graphs for physical flag coverage. Never call
those injected controls ordinary source-language behavior.

### Identity outputs differ from generic instruction writes

ORA #0/EOR #0/AND #255 preserve A: candidate deletion needs only a dead-N/Z
proof. Keep ordinary A reads in downstream effects when proving earlier values.
Removing an identity can expose a formerly protected literal definition, so
independent validation must prove each new deletion with its own output mask on
the final surviving CFG. Do not restrict all new deltas to identity mnemonics or
count identities as literal loads. Separate nominal instruction bytes from PRG
bytes: existing alignment fill can absorb savings with no runtime slowdown.

### Rejection-path issue observed during word-comparison QA

Bare `return;` is still outside the current lowering subset (`parseReturn`
expects an expression). An unsupported bare return nested in `if` also exposed
an existing partial-ownership leak in `parseIf`'s error path. QA kept the syntax
rejected and used supported finite void loops for flag-live controls. Preserve
that distinction when fixing the ownership cleanup; do not silently introduce
new language syntax as part of an optimizer test. R31 notes/private QA retain
the reproduction; this is separate from accepted R30 valid-program proofs.

### Carry equivalence does not imply complete flag equivalence

For CPX #H/BNE join/CMP #0, C already equals CPX's result on every A/X input;
N/Z differ when high bytes match. Keep CPX and query actual remaining N/Z uses
before dropping the branch/low compare. A saved matcher plan is scheduling data,
not a liveness grant: revalidate the current buffer and process progressively.
Prove helper refactors byte/stat-identical separately from optimization effects.
A four-byte shrink can move a small array from low byte $03 to $ff and add many
indexed penalties, so trace data reads as well as branches when timing regresses.

The confirmed parseIf rejection leak above is now fixed by three errdefer owners
(condition, completed then body, else body). The original regression showed ten
leaked allocations; parser84 and combined620 tests pass, including a narrow
nested-if allocation-failure sweep. Grammar and UnexpectedToken rejection stay
unchanged. Evidence: parser-if-ownership-fix.json. This cleanup is separate from
the immutable measured R31 compiler.


## R32: shared safety classification is not a substitute for each consumer's proof

A parameter's own-label use scan misses integer-derived neighbor/cross-frame
aliases. Retained @intFromPtr and nonliteral @ptrFromInt now cause a global
layout_observer exclusion only after earlier owner/type/storage reasons. Dead
observers do not taint live code; parameter-map replay may preserve genuine
physical exclusions but must never admit claims under this reason.

The safety repair deliberately loses shared argument rewrites and costs 1,109
bytes over eighteen corpus images. Record that cost rather than hiding it.
Argument-store motion and object relocation have different proof obligations:
recover the former only with its own typed target/capture, complete copy-phase,
matching callee, suffix disjointness and BOTH-frame visible-RAM proof. Forged PHP
between copies observes different intermediate A/NZ; generic hardware-stack
permission during argument evaluation cannot authorize such a copy phase.
Generic ordinary-RAM resolution alone also admits captures beneath visible ROM.

Per-image source/address oracles are the right test for layout-sensitive safety
repairs: do not assert equivalence with old unsafe addresses or promise private
frame adjacency. Raw AXYP recording is not an independent flags oracle. Exact
lifecycle preservation and same-image scalar/scratch fallback are separate,
stronger CPU checks. Unknown public/native pointers, literal wrapping and
indexed/indirect aliases remain broader proof obligations for existing parameter
placement as well as future locals. The 38-cell core census is a ceiling.


## R33: independent consumers can recover precision without weakening placement

A global source layout observer blocks relocation; it need not block a fixed
resident early argument store when a complete consumer-specific proof succeeds.
Keep the exception local to the actual validated rewrite. Unique typed/capture
metadata, full copy-phase grammar, matching callee, BOTH-frame visible RAM and
suffix disjointness all matter. Actual source volatile reads before a capture
can stay intact while it moves; a later indirect/volatile read must still fail
proof. Two intentionally changed old staging expectations are justified by
stronger native/stage proof, not by deleting behavior assertions.

Reuse native evidence only when exact actual production modules and retained/
post-stage buffers bind it. R33's nineteen corpus inputs do; the 45,056 pairs
are referenced once, not rerun or added to integrated entry/component counts.
Exact whole PRG identity also lets reversed layout regressions reuse prior
traces honestly. Keep distinct per-image numeric-address oracles instead of
normalizing ordinary usize address values or asserting old/private adjacency.


## R34: preserve scratch effects while forwarding captured operands

A useful 6502 optimization need not delete the temporary itself. Keep STA V/
STX V+1 and all pointer stores; use incoming A and unchanged X to exchange ADC
operands and remove reloads. This avoids a private-scratch or stack-byte exception.
Prove both bytes visible, real pointer alias/mandatory planned pair ownership,
nonwrap/disjointness and exact adjacency. Later allocation must reserve the same
pair before placing V. Native NMOS decimal proof must include invalid BCD and
both high-byte carry states; binary addition intuition is not evidence.

Count kernel and harness gains separately: page-copy's41,742 saved cycles contain
only9,252 in copyWindow. Wide-index's40,984 contains39,960 instruction savings
and1,024 layout savings. Final static sizes160setups (42 ZP) explain716 bytes
exactly. Full64K proof is possible by loading both code images in both machines;
compare complete physical memory instead of broad masks. Full-source entries
with relinked nested JSR still compare live caller stack rather than pretending
dead internal return addresses are equal. Keep execution counts distinct.


## Whole-image alias prototype checkpoint: facts do not authorize allocation

Durable review archive: AgentWorking/local-alias-prototype/ (private R32 identities,
not current compiler certification). Actual71roots/38cells/24fieldviews; thirteen
pointer bindings converge conditionally to two aggregate roots. Twenty-two closed
copy-loop certificates cover33indexed machine effects only partly. Seventy of73
source accesses are conditionally inside whole roots; exact lowering linkage,
pointer/capture/table-clobber induction and three counter accesses remain.
All38locals and25 existing scalar parameters are still explicitly NOT PROVEN.
A bounded-copy fixture proves one candidate path; no local has been allocated.

Existing unknown public/native pointer inputs can invalidate parameter placement,
not only future locals. Main's literal argument must not erase other public inputs.
The mutable count example has fieldoffset58, histories18/38 and actual object64B.
Second history index10 overwrites count/turn bytes58–59 while remaining in the
whole object. A max10 call summary is not inductive unless overlapping stores
kill the fact and every subsequent access is checked until constructor reset.
Use the documented D-clear source ABI; do not demand nonexistent D1 source bounds
or invent any pointer/native-input restrictions. Machine equivalence remains fullD.

Next production prerequisite is owned retained inventory handoff (discard semantic
validation-only inventories), then structured source-access IDs/provenance at actual
lowering, certificate-preserving optimization/revalidation and owning Zig proof plans.
Separate field views never become root/cell candidates. Source clause/type/owner
matching alone cannot discharge the actual34indirect/11remainingindexed effects.


## Context-sensitive counter/access refinement checkpoint

AgentWorking/counter-access-prototype/ archives the new private effect trace and
11 tests. Constructor resets, context-sensitive call effects and explicit overlap
KILL close all3 source-counter gaps: moves max9, histories max10; after the one
abstract overlap no later count-indexed access occurs before reset. Inserted later
calls/indexed writes correctly decline. Nine resets/189 transfer evaluations are
ABSTRACT analysis events, not runtime performance counts. Whole Game is64B (the
older alias README prose said65; actual inventory and refinement use64).
All73 source-access containments remain conditional; lowering linkage, switch
bounds and pointer/capture/table clobber induction still gate all38locals/25params.
No production allocation or speed result follows from closing these source gaps.


## R35: proof roots and actual phase order are part of the optimization

Keep legacy and ordinary edge reuse as separateinvocations; ordinaryafterfirstCFG
protects all possible legacy roots and explicitly audits its own final realLDA
roots. Header-as-body forwardchains need accepted acyclic proof dependencies;
even an apparently unreachable backward cycle must failclosed. Preserve memory
CMP reads and visible/canonical disjointness; never remove a volatile/unknownread.

A finalASM census is not a proof that a pattern exists at an earlier stage.
Private defaultoptimizerflags produced a wrong11-site count; exactWithOptions +
triplePRG CLI capture corrected9preCFG/10postCFG. Existing firstCFG creates the
hot blocksLine edge. A secondCFG onlyafternewidentities uses actual all-path NZ
liveness and removes9/10, exceeding an immediate-next-op projection. Preserve
old backend label/assertions while updating explicit stage helpers. Graph
boundednontermination, sourcepairs, entries and lifecycle executions staydistinct.

Relinked pointer bytes may be compared only through explicit AST-typed parameter
and real object/extent bindings. R35's winner_board bindings refer to Trial9B,
not an inferred same-shape scratch. Raw CPU and general integer/RAM values are
not normalized. Snapshot/restore timing has its own boundary; losing3restore-loop
page penalties improves full-entry scratch timing by3beyond the through-pass win.
# R36 retained inventory and memory reporting

Retained typed metadata must come from the selected emitted image, with its own
strings/type summaries and dense IDs; discard full semantic dry-emission facts
before collecting reduced-program facts. Returning original pre-optimization
inventory alongside finalized assembly does not establish final instruction
identity or placement safety. All 288 complete output triples remain identical
after this integration; normal emission uses a null inventory sink.

Report PRG, loaded image, external buffers, ZP claims and snapshots separately.
The R35 core scalar policy removes 42 resident parameter/scratch bytes but adds
a 42-byte snapshot, then borrows 42 extra ZP bytes. Its 315-byte PRG saving becomes
a 273-byte image-plus-ZP saving. This is chiefly instruction-size reduction,
not storage elimination. Greeting buffers also dilute the RAM percentage:
15.2% smaller PRG means 6.5% smaller owned resident total with fixed 3,024-byte
buffers. Capacity is not measured stack or heap peak.

## R37 memory-domain and verification lessons

Pointer-bearing external roots include nested supported aggregate/optional
shapes. Passing a pointer value is not a pointee observation; ordinary-u16 REU
host addresses and free metadata can observe memory without any cast. Keep a
bounded rejection summary separate from a complete origin/alias certificate.
Flattened pointer-field writes take precedence over same-spelled ordinary
bindings; inspecting all matching prefixes avoids the p.value / p_value trap.
Earlier exclusion reasons and independent R33 suffix proofs must survive a
new global placement barrier.

Source/controller types do not certify actual emitted byte widths. The existing
struct-pointer field bug lost C150's high byte; partial raw metadata correctly
records actual one-byte reads rather than inventing a second read. A separate
lowering fix must carry its own source/native proof. For MOS6510 low addresses,
raw backing memory is not an oracle for CPU DDR/port reads at0000/0001; retain
failed-oracle evidence and repair the model instead of filtering inputs.

The supported screen receiver is c64, even when new probe imports use the
ZeroPage module spelling. Do not mechanically replace receivers with
ZeroPage.screen, and do not expand parser syntax to make test naming cleanup
pass. The fresh full checks resolved that fixture-only failure; both complete
host metric streams were identical.

## R38 zero-test materializer lessons

CMP#1 encodes every opaque byte's nonzero predicate in carry; ROL ofzero can
materialize it without ADC/decimal assumptions. Restoring C explicitly keeps a
full endpoint theorem, then CFG may remove dead carry setup independently.
The inverse ROL/EOR version was smaller but slower; the carry-branch inverse
preserves flags and wins both measured core speed and size. Measure alternative
instruction sequences before preferring the fewest bytes.

64tass symbol identity is case-insensitive. Counting exact-case references can
miss an actual JMP into a rewritten arm; one real rejected-control pair exposed
that bug. All internal target/duplicate checks must casefold, preserve scopes
and reject unresolved/numeric/raw-data control instead of assuming labels alone
prove reachability. Existing named unsectioned runtime helpers need actual parsed
paths, not a label-to-data shortcut.

Native local sequences can be faster for every input at fixed layout while full
applications gain differently because code/table placement changes. R38 has the
same1356 structural-cycle win in three core policies, but page effects change
the measured saving to1110/974/1389. Bind reused profiles/native cases to exact
final compiler artifacts, separate symbolic vs CPU and graph vs actual source
counts, and keep failed alternatives/counterexamples out of acceptance totals.


R39 pointer-width tests must compose actual aggregate return and argument copies.
An isolated getter can preserve AX while a caller's record copy still discards
its high byte. Check both numeric and pointer representation predicates at every
copy layer; optional pointers remain two bytes without a separate present tag.
The first integrated host fixture exposed a hole missed by exhaustive isolated
VALUE matrices. Preserve those distinct proof scopes instead of adding their
counts into a broad pointer-alias claim.

A pending two-byte field value cannot live in global arithmetic scratch across
an index expression that calls another function. Lexical capture depth does not
protect against separately compiled callees reusing that scratch. R39 uses unique
resident words per emitted dynamic pointer-field store; generic numeric word
stores remain a separate audit target. New temporary labels use an independent
namespace, cost two bytes per site, and do not imply re-entrancy or native noalias.

R40 encoded-size analysis must not treat the effects parser as an assembler.
64tass can encode `lda a` or `asl a` as three-byte symbol accesses; `(cell)+0` can
be an absolute expression despite a leading parenthesis. Size-only bounds inspect
raw syntax independently and can recognize numeric indexed lifecycle operands
without granting memory-effect/alias authority. Keep all eight inverse predicates,
PC-after-branch displacement and exact boundary/fallback assembler cases tested.

Smaller code can slow indexed data reads. The R40 SoA variants save 25 structural
cycles but relocate data so indexed reads cost 39 more page-cross cycles: net
14 slower with three bytes saved. Four actual source traces checked all asserts
and instruction-cycle buckets. Preserve regressions and derive layout work from
them; avoid source-name or benchmark-specific exceptions. Local allocation must
also charge actual entry/restore work: positive static use counts alone do not
pay the measured cold-start cost. Oscar64's inspected use ranking is a reference;
our exact borrowed-byte BASIC restoration has a different lifecycle contract.

The numeric pending-word audit is now a reproduced target failure, not merely a
possible scratch concern. Four admitted R40 paths (ordinary word array, AoS word
field, pointer-backed struct array and many-pointer element) return/store 2 instead
of unchanged RHS 0xc1f0 when index evaluation calls a word comparison. The callee
clobbers shared arithmetic scratch. Source-visible arguments are not mutated, so
this is independent of assignment evaluation-order disputes. Saved red Peddle
oracles are in build/word-field-pending-repair/audit-before.json. Repair all four
paths, retain simple/literal-index cost controls, and record any resident-word
cost separately from the accepted R40 branch win.

R41 repaired numeric pending stores in all four observed lowering paths and
many-pointer base clobber in reads and byte stores. Use balanced hardware-stack
holds when a source operation must survive another expression or call; no static
site word is needed. Preserve original base/index and volatile low/high order.
Pointer-struct array base evaluation order is separate. Actual current Value
lowering does not write arithmetic scratch, but an indirect field can overwrite
pointer scratch. The broad base guard also catches harmless casts/direct fields:
R41 measures those costs and makes their actual clobber classification the next
optimizer target. Do not generalize stack scratch to a new recursive source ABI
or infer whole-memory equivalence from a source oracle. Compound indexed RMW
still duplicates index evaluation and remains a separate correctness target.

## Index holds and zero-page profitability

Use the actual field resolver to distinguish direct and indirect reads before
eliding a many-pointer base hold. A validated unsigned numeric cast can inherit
its operand's effect. Reopening a word scratch path may enroll `math_tmp` and
change the full entry and exit cost under managed zero-page allocation. Measure
cold normal entries and physical claims alongside direct-call instruction costs.

## Late code layout and physical address observations

Deleting unreachable instructions can change what a live numeric operand reads
or make an invalid address fit. Prove original address bounds and possible
moved bounds. Cover fixed direct and indexed memory operands and retained raw
pointer origins. Numeric pointers can lower to plain immediate bytes, so the
assembly text alone can lose the distinction between an integer and an address.
Preserve exact PRGs for guarded cases and use the assembler as the diagnostic
oracle. Trace branch and indexed page penalties separately from opcode costs.

## Indexed compound assignment

Prepare the addressing mode once and load the old element before running the
right-hand expression. A pointed struct captures the base before its index.
A direct many-item pointer binding loads the base after its index. Keep live
addresses and values on the hardware stack across nested effects. Use operation
scratch after the RHS completes. For a proved register-preserving ALU or shift,
reuse the original address registers and preserve the NMOS indexed bus modes.

## Literal multiplication and runtime references

Share the constant multiplication plans with indexed updates once the old
value is in A/X and the address registers are live. Use bare `asl` and `rol`
for the accumulator on 64tass. A source symbol named `a` can change the meaning
of an explicit operand. When eliminating a helper, account for explicit
inline assembly references to the helper and its scratch storage. Measure the
actual managed claim and entry/return costs along with the arithmetic sequence.

## Reachability and fallthrough

On the unsigned word-copy fallback, CPX and CMP preserve the compared
index in X/A. A branch that exits on set carry proves clear carry on
the loop-body edge. Keep the scratch publications and consume that
index directly when the body and comparison join have no other entries.
The second index read follows an indirect load and needs its own alias
and effects proof.

Root function entries and all external transfers into a function's code. Keep
both successors of a conditional and the continuation of a call. A forward
jump can become fallthrough when every intervening instruction is removed
and the target is in the same function. Keep named anchors and compare actual
executed opcode sequences. Code motion can change a restore loop's page
crossings after a fixture's pass hook, so also trace normal return for managed
zero-page builds.

## Word constant multiply planning

Compare signed-digit and binary encodings using actual 6502 operand costs.
Account for operand capture at the site and measure helper removal at the
whole-image level. Stable ordinary scalar bindings may supply repeated reads.
Capture computed or volatile words once, preserve live indexed addressing
registers, and account for each scratch word in the managed lifecycle map.
Removing the last general multiply can change the profitability of shared
stride helpers elsewhere in the same image.

## Direct indexed address setup

An adjacent direct base staging copy can disappear when both words belong to
visible static storage, the pointer pair is exclusively owned, and index
scratch is disjoint. Keep the actual final indirect addressing mode to retain
the device-facing address sequence. Require one monotonic image origin for
the code and storage involved. A section owner and a valid word definition
alone cannot rule out a later overlapping origin.

## In-place literal increments

The NMOS `INC` write sequence requires visible ordinary RAM. In D-clear mode
the byte form keeps N/Z and can reload the result if A stays live. Word N/Z
can differ when the high byte is skipped. Prove A, X and arithmetic flags dead
before observers, including both branch paths. When checking more than one
replacement, close the entry to an already changed sequence so the later
proof cannot use its old register or flag kills.

## Guarded page-indexed copies

The NMOS `(zp),Y` read can issue a wrong-page dummy read and the indexed
store always reads its intermediate address. Bound whole touched pages to
ordinary RAM outside the complete final PRG before enabling page indexing.
That permits both directions of forward-copy overlap while avoiding alias
with the loop's pointer, index and count cells. Include managed lifecycle
data in the image end label. Preserve the string pair, final index, and
scratch at the exit and keep small and unsafe spans on the original loop.
When a test detects fast-path entry, resolve labels from the owning code
section because earlier source control flow consumes label IDs.

## Static copy spans

Prove fixed pointer values and counts from the caller after full semantic
emission. Admit only tracked control and effects. Include unexecuted scopes
when checking names because the emitter still reserves their static cells.
Check every observed raw span against a conservative bound on the finalized
resident PRG, then check the new layout against that same bound. Preserve
source label order and reject references from outside a replacement. A fixed
span removes both the runtime guard and fallback, and absolute indexing avoids
staging a second pointer pair.


## Cost fixed-page specialization after the local passes

For closed loops with several page-dependent operations, clone whole
pages only when the encoded output fits the actual fallback after
selector folding and local address setup. Resolve zero-page versus
resident operand widths at the comparison stage. Keep the original
read and write sequence even if one output feeds the next read or
iteration. Prove each fixed address and its dummy-read page. Save no
additional scratch when the final counter, selectors, pending stack
byte and original destination/index scratch can be reconstructed.

## Share adjacent range selectors after cloning

The first compact predicate can select both literals if the pair has
no intervening effect, the destination bytes are mutually disjoint and
neither aliases the index word. Preserve the two ordered stores and
the final carry set. Keep all old labels in order and prove that
nothing enters or observes the interior. Run sharing after page
cloning so the chosen clone remains available even when sharing the
fallback would save a few more bytes.

## Close retained memory before deleting a literal pointer cell

Typed immutability alone does not close raw memory or an escaped
address. Match the initialized cell and all actual access packets,
prove single entry after initialization, and resolve other instructions
to owned object bounds or fixed visible RAM. Include NMOS dummy
addresses in the domain check. Keep indexed stores and the original
base even at Y zero to preserve target dummy reads. Treat managed
snapshot loops as bounded packets with a separately checked data
extent. When removing initialization stores, track A, X and N/Z
independently through the following instructions, preserving values
still live at a call, branch, label or return.

## Preserve the original loop-exit state in affine strength reduction

Carry the modular term in a private induction slot only after proving
the exact loop and closed retained memory. Reconstruct the counter
before the exit label. A zero-trip compare preserves incoming overflow
and leaves the stack alone. The ADC backedge clears overflow on a
nonempty exit, while the INC backedge retains the last high sum's
overflow. The final pending stack byte comes from the low bias sum,
and a single balanced push and pull recreates it at the original depth.

## Group affine reductions and replay the original failed header

The sum of three F*i+B terms starts at 3F+3B and advances by 9F.
The source induction cell can hold this group term privately while
X counts down by three. Restore the consumed index and the last
captured original offset before entering the remainder loop. A
failed i+3 comparison still evaluates a ninth bit at count 255 and
writes its pending low byte even when there were no groups.
Specialize that empty path to avoid precheck overhead. Count actual
ZP capture widths and bound every new branch independently when
the complete replacement exceeds one short-branch span.

## Prove a private leaf's argument lifetime at its only call

Count retained typed call sites before deduplicating graph edges. Verify
the actual JSR separately and reject alternate entries and other formal
references. If the leaf starts by loading both formal bytes, redirect those
loads to the caller's owned word and remove the caller capture. Preserve
earlier forwarding only when the retained publication proves the incoming
register values. Resolve managed arithmetic scratch through actual claims
and retain both the original call depth and the arithmetic stack sequence.

## Anchor scratch-store removal at an untouched kill

Scan back from a retained complete publication. Decline at labels,
control, unknown effects, or scratch access through any spelling of a
physical alias. A proved straight-line balanced leaf can be transparent.
Never justify another deletion with a write that will also disappear.
Keep the indexed target address modes and both store states so that NMOS
dummy reads and ordered target writes stay exact across page boundaries.

## Keep the decimal correction in a masked-product bound

A zero high capture can feed immediate high arithmetic. An early shift
can leave X untouched only when the shifted upper bound fits in one byte.
Before replacing a high ADC with the low ADC's C/V state, include the
NMOS decimal low-digit correction in the positive signed bound. The
remaining PHA/PLA must preserve the physical pending byte at the original
depth. Keep the original input-read width until a separate storage and
effects proof can remove a read.

## Prove local entry and branch range independently of global liveness

An unrelated trailing source label can prevent a whole-image reachability
proof even when a local packet has known control and complete exits.
Share the layout and address-observation checks. Prove the edited
window's interior references and new relative distances separately.
Preserve the original stack bus traffic when deleting only high-byte
register operations.

## Keep native proof checks active in optimized builds

The pinned `zig c++ -O3` defines NDEBUG. Build assertion-based
verification harnesses with `-UNDEBUG` and a compile-time check that
rejects NDEBUG, or use explicit failure returns for proof predicates.
Record the exact compiler command in the provenance so a reported
iteration count can be traced to checks that actually executed.

## Resolve a mixed frame with its actual zero-page claims

When an allocated parameter becomes an equate inside a static frame,
it contributes no resident bytes. Use its exact allocation record to
bound the remaining frame objects. Keep this relaxation local to passes
that understand promoted parameters. For a counted copy, also prove the
entire destination byte extent and keep the indexed access modes and
counter RMW. Exit reconstruction must include the last compare flags
and the pending stack byte.

## Separate accumulator flags from compare carry

CMP against zero recreates N/Z from A and sets carry. A matched
adjacent producer can supply the first two flags. Preserve carry
with SEC unless every reachable path overwrites it before reading
it, accounting for instructions already selected for deletion.
NMOS decimal arithmetic can leave N/Z from an intermediate value.
An A write alone is insufficient evidence for this fold.

## Check both sides of a moved loop comparison

A first trip with a proved zero index can bypass the condition when
the byte limit is nonzero. Preserve the initial flags if any path
observes them before a kill. The repeat compare can supply a kill
on paths that reach the new latch. A path that returns early or
branches around the latch needs its own proof.

A loop can shrink overall while an individual relative branch grows
across the new latch. Bound the new backward branch separately and
keep other retained relative targets within the unchanged body span.
For emulator assertions into a relocated image, rebind by symbol
and preserve the original assertion width and value.

## Prove physical return values before inverting them

An inversion ladder based on CMP #1 accepts any byte. EOR #1
produces the same Boolean value only when the accumulator is known
to contain zero or one. Prove that at each return and prove carry
separately. A typed return alone leaves room for a value loaded
from externally observable storage. When carry can differ, check
every successor for an overwrite before any read.

## Prove the physical source before deleting an overwritten load

When a masked product overwrites X, the high input byte can disappear
only if its read is from ordinary resident storage or a verified
zero-page claim. Retain reads through volatile pointers, including
those that fill an eligible local. Match the final common packet
after all passes that produce it, and verify that the remaining
ordered stack and data bus transfers match.

## Preserve short-circuit reads and restore flags at the final return

For a closed terminal NOT test, the original CMP #1 can drive the
false branch directly. Preserve the same ordered input loads and
short-circuit skip. Literal return loads overwrite A and N/Z, and
SEC restores the old retest's carry at the join. Validate all entry
labels and the new relative branches. Count real operand reads
separately from an RTS dummy fetch into an adjacent static frame.

## Load the high byte where the arithmetic consumes it

With a proved ordinary word, the initial LDX and later TXA can become
one LDA at the high-byte operation. Keep the carry-producing instruction
and stack transfer between the two byte loads. Verify the new read
order, exact carry and pending stack byte. Location-dependent assembler
padding in an otherwise unrelated helper needs a separate layout proof.

## Price memory shifts with the allocated addressing mode

An absolute ROL can replace a stack bridge profitably across
consecutive word shifts. A zero-page ROL costs one byte and one cycle
less, so the same change pays off with fewer shifts when a claim is
available. Count the initial spill, the final high-byte read and any
save/restore cost. The scratch byte needs an ownership and liveness
proof because the rotate reads and writes it on every shift.

## Prove borrowed scratch dies before later reads

A terminal packet can borrow an existing compiler scratch byte when
each original read starts from a write in the same straight-line block.
Labels, calls, branches and section boundaries reset the proof. The
packet must reach return without reading that scratch byte again, and
its inputs must be distinct from the borrowed storage. This lets the
allocator and restoration code keep their existing claims.

## Charge each inlining expansion to the relative branches it crosses

Inlining one call removes four bytes overall and can still grow a
particular branch span. Bound the instructions at the call site and
reserve the resulting growth for every crossing branch. Reuse that
budget for subsequent candidates. Keep static-frame ownership and
track the moved source function in assembly even after the private
entry disappears.

## Distinguish zero-page indexed encodings from absolute indexed encodings

On the pinned assembler a bare byte literal selects zero-page
indexing when the NMOS opcode has that mode. LDA and STA with Y
use absolute indexing even for byte literals. Explicit @w also
selects absolute addressing. A stack-observer check needs the
actual wrapping rule before allowing a low indexed operand.

## Keep the flag refresh when NMOS decimal arithmetic precedes a pull

PLA and TYA set N/Z from the byte they restore. NMOS ADC and SBC
can leave flags that differ from the adjusted A. Use ORA #0 to
reproduce the pull's flag result when moving an immediate LDX or
removing a redundant adjacent push/pull. A preceding ordinary load
or accumulator logic operation already provides those N/Z flags.

## Include the indexed store's uncorrected page in alias checks

Moving a fixed indexed store across ordinary reads preserves the
port sequence when its base and index stay the same. For a base
ending in $FF, the high-byte store dummy-reads the original
page's first byte before writing the next page. Include that
address when proving the output disjoint from the resident image
and the operands that move across the store.

## Tail calls can save cycles with the original layout

An eligible terminal JSR/RTS pair can jump to its callee and reuse
the caller's return address. Callees see a different hardware stack
depth. Treat TSX, TXS, explicit stack-page reads and emulator SP/stack
assertions as observers. A label on the RTS makes it an independent
entry. Preserve unreachable instruction width when it pins the PC
of a later conditional assembler padding block.

## Model literal index reads in final liveness

A literal absolute indexed LDA reads X or Y and kills N/Z. STA
reads A and the index and leaves N/Z intact. Final word-store
streaming exposes dead literal loads and ORA #0 refreshes across
these instructions. Keep the refresh when a successor observes
physical flags. The original indexed memory instruction, including
its page-dependent dummy read, can stay byte-for-byte intact.

## LDX absolute,Y preserves the crossing word-load bus sequence

An absolute LDA replaces the low-byte LDA absolute,Y with Y=0.
For a crossing high byte, LDX absolute,Y with Y=1 reads the same
uncorrected page and the same final address as LDA absolute,Y.
LDX absolute can load the high byte directly when it stays on
the same page. Refresh N/Z from the low byte in A when those
flags remain live after removing the original pull.

## Track overwritten scratch by physical byte

Keep the final write in a block and prove each intervening operand
disjoint before removing an earlier store. Both numeric zero-page
addresses and assembler aliases can observe the managed byte.
An absolute indexed access can also read the uncorrected page.
Hardware pushes and pulls use page 1, disjoint from managed zero
page and ordinary resident scratch.

## Keep the byte-level overwrite proof independent for each cell

A read through a fixed pointer alias can keep the low byte live
while the high byte is overwritten. An indirect access observes
both bytes of the pointer and can reach other tracked cells.
Rerun register liveness after deleting scratch stores. LDX
absolute,Y consumes Y and overwrites X and N/Z.

## Preserve the last word shift's carry when using eight iterations

With a proved-zero high multiplier, the last eight word iterations
only shift a zero right operand and clear the remaining left byte.
After eight iterations the left high byte holds the original low
byte. LSR recovers the final carry and STX clears that cell using
the exhausted counter. The final result loads restore N/Z.

## Preserve the padding decision when the loop setup changes width

The sentinel byte helper's SEC is one byte shorter than the old
LDX immediate. Evaluate the old padding at PC+1 to keep its JMP
and fill width. The new loop label sits one byte earlier. Check
page containment from the actual repeated branch target after the
new prefix, including helpers whose padding ends at a page boundary.

## Reuse the consumed right operand to preserve word multiply carry

The register sentinel leaves A at zero after eight shifts. A nonzero
right high byte can start a second phase after clearing its cell.
Keep the original left low byte in the consumed right low cell
until the exit shift recovers the counter helper's carry. The final
result loads recover N/Z. Prove both phases in decimal mode and
compute page penalties from assembled relative branches. Holding the
padding size constant bounds the cost where static call structure
suggests enough repeated use to spend the extra bytes.

## Save the incoming register in a private slot the loop already owns

An affine kernel can use Y for the running low term and preserve the
incoming Y in the old low-term slot. Prove that the exact generated
loop has no intermediate observer and that all entered paths restore
the register before publishing the final index. Keep zero-trip paths
outside the save and restore. The register form avoids stack traffic,
including changes to inactive stack bytes. Measure one-trip paths
separately, since the restore cost can outweigh the first saved load.

## Use the grouped exit carry to publish adjacent values

A taken BCC after CPX #3 guarantees clear carry and X in 0…2.
Adding the complemented X to count gives the previous index
and sets carry whenever an entered group consumed at least
three elements. An intervening store preserves that carry for
ADC #0, which recovers the consumed index. When an exit
sequence shrinks, check the empty path too. Its taken branch
can move across a page even though the changed code is skipped.

## Rebase a fixed indexed store without changing its dummy read

When the low address byte is nonzero, base-1 remains on the same
page. STA base-1,Y with Y=1 keeps both bus addresses of STA base,Y
with Y=0. A page-start address lacks that property. To omit index
setup in a later packet, require both a reaching Y=1 and dead
N/Z. During the backwards proof, remove any original flag kills
whose replacements no longer emit them.

## Drop a fixed index when its bus read and register effects are dead

An absolute STA takes one cycle less than STA abs,Y. The indexed form
always reads the uncorrected page before writing. Bound that read as
well as the effective address to ordinary RAM outside the loaded image.
The ASL/STA/TXA/ROL/STA word-shift sequence can also omit its LDY when
TXA overwrites the intermediate N/Z and Y dies on all outgoing paths.
Model every candidate as transparent to Y during that proof, so a
backedge cannot rely on an index load that the same pass removes.

For a single indexed STA with known Y, an absolute STA preserves all
registers and flags while saving one cycle. Track literal Y only through
known instructions and invalidate it at labels, control transfers,
unknown effects and section boundaries. This also covers stores whose Y
setup is still needed elsewhere. Check new liveness only after the
converted store no longer reads Y.

## Extend a shared shift when the next product needs more bits

Two products can reuse the same modular shifted word even when
the second needs more shifts. Resume the ASL and ROL sequence
from the first shifted word, then publish the extended low byte
if a third product uses it. Pairwise greedy selection can
consume a middle product and miss the larger saving from a
chain. Each link must preserve source, scratch and X. Restore
X at the end if the following code can observe it.

## Reuse a shifted high byte and recompute the cheaper low byte

When X still holds the high byte of a word shift, reloading
and shifting the low source byte costs less than saving and
restoring a second temporary. The register form produces the
same low N/Z and needs a dead-carry proof. The scratch form
originally leaves N/Z from its ROL, so it needs both flag
proofs and must restore X if the original unshifted high
value is still live.

## Fold a known saved high byte into the word add

A stack-held word with a known high byte can keep only the low
push. Add the known byte to the right high register after the
low-byte carry. Verify the reversed operands for NMOS decimal
flags, including invalid BCD digits. Shorten the stack interval
only when stack accesses are private, and keep each scratch
write until a separate overwrite proof makes it removable.

## Materialize a carry in a proved-zero high register

After shifting the low byte, BCC over INX computes the original
ROL result in X when X starts at zero. The low byte can stay in
A. Require dead carry, N/Z and Y after the original bridge.
The one-byte forward branch can still cross a page when the
branch opcode starts at offset 253. Include that cycle in the
minimum savings.

## Form two high bits from consecutive low carries

When the high byte starts at zero, two consecutive shifts can
set bit 1 with a conditional LDX and bit 0 with a conditional
INX. This leaves A on the low byte throughout. Prove the flags
and Y at the end of the pair. If they are live, still try the
single-bridge rewrite using its own liveness proof.

## Keep carry while shortening an exclusive page check

Use BCC after comparing against the first page above the image.
The success path leaves carry set for the upper-bound ADC. Clamp
the assembly-time threshold at $ff when the image ends at
$10000. The subsequent upper check rejects that final page.
The pinned assembler spells minimum as `<?`.

## Track immediate register values separately from N/Z

A 6502 store can use the known value in a register without modifying its
flags. Another register load can change N/Z while leaving the first register
unchanged. Track both facts and prove only the flag bits that may differ dead
after a redundant load. Walk the retained instructions after backward DCE and
exclude the candidate itself when following backedges. Layout can still
shift another hot branch across a page. The R97 bitwise-shift replay counted
26 new crossings against six cycles saved by the removed loads.

## Group uniform initializer stores by actual storage span

Equal-byte word initializers can share one scratch update and write each
destination byte from A. Adjacent fields may share a run when every original
store is inside its own static object and the offsets prove the combined
span contiguous. Compare with the actual preceding implementation. At
five words the indexed loop can tie the old per-word setup with zero-page
scratch and a crossing branch. Six words still gains cycles under that
layout. A pure byte run starts with less overhead and needs a separate cost.

## Keep a counted index in a free register

An existing short counted latch can replace INC and LDA with INX and
replace CMP with CPX. TXA gives the body its original index value and N/Z
from that value. Check the first iteration separately and prove its possible
N/Z difference dead. A private byte return can clobber X under the static
ABI. Keep the conservative return barrier for other register queries and
guard simultaneous edits against relying on old instructions in another loop.

## Load a register directly while retaining bus accesses

Replacing LDA and TAY with LDY keeps the physical flags and memory access
when the addressing mode is shared. The following load must kill the old A
before a consumer. When a table can use the X value already in the counter,
absolute X and Y indexing have the same bus behavior. Check that Y is dead
and that a zero-page encoding cannot change wraparound. Both forms retain
indirect read order and can run without narrowing the pointer's domain.

## Reuse a guarded copy count and restore equal flags

The high count byte loaded for the small-count guard survives the two
bounds checks and pointer setup. After initializing Y, TXA can test the
count without a second memory read. The final LDY #0 sets the equal
comparison's N/Z and SEC sets its carry while keeping A on the low count.
Leave SEC in the emitted sequence so ordinary liveness can remove it only
when the actual continuation kills carry.

## Let the fill matcher accept retained constant values

Register propagation can remove repeated LDA and TXA instructions before
the array-fill pass sees them. Require the first packet to establish A,
then track that same value through the exact stores and any retained TXA.
Match both emitted shapes so eliminating a local instruction cannot
disable the larger fill optimization.


## Matched calling convention measurements

Keep the workload and checksum shared between each static and software-stack
parameter benchmark. Measure the hardware stack separately from software-stack
writes, and report the software-stack reservation even if few bytes are touched.
A write watcher counts stores of the pre-existing byte value. A final memory
comparison would miss those stores. The write high-water mark can still fall
below the maximum extent reserved by active frames. See
`ABI_CALL_BENCHMARKS.md` for fixture scope and the mixed-width stack repro.

When eliding caller argument scratch, compute the maximum staged arity
across the whole frame. A function may forward one call and stage the next.
Share the forwarding predicate between frame planning and code emission.
Use the same retained call graph when checking for frame observers, so the
validation emission and pruned emission select consistent offsets. Exercise
overflow boundaries and inspect SP at actual callee entry, after both bytes
of the new software pointer have been written.

On 6502 software-stack word loads, TAX can capture the high byte before
the final LDA establishes low A and N/Z. A later PHA/TXA/TAX/PLA
reconstructs the same registers and costs cycles and one transient
hardware-stack byte. Adjacent INY/DEY changes N/Z like the equivalent
LDY immediate and preserves the carry used by the word add or subtract.
See `SOFTWARE_STACK_WORD_TRAFFIC.md`.

Direct word arithmetic on frame slots can keep the low result in existing
frame scratch while X carries the high byte. LDY, STA and TXA preserve the
carry from the low addition or subtraction. The final LDA restores N/Z
from the low result while leaving the high operation's carry and overflow.
Retaining that single scratch write avoids an extra hardware-stack byte.

When lowering a condition directly to flags, use a nearby body target
and an absolute jump for the potentially distant path. The general short
branch proof rejects a whole image containing the software-stack `BRK`
trap. A measured direct relative-branch prototype may therefore be smaller
than the range-safe emitter output even for a small body.

The software-stack overflow guard keeps the checked end in A:X on every
success path. A private static-to-stack bridge can publish that pair before
evaluating pure scalar arguments and still address their destination via FP.
Audit both the argument operands and the callee's ability to observe entry
registers before moving the store. A failed guard must reach the trap before
the new SP or parameters are written.

Static-to-stack cleanup copies FP to SP without indexing the frame. Use
LDY/STY for that copy when A and X carry the result and Y is unobserved.
Keep resident return cells available for the remaining nested and module
bridges. Nested cleanup uses Y to load the saved frame pointer and needs a
different way to preserve the low return byte.

A nested return can reuse a hardware-stack byte after JSR has returned.
The one-byte spill adds no depth beyond the two-byte call return address.
Audit raw reads of `$0100–$01FF` separately from the software stack area
and its zero-page pointers because the spill overwrites an inactive byte.

In a nested stack bridge, the last forwarded word's high byte remains in
X at callee entry. Later byte arguments leave X intact. Earlier forwarded
words can copy bytewise directly between the disjoint caller and callee
frames, while preserving that last register effect and the flags set by
the final destination index.

Allow the compiler-owned stack overflow BRK only in the branch-shortening
proof. Recognize its exact runtime section and keep arbitrary BRK, RTI, and
other control targets opaque. Keep this check separate from consumers that
use the same branch layout parser to justify data-flow rewrites.

Count a stack pointer access as two bytes only after verifying the
literal zero-page pair and raw operand spelling. The instruction parser
strips absolute width hints for its effects model. A direct symbol in
that model can still encode as a three-byte instruction.

A checked private software-stack SP stays at or below the configured
end. Use the complete reservation size when proving a 16-bit addition
cannot wrap. Nested calls can reserve 257 bytes because their link is
additional to a 255-byte callee frame. The carry proof only removes the
machine wrap check. The configured capacity check remains.


For upward-growing standalone software stacks, one unsigned check on
SP plus the saved link and callee frame proves both nested reservations.
A 255-byte frame plus its two-byte link needs a high-byte add even though
each frame size alone fits in an immediate byte. Keep the argument
evaluation before this check and test exact fits across a page boundary.

On a standalone stack-to-stack return, FP still denotes the callee
frame. The saved caller link starts at FP minus two. Use SP for the
stack-to-static bridge because its callee may itself call a stack
function and leave FP pointing at that frame.

A checked upward-growing stack keeps the callee's link and parameter
writes above the active caller frame. Plain matching scalar arguments
can read the caller slots after that check while FP still denotes the
caller. A size change to private scratch needs the same layout
selection in validation, bridge emission, and frame metadata.

## Inline machine declarations

Keep `memory`, `module`, `extern module`, and `module_loader` contextual at root declaration boundaries. Mask only the extension syntax for the pinned Zig parser. Preserve offsets and retain typed DLL prototypes for Zig grammar validation. Put frame selection in `callconv` and placement membership in `linksection` so the Zig grammar checks their position. Lower declarations to the existing options, ABI, and module records so pruning, relocation, and bank switching use the same configuration as legacy sources. Names used by runtime-looking heap calls bind to configured storage and have no runtime object representation. Preserve explicit near materialization and write-back operations. A named banked region requires an explicit ROM mode, and only the supported placement and DLL operations gain bank gateways.

## Keep workbook metadata outside DMA scratch

In ZeroPage Sheet, help transfers a whole 512-byte page into $C100–$C2FF.
A persistent C64 mirror anywhere inside that range can make a sheet look
formatted after closing help even when REU still holds the correct mode.
Reserve the mirror in the memory declaration and test the sequence through
the actual overlay. The VICE screen can show a formula's correct numeric
value with a different display format, so check raw input, value and format
independently while diagnosing a mismatch.

## Known initial software-stack frames

Initialize private stack-mode main pointers directly when its compile-time
frame fits the application-owned memory region. Preserve the old nonempty
reservation's guard counter even though no guard is emitted. Keep undersized
frames on the existing trap path and empty frames at the base. Use fresh
paired compiler runs after workspace refactors; freeze artifacts separately
and compare source/import hashes before attributing gains. Round 137 covers
page crossings, remapped zero-page pointers and both ABI benchmark variants.
See `SOFTWARE_STACK_MAIN_STARTUP.md`.

## Select stack arithmetic operands before staging

Byte arithmetic on private scalar frame operands can use immediate ADC/SBC or
the RHS frame offset directly. Check operand kind and bounds before emitting
anything, and retain the complete staging path for calls and observers.
Do not reduce the frame planner's math scratch reservation just because one
operation no longer writes it: other byte comparisons, nested expressions or
word arithmetic may need it. R138 proves 525,824 native differential cases;
its six word-oriented ABI benchmarks honestly remain unchanged. The next
measured word-page constant rewrite does improve the leaf stack benchmark.
See `SOFTWARE_STACK_BYTE_ARITHMETIC.md`.

## Word constants can expose independent byte work

In the D-clear ABI, a zero low literal needs no low-byte addition/subtraction;
CLC/SEC provides the known input to the high-byte ADC/SBC. Loading the unchanged
low byte last retains final N/Z while X holds the high result. Keep unknown
and observable operands on their previous path and leave frame layouts alone.
R139 exhausts every word input for page constants and zero at two frame bases,
including high-byte wrap and compound updates. Both word-oriented static/stack
benchmark pairs are still measured: branch and leaf stack improve; their static
counterparts and nested benchmark match. See `SOFTWARE_STACK_WORD_PAGE_CONSTANTS.md`.

## Forward the value and the reload's flags

A private scalar's final store/reload can disappear before an immediate return
of the same slot. Match slot identity and function/return/slot types, retain
expression evaluation and main cleanup, and share compound-result emission.
Calls and widened characters may finish with N/Z unrelated to A; use a typed
producer check and conservative ORA #0 normalization when the reload is omitted.
Do not infer flags from the expression's syntactic tag alone: the expected
width changes the final instruction. R140 proves 1,452,552 cases, including
foreign flag clobbers, widening and direct/branched main returns. Its data
reservations stay unchanged. See `SOFTWARE_STACK_RETURN_FORWARDING.md`.

## Allocate scratch from selected machine operations

Share direct operand and condition selection with frame planning. An AST
arithmetic tag does not determine scratch width: a selected word-page literal
needs none, a direct word operation needs one byte, and general word staging
needs two. Expected declaration, cast, return and argument types matter.
A condition's direct branch can avoid scratch while its boolean value needs
one. Keep unknown/public/observed frames on the original path and validate
word scratch accesses. Measure committed SP, written high-water and declared
capacity separately. R141 keeps the region reservation user-owned, preserves
the newly fitting old overflow case as a pass fixture, and records the 96-cycle
tradeoff in a tight 22-byte region. See `SOFTWARE_STACK_MATH_SCRATCH.md`.

## Separate entry uncertainty from effect uncertainty

A pure static call cycle can preserve SP/FP base state, while an incoming stack
caller invalidates that entry assumption. Opaque effects must additionally
propagate backward to callers; otherwise a later bridge can inherit stale
facts. Walk calls inside all executable expression/statement shapes, leave
unproved retained callers unknown, and reuse the private/image proof. R142
skips only fitting reservations, consumes their old guard IDs, and follows
the original early/late publication order. Write only pointer bytes that
change, including both bytes for page-crossing tops. A low-byte-only update
is a complete publication, so peak-SP tools cannot sample just high stores.
The new typed/native tests retain byte-identical undersized traps and inject
opaque SP/FP changes. See `SOFTWARE_STACK_KNOWN_BASE.md`.

## Use entry facts for typed parameter transfers

A known FP base permits absolute parameter stores without specializing a
callee body. Check slot kind, width and complete frame/region bounds and keep
word low/high write order. STA/STX retains X but differs from the indirect
copy's A/Y clobbers; audit later argument evaluation and the memory parameter
ABI instead of assuming instruction-for-instruction register equivalence.
Keep generic helpers intact. R143 tests early/late publication, page crossings,
remapped pairs, all word inputs, mixed byte/word/bool parameters and unknown
incoming state, with no added target storage. Final-pin regeneration can bind
existing CPU measurements when only unit-test edits changed host debug hashes:
require identical PRGs, assembly, labels and maps apart from output paths.

Broader differential tests also need independent result oracles: both compiler
pins can share a defect. R143 found byte-to-word stack widening reading the
adjacent parameter and nested word evaluation overwriting shared RHS scratch.
Keep their exact old/new observations and repair them before strengthening
callee-body address selection. See `SOFTWARE_STACK_CONSTANT_PARAMETERS.md`
and `SOFTWARE_STACK_EXPRESSION_CORRECTNESS_PLAN.md`.

## Preserve logical expression values before publishing reusable scratch

A pending RHS cannot remain in one frame scratch slot while a recursive LHS
also uses that slot. Direct word operations still consume its low byte, even
when they no longer stage a full word. R144 captures nontrivial LHS values on
the hardware stack before RHS evaluation, then publishes RHS scratch and
restores A/X. Pure leaf loads with call-free RHS retain the short path.
Comparisons need the same ownership rule as arithmetic. Calls also require
left-before-right effect order, checked against the static ABI with volatile
ordinary-RAM writes. Report transient hardware-stack growth separately from
software frames and declared capacity.

Read a widened u8 slot with its actual width. A call returning a byte leaves
X unconstrained; a narrow cast can also finish with arbitrary X. Establish
zero high bytes and retain low-result N/Z where return forwarding relies on
it. Signed widening remains rejected. R144 tests full word/byte domains,
custom ZP pairs, public module exports and a one-byte frame at $CFFF beside
I/O. All previous 328 corpus binaries and measurements match exactly; this
also demonstrates why a green old corpus alone could not prove these cases.
See `SOFTWARE_STACK_EXPRESSION_CORRECTNESS.md`.

The local VICE harness uses second-resolution run-directory names. Very quick
sequential plans can overwrite a preceding manifest. Require distinct paths
and matching `source_plan`, and separate launches by more than one second
when no unique-output option is available. Verify saved manifest hashes after
the whole batch, not just immediately after each run.

## Distinguish static SP contexts from stack FP contexts

Static helpers preserve SP, but their FP need not equal it: stack → static
saves a frame link, and a later static → stack call establishes FP from that
higher SP. R145 propagates static SP or stack FP as the context, adding the
complete caller frame and two-byte link only for stack callers. It exposes
exact offsets only for stack bodies. Do not reuse a static SP fact to omit
an FP assignment in a bridge; R142's both-pointers-at-base fact is stronger.
Pure static cycles preserve an offset; conflicting joins, growing stack
cycles, unknown retained callers and opaque effects must invalidate it.

Use full planned extents, including staged-argument slots, rather than adding
source parameter widths by hand. Keep planning independent of address facts;
any future frame-size reduction must recompute contexts from the final shared
layout before emitting addresses. R145 validates every slot width and whole
frame bound and leaves general pointer helpers unchanged. Word loads finish
with A low/NZ and X high; stores keep low/high order but can change temporary
A/Y clobbers. Audit each continuation, and preserve observer/public fallbacks.

Direct-entry proof must supply an incoming context the closed program can
actually create. R144's arbitrary SP+64 setup is unsuitable after specializing
private callee offsets. R145 obtains complete frame sizes from the planner,
checks real entry pointers in whole-main replay, varies actual arguments so
parent/callee slots cannot accidentally alias equal values, and separately
probes unknown frames at multiple FP offsets. The 945,780 cases, static cycles,
exact four-byte last-RAM-byte calls and seven VICE runs pass. Hardware/live/
written peaks remain distinct. See `SOFTWARE_STACK_KNOWN_FRAMES.md`.

When a map omits undeclared compatibility ZP policy, comparing two absent
`zero_page` fields proves nothing about physical aliases. R145 additionally
compares every resolved label below $0100 across the paired corpus. Preserve
those checks alongside declared maps and source/import hashes. Indicative
paired host timings also record the extra proof cost instead of treating
smaller target programs as evidence of faster host compilation.

A green targeted matrix still has a type domain. Further R145 probes expose
preexisting word comparisons that inspect only low bytes, declared word
returns emitted at inferred byte width, and missing signed-order rejection.
The old/new stack results match each other and disagree with static results.
Preserve those reproducers and fix the contracts before specializing their
remaining operands. See `SOFTWARE_STACK_WORD_TYPES_PLAN.md`.

R146 closes those word-type gaps. Plan comparisons from operand width and
returns from declared width, not the boolean or inferred result width. A
repair can legitimately enlarge private scratch and turn a too-small region
into a trap; retain before/after wrong-result observations rather than calling
the old code a faster equivalent. Use CMP for word comparisons in both decimal
modes. If PLA restores a pending low byte after a high mismatch, restore Z=0
without changing carry (`ORA #1`). Public word comparison/implicit/add frames
remain 6/1/4; only their code offsets change. The R146 report binds 3,001,917
independent cases and three VICE manifests. Next staging removal must compare
against this corrected baseline. See `SOFTWARE_STACK_WORD_TYPES.md`.

R147 removes stable private word comparison staging through a planner/emitter
selector that does not require a known FP. This avoids a frame-planning /
context-analysis cycle. High-first CMP then low-on-equality needs no pending
hardware value and works through relative FP when real call contexts conflict.
Keep effectful and mixed-width operands staged. Pair frames shrink 6 to 4,
literal frames 4 to 2; exact fits still need whole-frame guards. The original
corpus has little stack-word comparison work, so keep its unchanged cumulative
total separate from gains in later regression fixtures. See
`SOFTWARE_STACK_DIRECT_WORD_COMPARISONS.md`.

Measurement parsers must prove they parsed the producer's actual format.
R146's added low-symbol regex expected assignments while 64tass emitted
`al HEX .name`, silently comparing empty maps. The supplementary physical ZP
audit requires parsed labels and verifies 252 low-page symbols across 331
pairs. R147 uses that real format and keeps original frozen evidence intact.

R148 reuses the typed operand-byte emitter for proven absolute ADC/SBC and
page-literal high loads. General word scratch uses the same low/high carry
chain and final low load. Omitting LDY is safe only where every subsequent
consumer establishes its own Y; keep generic SP/pointer helpers separate.
Both decimal modes match A/word-X/full-P exactly over the ALU proof, while
binary oracles establish source results. Frame planning stays byte-identical;
five VICE plans and whole-main traces confirm active and written footprints.
See `SOFTWARE_STACK_ABSOLUTE_ARITHMETIC.md`.

Absolute/immediate high operands leave Y available to hold the low result.
The next candidate is a scoped TAY/TYA replacement for the low scratch
store/load, under the same private proof. Preserve frames first and measure
before attempting scratch-slot removal. Relative high operands still need Y.

R149 implements that bounded Y lifetime. A literal high operand is safe even
with conflicting FP; a slot needs a complete proven absolute word address.
Never leave a low result in Y across an LDY, indirect operand or call. Exact
A/word-X/full-P checks pass in both decimal modes for pure operations; nested
calls retain the binary pointer ABI. Written tails decrease without smaller
live frames, so report touched, active and reserved bytes separately. See
`SOFTWARE_STACK_WORD_Y_RESULT.md`.

Remove scratch only from FP-independent selections first. A word/literal can
always use Y under the private proof; a word-slot RHS may need the slot again
if new frame sizes break a previous numeric FP coincidence. Avoid using facts
computed from old layouts to certify their own deletion. A stronger symbolic
call-context proof could establish equality independent of frame sizes later.

For faster future native matrices, initialize ordinary frame RAM in one call
through the existing Peddle `load` API and a preallocated byte buffer. Its C++
implementation is bounded memcpy, and Image already uses it to load programs.
Keep resetting frame/prefix bytes on every case because CPU reset does not
reset RAM. Do not replace MMIO writes with raw loads in tests of I/O behavior.

R150 removes only FP-independent literal scratch. The emitter is unchanged;
the planner follows the same typed literal selection and strong private proof.
Real frames shrink, while general/word-slot staging remains available after
context offsets change. Use each compiler phase's own complete frame size in
native entry tests, rather than SP derived from the baseline for both phases.
The exact two-byte source traps before and passes after, with guards/canaries
checked through the whole program. See `SOFTWARE_STACK_LITERAL_SCRATCH.md`.

Refreshing calibration can reveal which progress a workload does not measure.
The frozen three static kernels reproduce R118 exactly through R150, despite
substantial recent private stack gains. Keep those histories separate. New
calling calibration must take runtime seeds and declare image bounds below
its RAM ports so legitimate private optimizations are available. An image
whose declared limit is $10000 treats many raw RAM reads as potential code
observers. Source-policy changes are a new profile, not compiler-only gains.
See `CALIBRATION_REFRESH_R150.md`.

R151 adds runtime-count calling workloads. A fixed 48-round nested recurrence
erases the seed after 16 doublings, so varying only that seed is weak evidence
of runtime-dependent work. Vary the loop count and use an algebraic independent
oracle. The expanded matrix shows gaps hidden by the older arithmetic/copy
family. All 18 rebuilt images reproduce; a repo-owned Peddle harness matches
2,191 prior controls exactly. See `CALLING_CALIBRATION_R151.md`.

Timing-boundary declarations affect optimizations. Explicit benchmark static
ABI policy triggers whole-program gates in several private passes. Controls
that omit only that declaration improve, but this is a source-policy change,
not a compiler gain. Preserve both and audit per-root requirements rather than
removing global guards blindly. Loop word-high work and parameter traffic
remain after the control. Separately, the current odd-factor kernel already
inlines every helper; its remaining cost is not call overhead.

R152 scopes only single-call leaf eligibility: explicit static entries remain
roots while other private static leaves can inline under the existing storage,
control and observer proofs. Keep non-static policies, configured stacks,
modules and placements gated. Four code bytes and one call depth disappear,
but static parameters still occupy their original frames. New calling samples
improve while all 338 older corpus PRGs match; report both facts rather than
mixing the newly introduced profile into the historical cumulative total.
See `PRIVATE_STATIC_LEAVES_R152.md`.

R153 found a prerequisite gate: accepting explicit static policies in fixed
load/store passes alone changes no actual source output while literal-pointer
lowering still rejects the program. Verify selected packets in real assembly.
When enabling that prerequisite, preserve an explicit root's pointer cells and
initializer stores, including the forwarded-low case where the old access
packet starts at the initializer. Direct accesses can improve without changing
its frame layout. Native verification seeds writable cells nonzero and checks
physical input dummy reads plus ordered writes in both decimal modes. Do not
call boundary-only cycle savings a loop-body improvement. See
`STATIC_ROOT_IO_R153.md`. VICE expected hex bytes use spaces (`ff 80`); an
unseparated word overflows the harness's byte parser before CPU comparison.

R154 borrows Y across a private return only after every exact incoming call
reaches a concrete overwrite, directly or through another private body with
no Y consumers and an unobserved return. Use monotone effect/demand summaries;
unknown/recursive effects do not establish a fact. Each new Y read is dominated
by its own TAY, so multiple replacements preserve the incoming-Y property.
Root returns remain live. Validate all entries: source ownership alone does not
exclude an unsectioned alias at the same PC or fallthrough from a prior scope.
Require terminal bodies and reject alternate entry paths before using a summary.
The entry-audit test failed before this guard; all final proofs were repeated.

Native tests should reach an actual protected boundary when internal register
clobbers are intentional. R154 checks full benchmark A/X/Y/P/SP, owned RAM,
ports and live caller stack over 811,008 pairs. Do not require private callee Y
to match at a point where its proven caller ignores it. Keep binary independent
oracles separate from decimal-mode differential behavior. The older matched
calibrations remain unchanged even though three differently shaped host
reduction fixtures improve. Record source profiles, not algorithm-name guesses.
The new call-graph proof adds a few milliseconds of Debug compile time on small
samples; raw host-cost dispersion and target runtime gains are separate evidence.
See `PRIVATE_RETURN_Y_R154.md`.

R155 narrows word induction work from the actual guard and canonical latch,
not merely the source counter type. A changing byte bound is safe; writes to
either counter byte or unproved entries/calls are not. Keep both allocated
bytes and initial high-zero stores. The high ADC establishes V=0, so replacing
the increment with INC alone is insufficient; CLV preserves that output before
the next guard. The header reestablishes A/C/N/Z, while X requires a separate
all-path demand proof. Mark all selected disappearing headers/latches removed
before querying X, so a backedge or nested plan cannot certify its own removal.

New effect-proof strictness must be opt-in when sharing an older analysis.
R155 requests closed source-only callees, preserved D and owned read footprints;
older loop hoisting retains its defaults. A full-byte indexed read requires
256 owned bytes, not merely a readable base somewhere in RAM. Unknown reads
can observe changed code/layout even when they cannot change the counter.
Use actual emitted numeric .byte arrays in tests; storage_model does not claim
object ownership for arbitrary .fill directives. Do not expand that contract
just to make a synthetic positive test pass.

Add new optimizer modules to src/root.zig's explicit test import list. Importing
the pass only through a pipeline can leave its tests undiscovered. Check the
executed test names/count, and disable the pass once to confirm positive tests
exercise it. Filtered host baselines use host_measurements plus explicit filter
completion checks; snapshot intentionally requires a full suite with all ABI
rows. R155 directly probes explicit static roots as well as outer benchmarks:
zero/255 counts, breaks, continues and nonzero fallback compare full returned
word/flags, nonzero frames and live caller stack. Keep D1 differential samples
distinct from binary source semantics. See `BYTE_BOUND_INDUCTION_R155.md`.
Derive cumulative membership from the original snapshot keys. The two improved
ABI fixtures belong to the original 321 even though the separately profiled
runtime-input calling family arrived in R151; names and recent profiling dates
do not establish when a fixture entered the size history.

R156 tracks byte-value IDs independently from memory locations. A store changes
the value of an overlapping cell without changing the old value already held
in a register. Copies can share an ID across multiple cells, and literal bytes
have canonical IDs. Invalidate aliases on writes and all facts at unknown
memory/control/mode/stack boundaries. Require full permanently visible frames;
RAM-under-ROM stores cannot prove a visible-ROM reload. Preserve stores and
frame shapes independently from forwarding loads. An unused arena reservation
does not create an actual software-stack frame; apply the real policy guard.

For redundant loads, mark the maximum tentative removal set before proving
N/Z dead. A later disappearing N/Z definition cannot justify an earlier
deletion. Restoring rejected loads adds kills and cannot weaken accepted proofs.
Transfer/literal substitutions preserve the same value and N/Z definition,
so they do not require a dead-flags assumption. Keep phase-specific old optimizer
tests independent and explicitly compose new late passes in their final-output
expectations. Full execution proof still covers the combined pipeline.

Additional D1 sampling can reveal nontermination in the saved source compiler.
The branching driver uses ADC for its byte latch; under D1 it cycles through
$00–$99 and cannot reach larger byte counts. Retain the execution-limit evidence,
state the excluded domain, and continue exhaustive valid binary tests. This is
outside the source D-clear ABI, not a reason to weaken binary coverage. Actual
R156 forwarding windows exhaust both modes because their rewrites are mode
independent. Synthetic windows place storage before code: the existing shrink
proof rejects a new literal origin after code begins, and a trailing empty code
label also fails its explicit-termination rule. Do not loosen those guards to
accommodate test layout.

R156's three smaller/slower fixtures retain their measured +8/+10/+1 cycle
costs. Independent source replays, including hit-count hooks, attribute all of
them to changed branch/indexed page penalties with unchanged structural buckets.
Keep those cases in the net history. Host compiler time is separate: available
value analysis adds roughly 4–6 ms on small Debug examples and about 5% on the
large tic-tac-toe control in these samples. Cache/reuse work remains measurable.
See `REGISTER_VALUES_R156.md` and the frozen native/layout/host-cost evidence.

R157 specializes the low-zero word operation under the existing source D-clear
ABI. CLC/SEC establishes the same high carry/borrow without ADC/SBC #0; the high
operation supplies final C/V and the low restore supplies N/Z. Keep the physical
save/restore byte and all scratch stores, which permits exact memory proof.
The direct stack slot/literal path already did this; the new stack target is a
general expression, including a returned call value and recursion. Do not infer
a gain in existing direct stack benchmarks when their actual images match.

Coordinate packet selection with later passes. Keeping carry before PHA/TXA
retains Y-save recognition. Extend the high-load bridge matcher for the shorter
packet too; otherwise the early saving can lose an existing late saving. Markers
belong before operand emission so they do not split the validated raw packet.
Preserve label namespaces and use no new counters when no control is needed.

Early emission needs its own observer proof. R157 caches source image checks,
but observesMovableImage alone does not reject arbitrary inline assembly;
explicitly detect AST InlineAsm, including nested blocks, before shortening.
Use inline_asm.referencesText's AST-specific callback rather than scanning all
source strings. Module/placement/observer fallbacks keep their prior output.
Do not treat binary arithmetic specialization as arbitrary D1 equivalence:
invalid BCD lows can change under ADC #0. Exhaust D0 with independent oracles;
state the separate valid-low/control D1 domain precisely.

Bare benchmark entry bypasses application startup. When expanding the native
runner from static to software-stack cases, initialize actual SP/FP ZP cells
to the declared arena first. R157's initial old/new stack runs agreed but both
failed the independent result oracle; the missing setup was corrected and all
twelve profiles rerun. Distinguish that harness failure from a compiler mismatch.
Use unique profile+compiler+workload log names so static and stack evidence
cannot overwrite one another. Named ZP equates may be absent from VICE label
output; bind them from the hashed actual assembly/configuration instead.

The ad hoc VICE probe's unformatted `p.*=value` was valid Zig syntax but rejected
by the current subset lowerer. Formatter-style `p.* = value` compiled. This is
a separate parser coverage gap, not an intended new language restriction;
optimizer work retained the existing diagnostic rather than broadening syntax.
See `WORD_LOW_ZERO_R157.md` for source, complete native scopes and both C64 plans.


R158 specializes a literal operand after a nontrivial stack expression, rather
than storing that literal into compiler math scratch and fetching it again.
Evaluate the ordinary operand once; a pure literal may commute across addition,
but literal-LHS subtraction retains staging. Reuse the existing private-frame/
image proof and the physical-stack no-observer proof together: removing pending
PHA/PLA traffic also changes inactive page-one bytes, so software-frame ownership
alone is insufficient. Byte, widened, nested and recursive recipes share this
selection. Keep frame planning unchanged for the first increment.

Preserve the old Y result at this phase. Absolute word scratch returned its low
result in Y; relative scratch returned the low scratch offset. The latter needs
PHA/TXA/LDY/immediate/TAX/PLA. Byte relative arithmetic also restores that offset.
Do not extrapolate the absolute recipe to unknown FP. Low-zero omission uses the
existing D-clear ABI; no arbitrary decimal equivalence is claimed.

Bind native scratch exceptions to independent source frame plans, selected owner/
offset/width markers and actual entry activation traces. After a frame pops, only
its selected math-scratch bytes may differ. Frame reuse replaces every byte role;
parameter, local and saved-FP link bytes are never inherited scratch exceptions.
Protect active caller prefixes and require software state to restore at return.
Never mask a whole software arena just because it is private. R158 retains all
frame layouts, parameter/local writes, reservations and resident storage shapes.

Bare static wrappers that create a compact stack frame can leave FP at their
entry SP. For arbitrary software-prefix tests, initialize both SP and FP at that
prefix top, with a zero-sized current frame; initialize the active prefix below
it with protected canaries. An initial FP at the arena base incorrectly demanded
a restoration contract those wrappers do not have. The failed harness log is
retained separately and every final native proof uses the corrected context.
The first native source also attempted a u16-to-u8 @as narrowing rejected by the
existing language. Byte wrappers now take u8 directly. Their 65,536 seeded calls
exhaust 256 byte arguments with varied register/neighbor canaries; they are not
65,536 distinct byte values. No language broadening was part of this pass.

Keep benchmark source families distinct. The new expression-chain static/stack
pair shares the old leaf oracle but changes the source expression shape. Its
R157/R158 pair measures the actual compiler gain; it does not replace the older
leaf row or create a claim of gains in the twelve unchanged primary/default
images. Frozen sources use first-class memory and callconv artifacts. See
STACK_LITERAL_EXPRESSIONS_R158.md and the saved per-family measurements.

Initialize native input storage according to the actual wrapper parameter width.
A generic two-byte preamble for a u8 parameter can touch the next function's
unexecuted code byte when static frames are emitted inline. The final R158
native supplement writes exactly one byte for byte wrappers and reruns every
proof with identical costs/state/exception counts. Preserve the first report
and add a bound supplement; do not silently replace frozen evidence or count
both equivalent runs as distinct coverage.

R159 makes general literal scratch allocation follow the same operand selection
and software-frame/image/physical-stack proof as emission. Carry the relative
recipe's result offset as a value in FrameLayout, not an allocated ghost cell.
The immediate operation accesses no scratch; its ordinary operand independently
reserves any needed nested storage. Slot-plus-slot word arithmetic still keeps
one byte. Do not require a removed full-width slot merely to select an operation
that never reads it. Keep params/locals and protected public/observer layouts.

Frame reductions can change *equality* of incoming callee addresses, not just
subtract a constant from each address. In the unchanged mixed-helper proof,
R159's word callers shrink except literal-LHS subtraction. Their shared identity
callee loses its old common absolute FP and adds eight cycles to six known word
wrapper paths. The byte callers conversely acquire a common FP and save three
cycles. Preserve the tradeoff; the next measured target is immediate reverse
subtraction, with full carry/overflow/low-NZ and ordinary-operand-once proof.
The original twelve profiles and all older corpus size/timing rows stay stable.

For changing layouts, compare software storage by source slot and activation
lifetime. Independently run saved/current source planners, check actual frame
bounds at every callee entry and verify each saved-FP link. Compare parameters
at entry, all writes to live source slots, initialized source values at return,
declared return values and activation order. Every arena write must belong to
an actually activated frame or its verified link. Permit final differences only
at actually written, finally dead owned bytes, protecting untouched arena bytes
and active caller prefixes. Full ordinary RAM outside images/inactive hardware
stack, final A/X/Y/P/SP and restored software state remain exact. R159's fourteen
benchmark profiles retain exact final arena contents too, despite the one-byte
expression frame reduction. Do not generalize this to an arbitrary arena mask.

Zero-byte frames need two distinct label checks. had_reservation already keeps
main's former prologue ID, but static-to-stack call sites must also reserve the
old guard counter slot when a check disappears. Handle known-base and dynamic
callers. The first new label test only checked the empty layout and marker; it
did not prove its title. The strengthened test adds an opaque test hit, checks
that guard zero disappeared and that the following guard still has ID one. It
failed before the two call-site counter fixes and passes after. Deleted guards
may lose their own labels; surviving source/helper/guard labels retain names and
order. Preserve intermediate compiler pins and rerun final verification after
such a production edit, even when the machine bytes are expected to match.

R160 specializes K-value as K+~value+1 under the existing D-clear ABI. SEC
establishes the +1 and EOR preserves carry into the high ADC. Do not apply the
R157 zero-low omission to this packet: even literal low zero needs ADC after
complementing the ordinary operand. Share selection/planning, evaluate the
ordinary RHS once and keep the full no-observer/public guards. Byte fallback
always used relative math and left Y at its offset, including known FP; preserve
that explicitly. Word known/relative recipes have distinct Y conventions.

Check flags at the actual callee return before cleanup. R159's broad wrapper
proof strongly checked final machine/source state, but caller frame cleanup can
replace C/V. R160's actual emitted primitive callees therefore add independent
integer and C/borrow, high-V and low-N/Z oracles across all word inputs, byte/
widening domains, absolute/relative FP, page crossings and seeded status/stack
contexts. Only independently owned old math-slot writes may differ. Parameters,
ordinary RAM, unmodified flags and live caller stack remain exact; new primitive
callees may write no software-arena bytes. No arbitrary D1 guarantee is claimed.

The first relative reverse packet passed value/flag/RAM comparisons but failed
hardware peak 0 → 1 for a simple RHS. Literal-left staging already avoided pending
hardware saves in that shape. Keep the low result in Y through the high operation,
then TYA/LDY offset/ORA #0 to restore the old Y and low N/Z without touching C/V.
This avoids the hardware byte and is one cycle faster than the draft PHA/PLA
packet, at two more code bytes relative to the draft. It remains smaller/faster
than the saved staged compiler. Preserve the rejected draft compiler/logs and
its direct replay; do not relax a verification invariant to turn it green.

The unchanged R159 mixed-helper source confirms the planned context recovery:
the last word caller now shrinks, so identity regains a shared absolute FP.
Five affected word wrappers recover eight cycles; the reverse-subtract wrapper
saves 38, including its own staging removal. Both original benchmark conventions
and separate source families remain controls. R160 also verifies recursive odd/
even subtraction and initialized locals across moving frames. See
STACK_REVERSE_LITERAL_R160.md and the frozen round160 reports.


Distinguish moving a whole frame onto another page from actually crossing an
indexed page boundary. R160's original raw FP placements C8F9/C900/C978/C9BA
exercise different frame pages, but their tiny parameter/math offsets do not
straddle a page. Add C8FD/C8FE/C8FF explicitly for parameter-high and old math
reads. The same immutable images pass 1,658,880 more value/flag/ownership pairs;
extra indexed read penalties increase the measured saving. Keep this supplement
separate from the frozen original report and count the distinct added contexts
once. Larger recursive frames already exercise different crossings, but cannot
substitute for raw ALU flags that their cleanup may overwrite.


## R161: private arena disjointness and allocated versus written bytes

A stack policy need not defeat a resident-counter proof. Certify actual fixed
one-byte C000-D000 operands and uniquely bound SP/FP fields separately from
unknown indirect pointees. Require ordinary resident source bounds, a private
whole-source/physical-image guard and the final image shrink audit. Reuse an
optional analysis domain so unrelated loop consumers keep old semantics.
Actual emitted policies matter; unused arena metadata is not a memory effect.

Written high-water is not allocated frame size. The original stack leaf writes
six bytes but allocates seven; the exact-fit C8FD/E0 and CFF9/F7 tests must use
seven. A six-byte arena correctly retains overflow fallback, so the initial
VICE setup was rejected by the selection assertion before launching. Verify
actual planned frames when selecting exact-fit capacities. A header comment
can separate a label from its retained X-zero load; test the real emitted
packet. R161 source-role proof has zero final dead-frame byte differences and
1,114,112 paired inputs. See `MIXED_INDUCTION_R161.md` and immutable reports.


## R162: private byte identities and a precise runtime trap exception

A fixed private software arena can join available-value analysis without making
up symbolic storage frames. Use distinct owned-location/numeric-byte keys and
prove whole symbolic frames disjoint before mixed key kinds imply non-aliasing.
Preserve memory facts only through classified effects; unknown/indirect memory,
calls, control and stack/mode operations still clear facts. Keep every store
and require maximally removed-set N/Z proof for deleted loads.

The original nested profile needs the canonical overflow packet accepted by
its image audit. Reuse branch_layout's complete runtime-only BRK/self-jump
recognizer through an opt-in control/operand audit. Do not globally allow BRK
or change older optimizer consumers. Verify exact-fit and overflow separately;
stopping at trap entry is not a claim about the KERNAL BRK handler's displayed
PC or timing after code moves.

Compare raw callee A/X/Y/P/SP at actual entry and RTS as well as typed live
source roles. Caller cleanup can otherwise hide flag defects. R162's 4,530,176
pairs have zero dead-frame byte differences. Code shrink still shifts branch
pages: two smaller fixtures gain exactly three cycles each; independent traces
show only branch-page penalties change. Preserve those costs in history. See
STACK_REGISTER_VALUES_R162.md and immutable optimization/round162-* reports.


## R163: emitted stack-pointer proof and the actual guard stage

Do not certify a pointee from the SP/FP name or source frame metadata. Start
unknown at actual main, track byte constants and binary CPU flags through
emitted stores, arithmetic, links and call returns, and intersect constants at
joins. A permission belongs to one exact indirect instruction in one immutable
assembly. Unknown indices, aliases/effects, recursion and resource exhaustion
retain fallback. Re-prove after changing raw lines. Keep ordinary resident
storage and physical arena/ZP aliases separate. R163 uses finite constant
analysis with an explicit work/cell budget, not sampled loop execution.

A runtime BRK disables the earlier general branch shortener. The nested loop
therefore reaches induction as BCC-body/JMP-done, before final stack-aware
shortening. Match that exact guard as well as BCS-done, with its one legal
header/body edge. Use the real pipeline checkpoint in tests; raw emission is
not always the pass's actual input. Units read the first-class benchmark from
the project root; @embedFile cannot escape the Zig module root. The frozen
R162 pass rejects all three new positive cases at the corrected stage.

R163 keeps frame/arena/ZP/hardware allocations and both counter bytes while
saving 22 bytes / 5.18% in the original nested stack profile. The added mixed-
caller proof forces ambiguous FP and checks four live caller prefixes; all
4,808,704 native pairs have exact raw callee state and zero dead-frame byte
differences. Insufficient-arena images stay byte-identical; boundary verifiers
must assert fallback rather than require every image to shrink. See
STACK_POINTER_INDUCTION_R163.md and immutable optimization/round163-*.


## R164: capacity safety and dead CPU outputs are separate proofs

Aggregate SP bounds at each actual instruction over every reached context.
Unknown bytes poison bounds and unvisited code never qualifies. Check
minSP >= base and maxSP + required <= end with wide, nonwrapping arithmetic;
source frame size or one safe caller is insufficient. A trapping context must
not be forgotten when a later safe caller reaches the same guard.

The canonical nonzero-low limit has an extra BCC after low-byte BEQ. Without
it an original packet can trap even when the mathematical sum fits. Match both
real compiler forms strictly; test equality, one spare byte and the missing
branch. Guard IDs may have no digits in malformed input, so validate length
before slicing. Keep labels and reject external overflow/interior entries.

Even a safe check can define A/X/C/N/Z/V used later. Use the final ok-label
query and maximally removed candidate set; preserve live stores, carry uses
and PHP. Every frame/link/pointer store remains. R164's 4,947,968 pairs have
exact raw callee state and zero dead-frame byte differences. Update old exact-
fit expectations using the real pre-pass checkpoint plus final elision/store/
label assertions, not by dropping the combined-size assertion. Name placement
artifacts with capacity as well as base/ZP to avoid overwriting evidence.
See STACK_GUARD_ELISION_R164.md and immutable optimization/round164-*.


## R165: exact private indirect accesses and Y demand

Fixed SP/FP indirect-Y accesses now specialize only when immutable emitted-byte
facts agree on one effective address in every reached context. Every store and
frame remains. Absolute operands grow one byte each, so a block must pay for
them with proved dead LDY/INY/DEY setup. Restore demanded setup in reverse order
to a fixed point: INY/DEY read Y, and restoring one can expose earlier demand.
Rejecting a growing successor restores indirect Y reads, requiring fresh CFG
proofs in predecessor blocks. Never reuse raw-line certificates across rewrites.
Original stack branch/nested improve 2.14%/6.96%, save 1/4 bytes; static and leaf
controls match. Of 344 corpus pairs, nine shrink fifty total bytes and twelve
change timing, net -2,142 cycles. A 23-byte smaller word comparison is +129 cycles:
independent stepping shows -126 instruction/indexed cycles plus +255 branch-page
penalties. Keep that tradeoff visible. RAM/arena/ZP/stack footprints match.
1,137 units, fourteen report tests, full host, 74 sections, 4,947,968 native pairs,
twelve boundary pairs and focused two-step VICE pass. Public/module 103 PRGs /
818 sidecars match. Compile-time overhead on affected small inputs is 12–17%;
static/large controls mostly match. Full scope, raw logs, immutable reports and
next pointer-arithmetic target: [STACK_FIXED_ACCESS_R165.md](STACK_FIXED_ACCESS_R165.md).


## R166: constant private SP/FP updates

The late emitted-byte proof now records FP bounds separately from SP bounds.
Match only the exact seven-instruction low/high ADC/SBC SP-update packet with
consistent carry setup, source pointer and stores. Require one incoming value
across all actual contexts and a nonwrapping result inside the arena, including
its one-past end. Replace with immediate loads while keeping both pointer stores.
Preserve A/high N/Z and demanded C/V explicitly; live true V retains arithmetic.
Private source/image/physical/public/module audits and the D-clear ABI remain.
Original nested stack saves thirteen bytes / 214,080 cycles (4.67%) over R165;
other original static/stack profiles and all memory/stack footprints match.
Fourteen of 344 corpus pairs shrink/run faster, net -486 bytes / -2,213 cycles.
The R165 word-comparison regression recovers 288 cycles: independent stepping
shows -32 instruction and -256 branch-page cycles. Keep its earlier +129 record.
Eight focused units cover flags, low carry and actual low-byte subtraction
borrow, exact fit, malformed/unknown/mixed/observer fallbacks. Full gates and
source-role native proof scope are in
[STACK_POINTER_CONSTANTS_R166.md](STACK_POINTER_CONSTANTS_R166.md).
Next target constant SP/FP byte reloads in remaining save/copy/restore packets,
with exact A/X/Y/NZ and every store retained. Low-byte agreement needs a singleton
word bound; equal min/max low bytes alone do not prove agreement across pages.
High-byte agreement can follow from minimum and maximum lying in one page.
Never reuse certificates after changed assembly. Unused canonical trap pruning
is a separate size target once source/interface/reference checks justify it.


## R167: agreed pointer bytes and caller-context proof

One immutable late-stage certificate now plans pointer packets and SP/FP byte
loads together. Singleton bounds prove both bytes; min/max in one page prove
high only. Equal low endpoints across pages are insufficient. Keep exact
register/NZ outputs, all stores, frame/map/label addresses and instruction widths.
Stack branch/leaf/nested improve 1.46%/1.27%/1.47%; expression stack 1.51%; static
controls match. 28/344 corpus pairs save 1,716 cycles with unchanged sizes and
instruction counts. Leaf/expression timed ZP coverage falls six → four bytes;
all six lifecycle fields and reservations remain, with unchanged other memory.
An initial native failure injected a private root at uncreated prefix seven.
Original source main/relay creates zero/four, independently derived from frame
plus saved link and observed in eight real-main pairs. Preserve the failed log,
keep unchanged private sources at actual contexts, and retain all arbitrary
zero/seven/127/193 public cases in separate byte-identical exported variants.
No public caller case was dropped. Interprocedural specialization makes native
entry reachability part of the test contract. Do not weaken a real source or
exported ABI failure to fit an optimizer. The strengthened suite passes
5,218,304 native pairs, eight original-main pairs, twelve boundary pairs comparing
all terminal registers/non-code bytes, 1,151 units, full host/74 sections and VICE.
Nested host cost stays near baseline through proof sharing; branch/leaf/expression
host builds cost about 8–9% more. Full evidence and the next word reload/self-add
packet targets: [STACK_POINTER_LOADS_R167.md](STACK_POINTER_LOADS_R167.md).


## R168: word additions, shifts and actual timing

Commute the complete stored-word/other-word/add packet to retain A/X, preserving
both stores and exact final registers/C/V/low-NZ. Validate ordinary owned static
RAM, private arena adjacency or literal source words; unknown/indexed/MMIO/ROM
operands decline. Self-add can use ASL/ROL only with final V dead. Mark all
candidate ADC V definitions removed first, then restore rejected packets in
reverse order; retained later ADCs can kill earlier V without circular proofs.
Static/stack nested improve 9.89%/6.96% and lose 22 bytes; leaf 6.29%/5.13% and
lose six. Four corpus pairs save forty bytes / 1,871 cycles. All stores, source
frames, allocated/reserved/written RAM/ZP and hardware peaks match. Loaded code
is smaller. Stack nested now adds one exit-branch page cycle per call versus
28 saved per iteration; zero-count cases are +1. Retain the initial strict
native-minimum failure and six/eighteen independent benchmark/placement traces.
7,577,600 paired Peddle checks pass: 5,218,304 real compiler/source-role pairs
plus 2,359,296 raw instruction pairs with independent result/C/V/low-NZ oracles.
1,159 units, full host/74 sections, eight main/twelve boundaries and VICE pass.
Whole-program comparisons normalize moved image/data addresses by sections and
only actual JSR return-byte cells by call event; PHA/PHP overwrites restore exact
data comparison. No scalar is guessed to be a code pointer. Module 103 PRGs /
818 sidecars match. Raw logs, immutable evidence, host costs and next constant-
private-byte target: [WORD_ADD_PACKETS_R168.md](WORD_ADD_PACKETS_R168.md).
When forwarding a known high byte, preserve eligibility of mixed literal/RAM
source words in this matcher. Later private-local DSE needs source-use/alias
proof and verification exceptions tied specifically to proved dead stores.


## R169: private byte values and meaningful runtime probes

Optional per-load byte agreement in the existing interpreter forwards private
arena absolute/certified indirect loads. Unknown values poison facts, all actual
contexts agree, Y setup/stores/flags/layout remain, and public/observer fallbacks
stay. Mixed immediate/ordinary word halves preserve R168 commutation; indexed
halves are unsafe because the old LDX can change the old low load's address.
Nested stack saves five bytes / 107,040 cycles (2.67%); other original profiles
match. Corpus 24/344 saves 287 bytes / 1,391 cycles; original 321 cumulative
R137–169 saves 3,716 bytes / 59,228 cycles. Memory/stack reservations match.
1,166 units, full host/74 sections, 11,915,264 source-plus-primitive Peddle pairs,
sixteen original-main/twelve boundaries, six timing traces and VICE pass.
Private fixed source arguments may specialize: keep original sources/main tests,
add separate runtime-input variants for exhaustive private data probes, and keep
all original arbitrary-prefix exported controls byte-identical. Two zero-count
boundary variants add exactly one branch-page cycle, independently traced;
keep failed timing logs. See [ARENA_LOAD_VALUES_R169.md](ARENA_LOAD_VALUES_R169.md).
Next apply the value engine to ordinary managed static cells without an arena.


## R170: managed values without a fictional software stack

The existing unknown-main-entry byte engine now handles managed static cells
with optional arena/SP/FP. Numeric accesses into conservative symbolic frame
bounds decline. Narrow known-index absolute external RAM reads can be traversed
without folding/removing them; unknown indices, ZP/address wrap, MMIO and forced
byte syntax decline. Public/module/source/image/physical guards remain. Every
store, source frame, reservation and register/status output stays exact.
Static nested saves two bytes / 42,816 cycles (1.57%); stack driver controls
save 4–6 bytes and 8–12 cycles/call. 45/344 corpus images save 525 bytes / 1,439
cycles; original 321 R137–170 cumulative saves 4,196 bytes / 60,562 cycles.
1,172 units, full host/74 sections, 11,915,264 source-plus-word Peddle pairs,
sixteen original-main/twelve boundaries/twelve timing traces and VICE pass.
No measured timing/size growth; 103 module PRGs/818 sidecars match. Host static
compile medians cost roughly 5–6% more; retain raw samples and uncertainty.
Earlier backend tests keep direct pass/label proofs and update only later phase
composition or exact known-byte expectations. All original benchmark sources,
runtime-input probes and arbitrary exported prefixes remain. See
[MANAGED_LOAD_VALUES_R170.md](MANAGED_LOAD_VALUES_R170.md).
Next target dead private local stores with ownership/read/alias certificates and
logical source-state proof, keeping parameters/links/public slots and allocations.


## R171: write-only locals need logical value proof

Remove only plain writes to complete unread typed private static locals. Keep
all producers, CPU outputs/flags, allocations, parameters/links/returns and
public/module/observer/coalesced-alias fallbacks. General numeric effective-
address bounds do not grant private arena membership. AST plans plus real owned
storage prove identity; one alias label is enough to retain the object.
Primary static nested improves 15.93%, losing thirty bytes; leaf 6.72%, losing
six. Default static nested gets only six bytes / 3.12%; stack/expression images
match. Corpus28/344 saves 372 bytes / 876 cycles; original321 R137–171 cumulative
saves 4,568 bytes / 61,438 cycles. Working RAM/arena/ZP/stack reservations match;
primary leaf/nested timed resident write coverage falls 24→22 / 34→28 bytes.
Compare actual old stores with actual new register values using zero-byte test
labels, exact source assignments and logical values at JSR/RTS. Keep all other
RAM exact. Marker PCs can alias following branch labels: use source target
order to skip bypassed events. Mutations must fail even when result/CPU/I/O match.
1,179 units, full host/74 sections, 12,263,424 positive paired executions
(including explicitly overlapping stronger replays), sixteen main/twelve
boundaries/fifteen timing traces and VICE pass. No new timing/size regression;
103 module PRGs / 818 sidecars match. Host compile cost rises; raw samples stay.
The history SHA audit caught owner/function names overwriting case filenames;
keep case ids independent and rerun affected proofs, not just their reports.
See [PRIVATE_LOCAL_STORES_R171.md](PRIVATE_LOCAL_STORES_R171.md). Next apply the
proof to private arena locals using exact FP/active ownership and retain
parameters, saved links, scratch and allocations. Architectural reads and 6502
dummy RAM bus reads must be distinguished when extending dynamic read checks.


## R172: private arena stores need active ownership and precise last writers

Fixed numeric addresses alone do not establish a source local. Use actual
source FrameLayout, scalar width/offset, code owner, singleton entry/per-store
FP, full entry SP allocation and global retained read/write exclusion. Unknown
or mixed contexts, public/module/placement/physical observers and foreign
writers retain stores. Keep all producers, parameters, links, scratch and
allocations. Main entry FP is unknown before boot initialization.
Primary stack leaf loses six bytes / 5.42% cycles; nested thirty / 11.00%.
Written high-water falls 6→4 / 19→17; allocated 7/20 and reserved 256 remain.
Static/default-expression controls match; default stack gains match primary.
Corpus four/344 saves sixty bytes / 2,464 cycles without regressions. Original
321-program R137–172 cumulative saves 4,616 bytes / 63,886 cycles.
The symmetric verifier accepts existing virtual static assignments in both
phases. Independently planned typed locals bind each new arena event to the
actual active activation/FP/slot. Ordered source assignments, initialized locals,
returns and every raw JSR/RTS state agree. Check architectural effective reads,
not wrong-page or store dummy bus reads. An allowed final arena difference
requires the specific old physical last selected write and equal new logical
assignment including activation. Virtual events never count as physical writes;
every unselected inactive arena byte stays exact. Full-main/overflow traces
preserve that rule and normalize only actual JSR return cells. Corruption must
fail even when result/register/call/I/O checks pass; a wrong frame binding must
fail ownership. The current pass pays roughly 5–8% host wall-time on small stack
examples in local alternating samples; retain those costs alongside target gains.
See PRIVATE_ARENA_STORES_R172.md. Next distinguish elided logical source cells
from allocations before reclaiming dead static storage. Removing producers
later requires deliberate marker/value semantics, not stale register snapshots.


## R173: logical cells and allocations are different facts

Reclaim only an exact canonical byte/word declaration after re-proving the entire
unread-private-local ownership, footprint and observer certificate. Preserve all
source computations/assignments, parameters, returns, scratch and arena frames.
Delete the assembler symbol as well as the bytes; a virtual local must not alias
the next live object. Validate old source inventory, unique object extent and
canonical data; new symbol absence, all retained declarations and every compacted
label address are independent gates. Compare each retained resident byte through
exact relocation spans. Old allocated write-only cells remain canaries; logical
source values remain independently compared. Keep all ordinary/arena checks.
Primary static leaf loses two bytes / working RAM 25→23, nested six / 35→29;
default static nested loses two / 29→27. Benchmark cycles and stack/expression
profiles match. Corpus28/344 saves98 bytes across75 allocations; one favorable
branch page saves a cycle, independently accounted for through all eleven
intercepted hook JSR/RTS pairs. Original321 R137–173 totals -4,714B/-63,887cy.
Seven new units bring the total to1,193 plus14 report tests. An old boolean
pipeline-composition test needed the new storage stage; keep the unconditional
label check on the boolean pass and permit final removal only of real recorded
scalar declarations, preserving control/helper labels. Five assignment/geometry
corruptions detect false proof even with unchanged results. Do not edit a
running verifier and claim its later source hash; discard/rerun affected work.
This round repeats whole-compiler source/ABI checks, without claiming unchanged
raw arithmetic proofs as fresh execution. Host compile wall times are roughly
flat in the small benchmark controls under the retained alternating protocol.
Next try known-zero-high word shift specialization with C/NZ liveness, exact
A/X/Y/source assignments and independent scratch label namespace. See
PRIVATE_STATIC_STORAGE_R173.md and NEXT_FEATURE_PLAN.md.


## R174: zero high facts need flag demand and exact source events

Specialize only ASL/TAY/TXA/ROL/TAX/TYA with a surviving local LDX #0 fact and
C/N/Z dead through every CFG continuation. ASL/TAY/BCC/INX keeps A/X/Y, V/D/I/SP
and all memory/assignment events. Invalidate X at labels/calls/writes/unknown
boundaries. Reject interior source/debug events and entries. Mark disappearing
flag definitions before proving overlapping candidates; retain all raw outputs
at calls/returns. Independent reaching-definition/CFG/instruction audits and
source assignments detect false proof, including equal-result/raw-ABI mutations.
Nested static316B/2,208,565cy and stack410B/3,413,488cy each save1B/51,488cy;
default nested has the same cycle gain, all other profiles and RAM costs match.
Gain per source count is4*count+min(count,128), independently classified into
removed operations and new BCC/INX. Corpus2/344 saves4B/255cy, no regressions;
original321 R137–174 cumulative -4,718B/-64,142cy. 1,202 units +14 report tests,
full host/74 sections, VICE and raw/source/main/boundary proofs pass.
Fresh source pairs557,056; exact-image transfer domains5,840,896 (not new runs).
Require image, assembly, symbols, planner and entry/input protocol identity plus
archived SHA checks before inheriting a prior integer oracle. Raw production
packet tests add41,943,040 fresh pairs incl20,971,520 D-set shifts; source ABI
remains D-clear. Public actual-source control adds65,536 fresh pairs and stays
unchanged because it uses PHA/PLA. Do not claim the Y packet optimizes that form.
Next keep PHA/PLA and specialize only the high-register bridge: same6B geometry,
all actual temporary stack memory/SP effects exact, possible2–3cy gain and only
C liveness required because PLA restores NZ. Later low-A facts may remove even
more while keeping flags exact. No inactive-stack mask is needed for this first
extension. Preserving memory events can be both simpler and broader than asking
for a larger deletion before the ownership proof exists.
Transfer-helper follow-up: an R175 reference log may already have binary_oracles0
with reused_binary_oracles set. Preserve that inherited count and provenance;
do not pretend it was freshly executed. Current R174 transfers all refer to
fresh R173 rows. See ZERO_HIGH_SHIFTS_R174.md and NEXT_FEATURE_PLAN.md.


R175: exported static byte-widening emits PHA/PLA, not necessarily the Y-packet.
Retain both physical stack operations and replace only TXA/ROL/TAX by BCC/INX
when local X=0 and C dies on every path; PLA restores N/Z. Separate scratch
counters preserve earlier Y names. Public stack-to-static source bridges need
typed ownership for their two saved-FP bytes; certify exact push/pop packets,
AST calling policy and actual JSR PC. Compare all HW bytes and ordered bus
accesses; never introduce a generic inactive-stack/arena mask. Observe software
allocation high-water only after both pointer bytes are written. Equal planner
sources/common inputs justify one actual AST inventory plus explicit equivalence
record. Distinguish this and old identical-image oracle transfers from fresh
execution. See STACK_PRESERVING_SHIFTS_R175.md.


R176: adjacent owned scratch store/reload deletion is valid for public arbitrary
inputs without caller specialization, but requires genuine map-owned ordinary
RAM and removal-aware all-path dead NZ. Keep the store/allocation. For moved
code, normalize only actual JSR pushes after checking raw PC+2 bytes and stack
addresses; all non-JSR writes clear identity. Compare every HW byte and ordered
access. Extra PHP/PLP can preserve result/raw ABI while changing physical stack
history, so retain that negative. Protocol fixtures must call configure() before
write callbacks (default cellAt[] zero is not an empty metadata plan); keep
large Probe instances on the heap. See SCRATCH_RELOADS_R176.md.


R177: actual runtime widened masks emit PHA/TXA/AND0/TAX/PLA. A bound learned
from low AND must survive that entire kept bridge to optimize normal source;
recognizing only a hypothetical AND/ASL adjacency misses it. Match exact ops,
no interior source event/entry, and retain every stack operation. X0 plus A<128
lets ASL/TAY or ASL/PHA/PLA preserve live C/N/Z exactly. New bridge facts must not
consume old general scratch serials; keep a separate bounded-only fact. Remove
only obsolete optimizer labels. Current bound recovery requires input X0, but
AND0/TAX itself can prove output X0 for unknown input: broaden separately from
arithmetic deletion, which needs known-zero input X. See BOUNDED_SHIFTS_R177.md.


R178: input-X0 and output-X0 are distinct facts. Only proven incoming zero
allows deleting TXA/AND0/TAX; any intact canonical mask bridge establishes output
zero even for unknown input. Retain PHA/PLA and exact flags, and apply cleanup
after bound analysis. Source word fixtures expose this distinction. Historical
corpus/original14 profiles are unchanged, despite new helper gains. Use actual
PC/opcode profiles to choose next work: static leaf's already-inlined input
parameter still has two unread stores (8cy/iteration). Preserve typed source
parameter publications at caller setup, public interfaces and physical-observer
fallback if pruning them. Nested caller ends TXA, so A is0, not the input low
byte; do not invent an AX argument promise. See ZERO_HIGH_MASKS_R178.md.

The 2026-12-08 analysis rebuilt the working source at executable SHA
e3b535961d8a7f8eb4a3e9e2a93b514dcd6aa5cd712e0c990668b2aa9190dd10.
The original Sidetris source reproduces the R82 image and six operation timings.
Its two CHROUT assembly wrappers cause branch_layout.parseInternal to return an
incomplete analysis for the entire image. Consumers of that shared analysis
therefore have limited application coverage even after their local rewrites
improve. A diagnostic replacement with existing library calls saves 939 PRG
bytes and 18.0% of redraw cycles while passing 1,740 native game assertions.
The original, wrapper-adapted and tuned native images each passed a fresh
110-step VICE gameplay/lifecycle plan.
Future work should measure optimizer eligibility on full applications and model
known calls or explicit assembly effects before broadening those guards. Retain
original-source controls alongside adapted and tuned sources. The six refreshed
benchmark families have independent input/output checks and differing zero-page
budgets. Preserve those distinctions when interpreting compiler rankings or
forecasting remaining effort. Evidence is in optimization/analysis-2026-12-08.json.


R179: a fully inlined private helper can retain write-only parameter backing
cells after all actual reads disappear. Reuse the complete local DSE/alias proof,
but identify params through typed frame slots and genuine inline-site ownership.
A parameter event belongs to real caller setup, not a fictitious callee local.
Explicit callconv policies are reachability roots even for private source funcs;
do not erase their interfaces. Keep complete per-byte publications and reclaim
only exact canonical objects. Source frontend inventory must resolve imports;
a test-only appended CLI entry can invoke its actual private loader without
changing production API visibility. Parameter catalogs use unique temporary
modules; frame-layout before/after drivers still require serial execution.
Count duplicate strong-hardware executions separately from unique input domains.
All three changed original profiles save exactly8cy/iteration; no page effect.
See PRIVATE_INLINE_PARAMETERS_R179.md and immutable round179 records.


R180: entry-byte equality is a real all-caller property, not an ABI promise.
Backward caller facts plus removal-aware dead NZ permit first-load deletion
while retaining all stores/allocations/call states. Independent forward value
numbers, actual frontend roots and full source/HW proofs agree. Default static
metadata is neutral; explicit function ABI roots deliberately retain their load.
Compare complete phase-specific source protocols when reusing an old oracle:
project the saved AFTER addresses, cell identities/virtual flags, frame slots,
source event order, controls, calls and bridges. Image/header identity alone is
insufficient. Six deliberate stale protocols now fail before transfer.
Source image capacity may include fixed IO that is outside the real PRG.
Use exact before/after payload extents in complete frontend observer queries;
check against actual maps and reject wrong bounds or real image/stack observers.
Do not hide a legal optimization behind an overly broad verification interval.
Actual profiles now expose three branch-arm LDX high-parameter reloads, one per
call; all paths preserve incoming X. Extending entry facts through CFG paths
needs complete predecessors, alternate-entry/backedge guards and dead NZ.
See PRIVATE_ENTRY_LOADS_R180.md and immutable round180 evidence.

R180 verification throughput follow-up: repeated zig-run inventories embed each
source/output path and pay host frontend compilation per pair. A batch host
inventory tool could compile once and emit identical independent records for
all inputs. Prove JSON and complete serialized source protocols equal to R180
before transferring oracles; preserve the actual execution/dependency evidence
and do not fabricate after-generator logs. Keep the existing direct-parser frame
route distinct from complete-loader parameter/observer facts unless intentionally
strengthening coverage and freshly executing newly checked domains.


R181: incoming caller bytes can remain available across complete private CFG
paths. Check EVERY predecessor and reject backedges/external entries; repeated
same-value reloads may preserve the predicate but must not replace the original
all-caller proof. Keep entry-only deletion first so simultaneous tentative NZ
removal does not lose old valid gains. External JSRs still have a fallthrough
edge: omitting it can hide a clobbering path from a later join. A red-before/
green-after regression checks that edge. Independent forward byte-value meets
and memory-version identities verify the backward production predicate.
Assembly test hooks can be outside section comments. Index their labels and
unscoped incoming controls too, rather than disabling optimization to appease a
partial verifier. Every false external interior entry must still fail.
Actual byte savings: label each deleted body instruction, independently
reassemble byte-identically, then decode actual opcodes/widths. Separate executed
load costs from retained branch-page costs: R181 corpus saves416 load cycles
but adds10 net page cycles (406 net), with one fixture adding12 page penalties.
Do not assume all code-size gains execute or all cycle gains come from edits.
Independent frame inventories can run concurrently when temporary source and
import module paths derive from output/phase identity. Keep complete per-phase
protocol equality and actual generator evidence; main-contexts waits for inputs.
R181's next default-entry target is LDA high→TXA from preserved incoming X.
Transfer retains identical NZ, so prove byte equivalence including flags rather
than using dead-NZ alone. There is no direct X↔Y transfer instruction. See
PRIVATE_CFG_LOADS_R181.md and NEXT_FEATURE_PLAN.md; main thread only continues.


R182: a load can become an actual NMOS register transfer when every caller and
internal predecessor proves the source byte. TAX/TAY/TXA/TYA define the same
loaded destination and NZ even when live; do not require dead NZ or invent an
X↔Y instruction. Independent original-assembly value predicates plus pointwise
full-state equivalence justify simultaneous replacements by first-divergence
reasoning. Never omit a clobbering prior definition from the path simulation.
524288 real value/status instruction pairs cover all four transfers against
absolute and immediate loads, varying other registers/SP and checking raw flags.
Decode BOTH old/new instructions at test-only labels after byte-identical
reassembly; immediate→transfer saves1B but no cycles. R182 corpus3 programs
save11B/8cy with no page effect; the default branch separately saves6B/24200cy.
Use the actual prior report kind in oracle provenance after changing filenames.
Missing archives are setup errors, not semantic passes. Keep all original static/
stack profiles and source copies, complete protocols and fresh/replay counts.
Next stack branch opportunity: the second LDA (FP),Y rereads the same sample
already in A from LDA $C802. LDY #2 must remain because Y is live on return.
Use actual pointer certificates plus local all-path dominating-load facts and
removal-aware NZ. Fixed-access conversion may decline because2→3 bytes grows a
block with live Y setup; redundant-read removal can improve it without growth.
Prove both address identity and byte stability, preserving arbitrary-prefix ABI
controls and physical events. See PRIVATE_TRANSFERS_R182.md/NEXT_FEATURE_PLAN.md.


R183: a known effective address is separate from a stable byte already in A.
Reuse the actual stack-pointer certificate, then require real matching loads
on every local predecessor path with no A/alias clobber. Keep live Y setup. A
2-byte indirect load can be redundant even when fixed-access conversion would
grow the block because its LDY cannot be removed. Simultaneous dead-NZ demand
must not use another disappearing definition as a kill. Original-state byte
predicates plus pointwise value preservation justify multiple deletions.
The shared predecessor graph includes unsectioned literal incoming controls and
external-call successors. Old private caller passes retain their other behavior.
Independent address checks start unknown at main, interpret actual callees, and
resolve literal/alias equates omitted by VICE labels. No source FP annotation or
production pointer certificate supplies the answer. Forward local value meets
start at actual loads; retain distinct RMW memory versions. Forty-eight false
address/value/flags/interface/observer certificates fail on real branch bodies.
Timed-ZP pressure can shrink without allocation reclamation: R183 branch touches
6→4 bytes, dropping F9/FA during timing while startup still initializes FP and
total distinct use/reservations stay6. Record actual half-open ranges and prove
a subset instead of requiring footprint equality. Indirect cycles belong to
indexed access categories. Select calibration phases by frozen SHA, not labels.
The next hot stack store STY SP+1 writes C8 over C8 after each call. Retain LDY
because Y/NZ remain live. Before-store pointer facts plus real register constants
can prove idempotence; cross-page restores can change high and must remain.
Reuse the same pointer analysis when combining read/store decisions to avoid
another full interprocedural proof per program. See STACK_AVAILABLE_LOADS_R183.md
and NEXT_FEATURE_PLAN.md; main thread only.


R184: actual old-byte equality can justify a private SP/FP store deletion
without deleting its register producer. Capture before STA/STX/STY, require old
and source both known in every context, and keep unknown absorbing. High bytes
can be known when low is unknown; equal values may vary across calls. Never
remove startup initialization or cross-page restores by spelling alone. Share
the existing pointer analysis with read availability. Independent assembly
interpretation must distinguish reachable equal-byte stores from unreachable
closed-main fixed-input code; public/foreign roots reject the latter proof.
Keep whole-store-only raw edit grammar, every virtual source assignment, producer
flag and actual stack event. Full hardware replay now covers all fresh private
domains (1,101,824), not just original branch rows. Use explicit fresh image/plan
manifests. JSON-normalize tuple-valued certificates before comparing to saved
JSON. Report per-source page penalties even when the aggregate nets to zero.
R184 saves410 B/2808cy across24/344; seven original stack profiles gain2.15–5.65%.
Timed ZP shrinks but six total distinct bytes/reservations remain. Local Debug
leaf/expression compile medians rise7.39%/9.29%; retain that cost separately.
See [R184](IDEMPOTENT_POINTER_STORES_R184.md).


R185 comparison refresh introduces no compiler changes. All18 current pinned
primary images pass4242 calls;12 competitor PRGs plus every metric/footprint
reproduce R151, original source hashes unchanged.21 source copies/audit319 hashes.
Keep54 second-bridge instruction reruns and1414 retained default-control calls
separate. Static leaf already inlines its inner helper: its only timed JSR is6
cycles atFF count, while transfers cost7142cy versus Oscar1020. Call removal alone
cannot close that gap. Oscar nested carries affine loop terms (four-times index
increments4; salt increments1). Prioritize register/value retention and then loop
strength reduction; separately measure managed-ZP source profiles with ownership
and restoration, never silently replace compatibility baselines. See
[comparison and measured next targets](CALLING_COMPARISON_R185.md).


R186: register byte identity and NZ identity are separate facts. Reuse the
existing value engine; track the byte establishing NZ and reset on labels,
unknown/partial flag writes and barriers. Same-byte transfers can disappear with
live flags only when NZ already describes that byte, otherwise require complete
simultaneous dead-NZ proof. Include exact same-NZ deletions in that removal set.
Restoring a transfer adds NZ definitions but no NZ reads; this monotonic argument
is specific to NZ. It is UNSAFE to mark all register-writing candidates removed
and later restore register readers: TAX; TXA; STA output; LDX#0 can lose TAX while
restored TXA consumes the wrong X. For dead-register output work, validate each
deletion against the currently retained program, then rebuild byte facts before
idempotent cleanup. Treat virtual scalar/parameter source markers as register
consumers. Existing CFG raw parser skips comments; add an opt-in source-aware
query instead of silently changing all older optimization protocols.
A new static hardware observer test caught the initial R186 LocalShrink guard;
use stack-observation protection for transfer-only static code too. Retain the
rejected compiler/failure log and rerun all final artifacts after correction.
R186:1305 Zig+14 report/full host/74 sections/VICE green;139264 fresh source pairs
plus same strong hardware reruns;1769472 instruction pairs cover every status
byte including D (source arithmetic ABI still D-clear).28 false certificates
rejected. Corpus5/344:-13 B/-24cy (26 instruction cy, +2 branch-page penalty).
Primary/default static leaf:-1 B/-21440cy; other12 originals unchanged. No RAM,
ZP or stack allocation/peak change. Audit2218 hashes/20 sources/replay. Common321
R137 cohort remains unchanged because these five fixtures are newer.
[Details and next transfer round trip](REDUNDANT_TRANSFERS_R186.md).


R187: add opt-in source consumers to CFG liveness before deleting register
producers. Virtual private local/parameter/arena stores read their declared A/X/Y;
unknown or malformed event markers stop the proof. Keep legacy machine-only
queries unchanged. Reverse-order pure-copy deletion against currently retained
readers avoids TAX/TXA producer-restoration unsoundness. Rebuild value/NZ facts
from the reduced program. Use source-aware flag demand in the final idempotent
stage too. Real registers/flags/calls, source events and stack events stay exact.
Independent NMOS effects must include explicit accumulator spelling (ror a),
index registers and read-before-write. Whitespace is not source-event semantics.
An independent model test caught ror-a read omission; production was correct,
model fixed and all affected proofs rerun. MemU16 trace hooks independently read
both bytes; the C1FF/C200 store is checked, not skipped. R187 six original
profiles improve0.665–3.955%, corpus3/344 saves5 B/108cy with no page effect.
1317 Zig+14 report/full host/74 sections/VICE pass;696320 fresh source pairs plus
same strong hardware replays,4128768 all-status instruction pairs,7299072 exact
protocol transfers. Audit2598 hashes/20 sources/four primitive inputs/replay.
Next meaningful target: readonly formal/caller-word coalescing can remove data
traffic and a private parameter allocation, provided all other-argument/body
writes/aliases/calls/escapes are ruled out and virtual parameter values remain.
Existing leaf_coalescing is one-param/one-return and rejects configured ABIs
uniformly; actual static leaf has two params plus const. Keep raw caller loads,
public roots and code/physical-stack guards; do not simply lift global gates.
[Full results and next evidence](SOURCE_AWARE_DEAD_COPIES_R187.md).

### R188 — readonly parameter snapshots and certified machine reads

A uniquely inlined private formal can borrow its typed caller word when every
byte stays stable from actual argument loads through later argument evaluation
and all body reads. Keep LDX/LDA and their raw registers/NZ. Replace only the
actual STA/STX with typed snapshot events; reclaim only exact unique canonical
ordinary-RAM storage after global alias/reference/escape closure. Logical
snapshots must persist after the caller publishes its next value. An unrelated
explicit static root is compatible with a private helper; a configured/public
callee remains pinned. Managed ZP reallocation is a separate proof.

Unread-slot verifiers cannot simply allow arbitrary selected-cell reads when
coalescing begins. Exact absolute read points must first bind source types,
actual assembled addresses and snapshot/stability proofs. At runtime check each
physical byte against the last source snapshot and compare ordered read events.
Keep all unregistered selected-cell reads rejected. Wrong source byte/cell and
missing old/new points are useful negative certificates. Both ordinary and full
hardware engines now enforce this. All hardware bytes/bus events, raw ABI and
ordinary RAM checks remain. Constant metadata never substitutes for a real
read/address proof.

R188 improves three original static leaf profiles by8 B/85760cy each, with2 B
actual data reclaimed; all345 general corpus pairs remain unchanged. Its new
XOR/word fixture is intentionally pinned by balanced PHA/PLA. The next increment
can retain those physical events and prove depth/underflow/disjoint stack RAM,
then broaden runtime source/oracle/read-op coverage. Do not remove the whole
stack barrier or infer PHP/PLP/SP safety. Keep corpus gains separate from calling
profiles and repeated engine replays separate from new source/input domains.

### R189 — balanced hardware temporaries, retained reads and actual bridge PCs

A readonly alias window can retain plain balanced PHA/PLA: its hardware page is
disjoint from complete ordinary-RAM source/formal words. Bound relative depth,
reject underflow/leaks/full-page depth, keep every instruction, and retain SP/
PHP/PLP/control/unknown-address/source-mutation barriers. All source snapshots,
read events, raw CPU and actual hardware values remain exact. Old aliases must
keep their read points even when both images already elide the formal. Reprove
actual loads, complete virtual publication, stable source and each read in both
phases. Source identity, not an incidental cell index, defines protocol reuse.

A new known-FP stack-to-static call writes its real two-byte saved-FP link even
when pointer arithmetic/restoration folds to immediates. Bind the actual source
caller/callee policies and JSR PC and let the existing runtime guard check FP/
SP/link/bounds before covering those bytes. Missing bridge points correctly
reject uncovered writes. Generic Control.order is the target source line;
originating JSRs must come from actual annotated PCs. Never silently reinterpret
that tuple or broaden the arena mask.

Word bitwise stack lowering is still unsupported. The matched XOR examples
share a static bitwise core and differ only in the wrapper parameter convention;
both use the same word-returning static API. This API retains a raw return-state
boundary where private Y shortcuts aren't justified, exposing real PHA/PLA
contexts. New source rows use actual R188/R189 compiler pairs, not an old-source
comparison. Direct static XOR/addition extend independent operation coverage.

R189's two corpus fixtures save16 B/5696cy (4 data bytes); three new static
profiles save8 B each, including2 RAM bytes. All14 original rows and six public
sources remain identical. Targeted full-hardware cases278528; unchanged protocol
transfers are separate. The next original nested target is a forwarded actual
STA/STX publication immediately followed by the redundant formal STA/STX; keep
the publication and prove equality after both bytes, instead of insisting on
reloads that earlier forwarding already removed. Then pursue affine data flow
without losing logical i/2i/4i source assignments.

### R190 — forwarded publication establishes a complete parameter snapshot

A retained adjacent actual STA/STX followed by formal STA/STX is a complete
word producer even when forwarding removed the old LDX/LDA. Prove both byte
registers/offsets, source ownership/type, disjoint canonical allocations and all
references. Start stability at the formal stores, after both actual bytes are
written. Keep the actual publication and every raw producer/source event;
partial/interleaved/swapped/register-changing pairs do not establish equality.
Reprove retained aliases and real read points in both phases. Fresh139264 core
pairs plus the same strong-engine repeats are distinct from8134656 unchanged
protocol transfers. Two original nested profiles save8 B/85632cy and2 RAM bytes
each; corpus saves8 B/384cy. Next measured target is an unread byte parameter at
a real private JSR entry; inline-only removal cannot be broadened without a
new callsite/source/publication/reference certificate.

### R191 — unread formals after real entry forwarding

The early local/inline pass can see reads that disappear only during late entry
forwarding. Give a late mode a narrow domain: byte formals, unique owned private
JSR/entry, exact adjacent publication, full reference/alias closure and canonical
allocation. Retain the actual call/returns and every raw producer; source markers
must preserve register/value/order. Do not rerun unrelated local/inline modes
merely to reach the new case. Missing or wrong-register snapshots must fail the
existing runtime source comparator even when the machine result is unchanged.

Independent address certificates must include literal indirect accesses and
possible wrong-page reads. Interpret real main/call contexts; do not infer a
pointer from its compiler-looking name. Unknown bounds reject. R191 also shows
why page gains need separate attribution: its eight corpus fixtures save 352
store cycles plus four branch-page cycles, not 356 instruction cycles. Primary/
default branch each saves 4 B / 48,400 cycles and one RAM byte; both conventions
and retained parameter profiles remain measured. Debug host analysis has a
measured cost, including +6.71% branch median, separate from target gains.

### R192 — partial physical reads retain the complete declared snapshot

A word formal with only low memory reads can borrow a caller low byte without
claiming equal high bytes. Keep the full old A/X publication as source events;
mask one certifies only actual low read points. Bind literal-high or complete
retained word-mask producers, every formal reference and canonical allocation.
Old full-word aliases keep mask three and their stronger equality proof. A
corrupted virtual high snapshot must fail even without a high memory read.

Matched masked examples make caller high FF versus formal high zero observable
to the verifier while retaining every old producer and hardware event. New
source baselines must use both real compilers; even an unchanged new stack image
needs a fresh oracle. R192 improves one original and one new static profile by
8 B and eight cycles per call, including two working-RAM bytes; the 345-program
corpus and default-entry nested remain identical. Keep that scope visible.
Next, target constant word-mask instruction costs in both conventions rather
than changing benchmark source. Cached Oscar constant identities/value forwarding
and Prog8's push/pop patterns are useful lessons; retain ZeroPage hardware
operations and certify all source consumers and NMOS flags independently.

## R193: rebuild liveness after constant propagation

A late constant identity can make an earlier load dead without making its
memory access removable. Prove symbolic ownership and visible ordinary RAM;
retain numeric/indexed/indirect/volatile/ROM/ZP accesses. Recompute source-aware
liveness after replacements and after transfer removal. Remove the candidate's
own kill before querying backedges. Virtual source publications consume raw
registers, including unread high parameter bytes. A folded producer needs a new
independent instruction certificate; it need not retain its old spelling.

ReadPoint tables are indexed by unique PC, not dynamically ordered events.
Normalize lookup row order only; enforce PC uniqueness and every source cell,
byte/address/count. Dynamic source/control event ordering remains exact. Keep
negative tests and an unchanged-engine full-hardware replay for this distinction.

`docs/abi.md` explicitly permits eliminating compiler temporary pushes/pops and
gives inactive hardware bytes no stable content guarantee. R193 deliberately
keeps every physical stack event, but this conservative pass scope must not
become an accidental permanent ABI. A next pass can remove proved dead balanced
temporaries only with explicit lifetime/event certificates and live stack,
register/flags/source observer checks; never broadly mask the hardware page.

## R194: certify dead hardware cells; close removed kills together

The ABI already permits optimizing compiler PHA/PLA temporaries. Track exact
old push/pop PCs, saved A/SP, and the new logical endpoint. Only that free cell
can differ after its matched pop; next actual write clears the permission.
Retain other hardware events and active bytes, with exact known free-SP idle
reads distinguished from active pops. JSR also performs such a dummy read
before pushing return bytes. Extra PHP/PLP must still fail despite raw CPU
identity. Independent packet/source closure and runtime event proof complement
each other; arbitrary runtime PCs alone are not a static certificate.

Never let a removed pop justify a second removed pop's NZ fact or vice versa.
Remove all candidate kills first. Query backwards; an explicit ORA#0 fix keeps
its genuine NZ kill for earlier queries. Reconstruct pre-packet facts from
remaining instructions. Test adjacent candidates with unrelated initial flags.

Pinned Peddle PLA_2 omits the idle hardware read, while JSR/RTS/PLP expose theirs.
Document the exact coverage limit; do not claim all physical bus cycles were
verified and do not mask all inactive stack data to make comparisons pass.

## R195: source-aware register lifetimes across callers

Private register loans need both a packet-local proof and all-caller liveness.
Keep the source frame policy/root; prove the caller-clobbered Y unused at every
actual caller rather than treating an explicit static/stack policy as a promise
to preserve raw Y. Reject alternate/tail/interior entries and unknown call paths.
Read-free cycles can be handled by an opt-in reachability query: visit every
exit/consumer, but a cycle with no read needs no eventual kill. Legacy value
cleanup retains its original conservative cycle behavior. All-caller return
liveness is a least fixed point, not an assumed recursive summary.

A verifier must not force a stronger accidental private register ABI. Normalize
only Y at individually certified private RTS PCs; keep entry Y, root/final Y,
full source publications, A/X/P/SP and memory exact. New TAY definitions dominate
new TYA reads, so loan composition does not turn an original dead Y into a use.
Keep high/low read-point and full-word corruption negatives as well as arithmetic
oracles. Hardware free-cell lifetime permissions remain precise and expire on
actual writes; arbitrary PHP/PLP still fails.

NMOS decimal ADC/SBC NZ may describe an intermediate result. PLA/TYA recomputes
NZ from adjusted A. Do not infer result-NZ merely from ADC/SBC writing A; retain
ORA#0 if NZ is live. A later true NZ overwrite can still eliminate the refresh.
All-status fixtures must contain a real consumer when testing flag preservation;
an observation inserted at a semantically dead point cannot require an optimizer
to preserve those dead flags. Preserve raw evidence when correcting test setup.


## R196: keep real reads when a logical input is neutral

Known A0 ORA/EOR and AFF AND can become LDA with exactly the old operand and
addressing mode. Unlike deleting an owned RAM read, this preserves volatile and
read-to-clear semantics. Track register constants only inside proved blocks;
reset joins/unknown boundaries and leave decimal/carry arithmetic unknown.
Stage the identity first, then reverse-query full write masks of pure A writers
with the candidate marked removed. Full source events still consume producers.
The independent checker must replay constants separately and reject omitted
real reads even if final CPU agrees. R196's fake read-to-clear negative does so.
Report instruction and layout timing separately:17B/58cy across seven corpus
programs includes12cy from branch-page placement; actual instructions save46cy.
Common321 cumulative totals differ from345 round totals. Both parameter
conventions and unchanged profiles stay in the saved matrix.


## R197: a removed physical reload still needs a logical read proof

Late parameter aliases can expose duplicate loads that earlier value numbering
could not see. Revisit only owned stable bytes with the same destination value,
then close the whole removal set for source-aware NZ demand. Actual register
anchors are a stronger replacement for the old logical read point than reading
a shadow value: require CPU A/X/Y == actual owned RAM == published source byte,
retain event order and complete formal words. Missing anchors and corrupt
unread high bytes must fail. R197 adds2,351,104 such checks over seven fresh
source domains, preserving full raw CPU and all hardware events. Both parameter
conventions stay measured even when only static rows improve. Original nested
and default-static nested are distinct profiles; do not merge their timing.


## R198: remove full CPU results, not just dead destination bytes

Pure CMP/CPX/CPY and flag/index operations can die even without a dead A result.
Use the whole physical write mask; ADC/SBC additionally require real kills of
C/N/Z/V and A, including ambient decimal inputs. Reverse-order source-aware
proof must close own/later removed kills. Keep memory/SP/mode/control effects
and NOP. Full source events retain complete values. R198 saves26B/821cy over12
corpus programs, split812 instruction/-9 net branch-page delta. Layout can hurt
one variant despite an instruction win; show it. The47-program/177-instruction
probe included candidates rejected by image/ASM gates and was never a saving.
All20 private calling profiles are unchanged: transfer the exact prior source
proof explicitly, not as fresh runtime coverage. Test-only Debug rebuilds need
actual final-artifact emission equivalence and final host verification. A
module fixture must retain its real dependency-sidecar compile arguments.
Generated VICE source uses spaced pointer assignments; compact status.*= forms
were rejected by current lowering. Keep that parser follow-up separate from
optimizer work; do not loosen unsupported-syntax handling to make a harness pass.


## R199: matched comparisons expose phase-order and budget gaps

Fresh pinned comparison: ZeroPage static remains2.14–2.98x Oscar64 cycles on
three kernels, while beating Prog8 size/time for leaf/nested and losing branch
time. Timed ZP differs from lifecycle ZP: nested Oscar7/14B, ZeroPage static2/2B,
Prog8 10/14B. Do not imply an equal-ZP-budget or total-RAM ranking. Prog8's73B
no_sysinit saving affects PRG size, not isolated kernel cycles. Keep both modes.
Early repeated single-call inlining stops at branch growth, not merely lack of
iteration. Late code is small enough but has an internal branch. A closed-CFG,
no-hardware-body probe saves4B/6.654%/two hardware peak bytes on225 nested cases;
it is unshipped and lacks logical-call/source/full hardware lifetime proof.
Physical function scopes and logical nested inline contexts are separate.
See BRANCHING_INLINE_DESIGN_R199.md before implementing. No self-referential
record/log hash: archive only fixed executed logs and write audit driver before
freezing the globbed driver inventory.


## R200: revisit small helpers after cleanup, with logical call proof

A helper rejected early for caller branch growth can fit late after arithmetic
cleanup. Closed internal diamonds/loops need not prevent one-copy inlining:
retain all labels/body/source tokens, remove only the unique JSR/final RTS and
reserve caller branch growth without unrelated deletion credit. First-class
explicit frame policies remain roots. Hardware/SP/mode bodies and source/native/
image observers reject; the early weaker local-shrink guard is insufficient.

Physical CFG scopes and nested logical inline owners are different. Source
publications in a moved workload_update may still belong to nested workload_mix.
Validate a logical context stack independently, retain complete typed formal
high bytes, and read actual CPU registers rather than shadow-supplied values.
An erased return pair needs its exact two hardware cells/return bytes and active
SP delta. Other calls keep aligned identities; common writes revoke permissions.
Unused free-SP dummy reads retain their event, while consuming reads reject.
Negative tests must include an extra real PHA/PLA preserving final CPU.

Raw whole-program comparison can reject legitimate relocated private pointer
representations or unused speculative instruction-fetch differences. Do not
silently mask them or call an incomplete verifier green. R200 separately accepts
seven exact raw source domains,196,608 backend byte/status pairs and all21 changed
fixtures' typed whole-text/data plus complete golden/opcode/page-cycle replay.
The stricter broad corpus experiment stays incomplete and uncounted. Wrap grids
need modular SP depth and must exclude the final caller pop from peak accounting.
Pinned Peddle still omits a PLA dummy callback. Keep these limits explicit.

Removing calls can move branches onto slower pages: R200 saves22,452 nominal
corpus cycles but incurs2,338 branch-page cycles, including two small regressions.
Keep those alongside size wins. Late inlining also exposes dead TXA/reload pairs;
measure a bounded cleanup next, preserving logical observations across scopes.


## R201: bound phase cleanup and preserve logical event order

After late inlining, one dead-CPU pass can expose a stable owned reload. Nested
static loses a dead TXA and following LDA, saving6cy per iteration/4B. Do not
blindly iterate: actual20-profile/21-affected-corpus assembly probes are inert
after that pair, including another dead/known/reload/dead sweep. Gate the new
composition on successful late inlining so unchanged images avoid extra work.
The underlying algorithms remain unchanged and keep their prior primitive
proofs; report0 fresh backend grid cases for that reuse.

A synthetic inline entry and later source publications can share a PC after a
reload disappears. Merge boundary and publication events in original raw-line
order; processing all publications first observes a later value too early.
Keep complete typed source words and actual registers, including unread highs,
without supplying CPU state from shadows. Synthetic comments are not physical
scratch CPU readers; independent def/use proves deleted intermediate results
unconsumed. Raw physical call/return/root CPU and every hardware event remain
exact, with no return Y or hardware lifetime mask. Retained absolute RMW reads
of typed induction cells must be bound as physical reads; this is not permission
to delete or register-substitute an RMW. Missing actual read points, logical word
snapshots, wrong actual highs and extra real PHA/PLA must fail dynamically.

An old Y=1 affine exit expectation became dead after inlining because the caller
overwrites Y. Keep actual zero-trip/exit flags and verify the real changed unit
source over full word/count inputs before updating its assembly expectation.
Private readonly parameter coalescing is the next larger target: source mutable
locals/calls currently reject, even after physical calls disappear. A source/
closed-CFG lifetime proof must replace that gate; removing it is insufficient.


## R202: pure source effects and typed alias paths

Source purity permits mutable scalar locals and acyclic pure calls, but never substitutes for actual CFG/entry/reference/write/escape closure. Keep logical inline owners separate from physical function scopes. Reclaiming a parameter can create an alias path through a now-virtual intermediary; resolve physical reads through typed acyclic paths and mask intersections, retaining full logical words and actual high-byte publications. A width-two low-read alias is not a width-one binding. Independent type catalogs must cross-check duplicate parameter/cell facts; a static negative exposed that checker gap before positive reruns. Bind prototype executions to final emissions explicitly when eligibility gates change without target output changes. Count source-boundary byte checks accurately; record zero corpus gain when only profiles improve. See CLOSED_PARAMETER_ALIAS_R202.md.


## R203: byte widths and source-live storage without reads

Carry true width/type through every storage/disjointness/reference/snapshot/publication/allocation check. A width1 full alias is distinct from width2 low-only reads; preserve complete words/highs. Restrict word eligibility explicitly when broadening byte-return function admission. Exercise actual bool/i8 aliases through a two-argument helper so a retained read survives reload cleanup. Source-live parameters can have zero machine reads because A already holds the value: physical snapshot elimination is a separate proof, not an alias to a literal. Some staged byte copies have an intervening compiler scratch STA; require a distinct ownership/disjointness proof before accepting. Multiple physical returns remain an inliner limit; measure the final same-source baseline after changing a benchmark shape. Count source grids honestly: the comparison domain ignores count, so its supplemental count schedule varies CPU contexts rather than source inputs. Current signed equality uses existing raw-bit i8 patterns; signed ordering/unary negative syntax stayed rejected. See BYTE_PARAMETER_ALIAS_R203.md.


## R204: late pass reuse and complete no-read source values

Check existing passes before implementing a new optimizer: private_local_stores already handled unread storage, but ran before late forwarding and used physical inline callers. A distinct late mode now shares closed logical spans/windows, verifies actual store logical owner and keeps whole-program pointer/reference proof. Reclaimed snapshots still require real complete A/X publications; no literal alias or type narrowing. Validate raw source parameter kinds and expected type widths independently of duplicate exported catalog facts; a forged same-width signed kind exposed a checker gap. Fresh source grids and arbitrary-status backend grids have different scopes and must be counted separately. Actual backend old RAM writes/new register publications can be checked under all supplied statuses without pretending the backend fixture is frontend source semantics. A missing named stack profile is not permission to invent one; the real oracle-matched stack leaf has a different protected root layout. Commutative operand selection can expose further dead snapshots without increasing code size. See LATE_UNREAD_PARAMETERS_R204.md.

## R205: available operand selection and bounded native proof

Commutativity can remove an operand load when A/AX already holds the other complete value. Reuse the owned-byte value-numbering tracker through a narrow borrowed-model API; advance facts through actual retained/swapped instructions, never deleted definitions. Match complete AX groups before individual byte groups, and reject source consumers or logical boundaries inside a group. ADC carry/decimal and untouched bitwise flags need real backend evidence, including invalid BCD bytes. Immediate RHS rewrites have a wider/slower new ALU addressing mode: net savings differ from memory RHS.

Keep reordered reads confined to independently certified pure operations. Bind actual incoming registers and actual RAM bytes with their identities; every surrounding publication/boundary and unmodified semantic execution stays ordered. R205's six-profile source replay checks raw CPU at all retained instruction/group boundaries without masks. Broader relocated array/string fixtures can differ in discarded opcode/page fetches or address-valued intermediates, so do not pretend a scalar coupled debugger proves them. R205 claims static certificates/full host/golden opcode traces for all seven changed fixtures and extra coupled replay only for three; unsupported exploratory runs are uncounted. Keep source proof stronger than size without expanding a pass into a general pointer proof project.

The existing single-step golden helper lacked string assertions. R205's archived local extension derives the string-pointer slot from its explicit assembly equate (VICE labels omit this equate), checks actual A length and real pointed bytes against hook literals, and preserves the old tracer untouched. Source/helper pointers must never be guessed as a hardcoded zero-page default.

A successful commute can expose whole unread parameter storage. Prove/reclaim it as a separate bounded increment; R205 ships only operand selection, with the extra8B expression cleanup retained as R206 candidate. Six static profiles improve3.580–8.431% cycles/3–6B while all memory/stack/ZP metrics remain equal. See COMMUTATIVE_OPERANDS_R205.md for actual domains/counts and the2 favorable corpus branch-page cycles.

## R206: schedule existing cleanup after a successful operand swap

A single conditional call to existing late unread-parameter cleanup after commutation reclaims the complete expression input snapshot:8B/85,760 protocol cycles/2 working bytes, without widening any proof. Add a pipeline-level source regression that was red before scheduling, plus an exported-parameter control; direct pass tests alone miss scheduling opportunities. All24 profiles remain measured,23 exact; all345 corpus images exact. Current1410-test source includes the new pipeline test. See POST_COMMUTE_PARAMETERS_R206.md.

Reuse prior backend evidence only through exact regenerated ASM/PRG kernels and unchanged code, and distinguish it from fresh runs: R206 has69,632 fresh source pairs,131,072 inherited backend pairs,0 fresh backend pairs. Native source-boundary counters are byte checks (23,535,616 here), even when complete typed words are preserved. Equal-valued source identity controls can target the real induction-variable INC after the formal snapshot is published; result/CPU/calls/bus remain equal while the read identity/byte corruption is caught.

Next census finds70 apparently unread two-byte const-pointer slots across21 profiles, including static-frame benchmark locals in stack applications. Existing general unread-local proof excludes pointer types, although its numerical alias/private image/storage checks already support mixed applications. Treat volatile pointee access separately from ordinary private pointer-value storage. A narrow const @ptrFromInt literal case with full pointer type/qualifier/publication/escape proof could save meaningful size/RAM across both ABIs; symbolic census is not that proof. Keep the original first-class pointer declarations and every actual volatile pointee operation intact.

## R207: pointer values, pointee effects and source identity

Fixed-address lowering can leave unused const-pointer storage even in a stack application. Add a dedicated narrow mode rather than accepting pointer tags in every unread-storage pass. Prove original immutable literal initialization, full pointer child/volatile/many qualifiers and complete two-byte static slot, exact adjacent owner-correct STA/STX, unique allocation, every reference/alias root and numerical/arena disjointness. Volatile pointee access does not make the pointer-value cell volatile. Keep actual register producers and every pointee operation. Explicit static convention protects calling ABI; private unused locals can disappear under the same closed observation proof. Unknown indexed/custom observations stay rejected.

Independent source inventory must own copied slot names after frame-plan destruction; borrowed slices caused an early inventory draft to be invalid. Bind all369 prototype/production emissions, including duplicate byte-identical stack/default-stack profiles by their original artifact identity, not an assumed unique PRG digest. Typed ordered events catch swapping equal-valued C1 high bytes between two complete pointers even when numeric results and raw CPU match. Execute adverse extra hardware instructions in a separate engine, preserving the positive engine and production image. Separate source D-clear cases from arbitrary-status backend fragments. R207 saves24–32B/6–8 workingB per affected image but only24/32 setup cycles per invocation; the next target should remove per-iteration transfers. See FIXED_POINTER_LOCALS_R207.md.

## R208: private inline source arguments are not a physical register ABI

A closed pure inline packet can retain complete word arguments in actual Y/A rather than round-trip through A/X. Keep both actual typed byte publications, unique logical caller/entry and exact raw CPU at packet entry/exit, every outside retained instruction and all physical ABI boundaries. Changing an internal pure inline transient register state needs a bounded instruction/consumer certificate, not arbitrary masks or deleted source events. Exact final TAX/TYA restores all flags even with decimal/invalid BCD;8,912,896 targeted backend pairs cover that independently of D-clear source runs. Equal-valued source identities and extra actual PHA/PLA still reject with equal CPU. Exact raw AST union tags are maps such as {u16:{}} in the inventory, not scalar strings; the initial checker draft correctly failed until this representation was handled explicitly.

Measure repeated versus setup gains separately: R208 removes3B/6cycles per iteration in two variants of one leaf workload; R207 removes24–32B/6–8 workingB and24/32cycles per invocation across21 profiles. Oscar64 NativeCodeGenerator transfer joining tracks register/flag liveness and address/volatile observers; adapt that discipline rather than copying a broad peephole. The next census finds five existing readonly word snapshots whose actual producers are overwritten immediately after source publication. A real typed RAM source carrier/consumer and ordinary-read proof is required before deleting those loads. Immediate-LDX/TYA variant has zero current matches. See INLINE_WORD_TRANSFERS_R208.md.

## R209: source values can outlive redundant register producers

After a complete readonly parameter alias is proved, LDX actual+1/LDA actual may remain solely to publish the original formal value. When immediate exact LDX/LDA kills restore raw CPU, remove those loads only with an explicit full-typed actual-RAM publication. Preserve both byte and formal/actual object identities. A memory carrier captures actual RAM at the source point, not a delayed live alias and not shadow input to the target CPU. New internal metadata must be modeled by downstream source consumers or close their proofs; R209 leaves source-aware CFG implementation unchanged and tests its existing unknown-carrier barrier, with producer cleanup last in the pipeline. Do not broaden partial-byte aliases into whole-word identities.

An independently selected old effective read can be matched to a new actual-RAM witness, but canonical object address, byte role, real value and order must all agree. Keep every other read/write/HW event and raw outside/group endpoint state. Equal-valued low/high RAM bytes expose a missing identity check: R209 catches canonical2068→2069 even with zero bits, result33027 and rawCPU equal. Wrong read role similarly fails with the same address/value. Source memory journals must not simply be disabled around a group. Eighteen static/five runtime/eight backend controls and348160 source/4456448 backend pairs cover this increment; source D-clear scope and derived backend grids remain distinct.

Distinct workload protocols have different loop-count totals (leaf10720,nested10704,directXOR10911 here), so do not infer a page regression from differing aggregate gains.54 opcode/page traces confirm eightcycles per actual iteration and no page effect. Five profiles improve5.486–10.207%/6B;all allocations and19 controls/345corpus exact. The next census finds one extra-TAY inline variant with nominal4B/eightcycles, plus two carry-fusion candidates that need actual carry-byte source semantics. See READONLY_ARGUMENT_LOADS_R209.md.

## R210: an extra callee TAY is part of the word coalescing packet

The caller TAX/TYA already puts original low in A/Y and high in X. A callee TAY before TXA saves the same low value again. When keeping high in A/low in Y, drop that callee TAY and TXA together with caller TAX/TYA; retaining TAY would destroy low. Use two explicit canonical shapes rather than weakening metadata gaps/root guards. Exact final TAX/TYA restores full CPU even under arbitrary supplied decimal/status inputs. The complete input remains u16, and preexisting RAM source carriers require their own full-type/ordinary-address/alias checks in the coupled replay.20 static/five runtime/16 backend adverse controls cover identities, an unremoved save and actual extra hardware.

R210 saves4B/85760 protocol cycles (8.794%)/zero working bytes in one addition variant;23 profiles/345 corpus exact. Fresh17,825,792 backend pairs exercise both old/new shapes. Reusing345 cached R209 prototype emissions is legitimate only through exact current PRG/ASM/label/map bindings and a fresh full production host gate; do not call those fresh R210 prototype executions. Record6,549 hashes/98 source archives retains provenance.

Next census finds three carry fusions and three high-byte X-RHS candidates across two default-static profiles. Cross-register selection must use real available-byte/memory version evidence, not lexical last-STX guesses. It may expose unread computed const scalar snapshots; do not run general DSE late or ignore RAM carrier dependencies. Bundle measured independent components before slow whole-suite gates. After these local gains, select structural work across more samples, keeping private intermediate observability distinct from public/source-language ABI. See EXTRA_LOW_SAVE_R210.md.

## R211: target operands, complete mutable assignments and carry-byte consumers

A high RHS already in X is a separate opportunity from AX/byte commutation. Resolve both complete ordinary words before selecting offset +1; AvailableBytes index 1 means X. A former STX alone is insufficient without its surviving memory/register version and consumer/control proof. Preserve exact flags, including decimal ADC behavior. Group only certified actual operand reads in proof; retain every unrelated memory/HW event.

Late scalar-local DSE can remove multiple assignments without changing declared mutability. Require every complete adjacent STA/STX packet, every original local byte/type and every real reference; emit each actual source assignment from actual A/X. A retained real body needs a distinct closed-entry/interior-label proof. In the default-entry nested benchmark, three unread `delta` snapshots account for another 20 PRG bytes/two working bytes/24 cycles per loop iteration beyond immutable-only cleanup. Never retype a mutable local as a const or use a low-byte alias to invent its high byte.

Source metadata is a real consumer. `memory=actual` and alias metadata keep referenced cells allocated. For zero-high widening, actual carry can represent the complete original u16 argument high byte, provided all producers and source/flag consumers close. `register=c` is recognized only for byte 1 of a width-two private parameter; other positions fail closed. Its machine dependency is carry, not A/X/Y. This does not change source width or permit masks at public/physical boundaries.

Schedule widening carry fusion after readonly-argument load cleanup. Removing its dominating zero-X producer earlier destroys that pass's killing-load packet and loses an existing eight-cycle saving. A/B/C plus mutable-extension stage measurements expose this dependency. Keep first-class source artifacts and all static/stack profiles; exact unchanged images may transfer prior timing evidence, with provenance stated explicitly. Backend all-byte/16 C/D/I/V grids plus full-status permutations cover invalid BCD separately from D-clear source integer oracles.


R212: structural loop optimization needs separate source algebra, typed ownership, native-region/effect and whole-image observation proofs. Preserve original AST/full types rather than narrowing helpers to fit a result. Closed-form private intermediates can be unavailable; do not fabricate source publications or drive actual CPU from shadow values. Test real old state/index each iteration and exact raw return/retained storage, plus every actual read/write and private JSR/RTS/PHA/PLA. NMOS branch-page dummy reads and RTS pre-increment return prefetches need explicit instruction-bound addresses; Peddle PLA direct-memory reads need boundary value/SP checks. Account relocation/page cost separately. A private pure helper frame is reclaimable only as a complete unreferenced typed group. Count1 may regress even when aggregate cycles improve95%; retain the16 +12cycle cases. For focused earlier-pass tests, change the outer return expression to inhibit recurrence; adding callconv(.static) can also inhibit the private-closure DSE the test intends to cover. Keep first-class stack/scalar controls and all original profiles.


The 2026-12-09 comparison pins installed R212 at aa1ed0753478. The exact
yesterday source/input matrix shows static branch, leaf and nested cycle
reductions of 12.5%, 33.7% and 96.6%. The nested result is a proved recurrence
replacement, with 225 runtime-input cases, and should be described with that
source domain. Its stack counterpart improves 8.9% over yesterday while keeping
the loop. Original, library-wrapper-adapted and tuned Sidetris images and all
six timings remain exact. R212 versus R211 grows the primary nested image by
24 bytes and costs 12 cycles on 16 count-one inputs. Keep day-over-day,
prior-pass, corpus and application baselines distinct. The next stack census
already has absolute arena accesses; inspect actual argument/frame-state
materialization before counting hypothetical indirect-load savings. Evidence
and the refreshed graphic are in optimization/analysis-2026-12-09.json and
outputs/zeropage-analysis-2026-12-09/.


R213: choose a dead physical register for literal frame stores instead of spilling returned A; exact old frame/link writes remain. A high argument in X can use STX after INY when A dies. For zero-high byte bias, high0..8 plus low carry matches high ADC even in NMOS decimal mode/invalid low BCD; high9 needs a different proof. Materialize complete AX and restore actual live C/V/NZ/Y rather than masking ABI state. Accept equivalent zero literal spellings. Bound cumulative image growth and worst-case branch cycles. Source-aware demands must close rewritten entries so an earlier edit cannot rely on deleted kills. Independent demand models must include address-index registers. Layout/page costs make component savings non-additive; retain every case. In a VICE wrapper, changing main source can destroy existing constant-frame/zero-high facts: use original native bodies with an external machine-code test entry and assert their bytes exact. Initialize test status explicitly. Distinguish documented free-SP idle bus reads from consumed live return bytes; never suppress all hardware/source events. Preserve an earlier-stage bridge check when final selection legitimately removes its PHA. Final test-only edits change debug hashes: atomically preserve binaries and bind fresh final CLI emissions before transferring runtime evidence.


## R214: distinguish source calls, native calls and resident size

Keep natural private-helper optimization benchmarks and explicit-ABI native-call benchmarks as separate source profiles. A static source call may inline or become a closed recurrence; verifying only final output does not prove parameter-call performance was measured. For ABI calibration, inspect actual executed JSR/RTS, read full parameters from their physical cells/FP, check full AX returns and caller/software stack restoration, and reject missing-call mutants. Preserve public/configured general entry contracts while optimizing internal paths. See REAL_CALL_BENCHMARK_BASELINE_R214.md and scripts/run_real_call_calibration.py; subsequent compiler rounds should retain all30 profiles in build/opt-after/round214/profile-builds.json.

Native instruction-byte savings need not reduce PRG size. The module KERNAL bank-hardening census removes a one-byte transfer but gains one alignment-fill byte, leaving total PRG size unchanged. Always assemble and report code, padding and resident/loaded extent separately; preserve PC/padding guards until explicitly modeled. Census-only relocation note/operand integrity does not prove relocated public ABI or source publication behavior.


## R215: retained word packets expose larger private storage gains

A PHA/PLA shape can block existing operand selection and typed scalar cleanup even when the mathematical operation is already supported for TAY/TYA. Supporting the actual retained-call shape preserves real calls/parameters and can expose both const and mutable private words for reclamation: the explicit static nested profile saves47PRG/4working bytes and18.918% cycles. Validate actual source assignments (old RAM versus new AX), not just output/size. The four-family source checker observes5,955,584 physical boundaries and2,938,880 reclaimed-local assignments across278528 paired runs. An extra real PHA/PLA preserves all logical/root results on its witness but must fail the actual hardware journal.

Carry-based high formation is valid for all90 packed-BCD high constants with decimal low digit0..8, not just0..8. Binary/decimal high C/V are zero for both possible low carries. Native byte inputs/status tests must cover invalid low BCD values, while ASL/ROL word doubling remains a distinct D-clear source proof. Keep required live Y/C/V/NZ restores and worst-case branch/growth guards; do not infer arbitrary decimal equivalence for source-level shifts.

Opcode traces for all900 changed benchmark cases reproduce saved counts/cycles. Separate bias/word component CLIs retain all30 profiles; timings transfer only through exact images. Preserve all104 older first-class sources and both new runtime fixture baselines. R215 source/temporary/replay details and exact limitations are in BYTE_BIAS_WORD_PACKETS_R215.md.

The new stack literal fixture contains an inert selection note inside the raw matcher, and its TAY recipe also has tighter live-output cost constraints. Do not claim that ignoring the comment alone makes it faster. Future return-demand analysis must distinguish documented scalar return registers/caller-clobbered state from stronger existing root guards and actual internal callers, including forwarded-register facts. Never mark every RTS dead globally or treat runtime/KERNAL helper contracts as ordinary source calls without proof.

## R216: measure demand before enabling another cleanup

A more precise native private-return analysis is not automatically a useful optimization: actual350+30 image census finds zero extra literal/flag/transfer removals and zero eligible new ordinary static Y bridges. Keep it test/QA-only until a measured recipe needs it. Actual callee reads must include dependencies created by earlier entry forwarding, and a removed caller/nested-callee overwrite must invalidate return demand. All public/configured roots and AX/SP/I/D remain protected. An unrelated existing coinductive CFG query does expose four hot-loop LDX0 candidates missed by legacy conservative cycle rejection; prioritize that concrete target without relaxing returns. Mark the candidate itself and all prior removals before proving no reachable read. Source publications/unknown notes and call barriers remain consumers. CLV after byte-bound INC is an intentional V=0 restoration; a zero-trip loop need not have that V, so naive exit sinking is invalid. R216 records analysis/candidates, no new emitted-code or timing gain.

## R217: read-free cycles, mutation and fresh QA binaries

Pure dead-value cleanup may close a backedge with no read while still traversing every reachable consumer/exit. Mark the candidate's own write and all earlier accepted removals absent before proof; otherwise a disappearing write can create a false kill. Keep source consumers, unknown notes/effects and full actual call/return CPU protected. A separate late pass reuses the opt-in query without changing legacy callers or importing the unproductive private return-mask experiment. Four retained LDX0 candidates yield exactly one2-cycle instruction saved per header visit; all30 calling profiles and350 corpus inputs measured, memory unchanged. Source scalar results being byte-sized do not authorize X clobbers at returns. CLV remains intentional latch V restoration with distinct zero-trip behavior.

Build failure is a dependency stop: a strengthened QA guard initially failed compilation, but a runner reused the prior executable. That run was stopped and excluded. Compile QA to a fresh path, promote only on success, retain build source/binary hashes, and verify bindings in every runner. Final source/trace/adverse checks were rerun against the verified build. A stale executable's passing output is not evidence for changed harness source.

The next actual static byte-branch pattern has private mutable u8 delta RAM stores29/3/17 and a final ADC. New dead-X availability suggests register selection, but first prove sealed logical ownership, all definitions/uses/aliases, original full types and actual assignment publications. Borrowed X must die before any actual call/return/consumer, not merely at a nominal byte ABI result. Binary byte ADC commutation can preserve all flags with CLC; decimal/source-domain and source-memory observers must be explicit. Only reclaim storage after a complete typed whole-reference proof.


## Selected register values need real source assignment edges (R218)

An assignment marker is zero-byte assembly: a label immediately following it can share its PC, yet a branch to that label bypasses the assignment. Native PC alone is insufficient for assignment journaling. Require the actual predecessor defining instruction and its physical fallthrough; validate opcode/address/register and independently derive expected assignment count/values. Do not synthesize source publications from expected values. Audit unchanged markers separately for later same-PC entry labels. Actual CFG source liveness already retains raw marker/label order. General all-path private u8 selection may use a dead X and TXA/ADC after whole alias/type/owner/allocation proof; test actual ADC status before later flag kills. Native operand commutation passed arbitrary NMOS decimal primitive grids, while complete source remains in its own D-clear ABI domain. Six new unit tests/normal382 emissions/source+hardware proof/negative fault tests accompany measured one-byte RAM and12-byte PRG reclamation; source types/mutability remain intact.


## R219 availability and layout interact

A same-register/same-byte value fact can terminate at any real retained load or matching store on each predecessor path, even when branch arms have different actual values. It cannot terminate at an earlier deleted load or infer call preservation. Source-order removals plus own/all-removed NZ liveness retain actual raw ABI/source values. All-path backward walking must reject backedges unless a real definition is reached first, and preserve unknown source-note barriers omitted by size CFG. General technique reached37 corpus inputs rather than a benchmark-only name pattern. Smaller code can still slow loops: independently reproduce host hook interception semantics and actual instruction counts, then separate NMOS base/taken/page/indexed costs. R219 spreadsheet−16base/+52branchpage=+36cy;bytebound−52base/+256branchpage=+204cy. Keep both in history and target layout next. A native protocol trace must carry word seed and independent byte sample separately; collapsing the sample into seedhigh loses real input dimensions and is caught by saved per-case timing/oracle comparisons. Atomic QA binary binding and rerunning complete source proof required after correcting the runner.


## Closed linear word recurrences (R221)

For a wrapping u16 recurrence s'=s+i+b and u8 n, seed+n*b+n(n−1)/2 requires integer parity factoring BEFORE reducing mod65536. Odd: n*(b+floor(n/2)); even: (n/2)*(2*b+n−1). Dividing a truncated modular product loses the high bit. Reuse private existing words; preserve Y when old closure does, otherwise only existing final-TYA proof permits a shared factor path and restoration. Keep zero-trip flags, full index/state/seed/count and raw physical call ABI. Source summaries are hypotheses until complete native/source/alias/observer admission proves them.

Complete CLI-source QA must enter the actual enclosing physical function and execute its original prefix. A logical inline core can inherit high X and full readonly parameter aliases; poisoning or bypassing the real prefix manufactures failures/claims. Validate aliases independently against original complete typed caller slots and actual AST arguments. Decode actual opcode operand bytes, including ZP equates omitted from VICE labels and real indexed X/Y addresses. Never substitute source or CPU values mid-execution. A proven removed initial RAM reload can save zero-trip cycles even while the zero-trip semantic guard is retained: inspect measured cases rather than repeating provisional 'exact' claims.

Removing private old PHA/PLA traffic can change an RTS idle read of the free byte. Bind every permitted old site to the independently source-certified unavailable interval; validate actual SP/address/payload/LIFO/pop counts and retain all live stack and other visible journals. Exempt only the actual released-slot idle VALUE, never event/address/identity or arbitrary dead-stack bytes. Extra balanced hardware outside the interval must fail retained-edit identity. Literal fixture full-main spill counts can differ from core-only counts; report both accurately and separate native stack peak from IRQ reserve.

An optimizer that replaces intermediate snapshots needs earlier-stage inspection tests, not weakened source publications or skipped tests. A private test-only stop/view in the shared pipeline may suppress precisely that transform while ordinary CLI remains final; rerun final actual CLI examples to prove it active. Do not mutate fixtures to hide changes. Retain code-size and count1 regressions (R221 +44–50B/+22–30cy) alongside long-loop gains. All prior corpus/application images can remain exact despite a large isolated gain; that is not application progress. Continue broader loops, software stack and application proof coverage.


## Source-backed unread saved-frame links (R222)

A fixed numeric arena store is not a link identity. Bind the complete two-byte pair to the original declared caller frame end, source call edge and exact callee FP; include full hidden/argument/scratch allocation in frame size. Require both source knownFrameOffsets and actual native singleton FP/SP at the two stores and callee entry. Neither source annotations alone nor observed constant payloads suffice. A global read/alias exclusion must retain both bytes if either is read, including RMW, aliases, indirect/indexed and currently unreached unknown contexts. Preserve link capacity/reservations/traps/full parameter storage and actual calls. Remove only stores first, then let existing source-aware dead-value proofs remove their real producer loads; do not relax raw ABI.

An independent source audit can enumerate all original ABI call contexts from main. Mixed-context functions must remain mixed, while only each selected caller/callee needs a singleton. For actual literal corpus replay read every parameter from actual runtime FP plus its original full typed slot; never force one context into a mixed function. R222 covers stack-mode main, custom ZP pointer bindings, usize/bool/byte/word calls and static/stack bridges this way. Readonly/published metadata never replaces the actual source/call/memory proof.

There was a QA distinction between an FP/SP change later overwritten before use (safe for the link deletion) and a wrong actual callee-entry FP/SP (must reject). Test the real obligation, not a coincidental instruction shape. Source-aware retained whole-emission certificates and independent literal/native traces explain every R222 byte/cycle: four removed instructions,12cycles per execution; no extra branch/page claim. The external harness's relocated JSR operands are exact supplied CODE; validate those four bytes explicitly instead of comparing them as ordinary external data. No generic memory or hardware idle mask is needed: no hardware instruction changes, actual JSR return bytes get independently checked identities.

R222 saves4.37–5.42% and10B in four stack profiles, plus120B/732cy in four corpus inputs. Arena/frame/work/ZP/high-water/hardware budgets stay; two fewer distinct timed-written link bytes are not allocation savings. Unchanged full applications are still an optimization gap. After this reusable stack step, prioritize region effect/alias/layout coverage and broader application loops rather than more small transfer/link tuning. Keep original/prior/additive histories and every R221 short-trip/size tradeoff visible.


## R223: source range hypotheses must stay distinct from application safety

Use the complete original AST and original unsigned widths to join returns/branches/pure calls with bounded proof work and modular enclosures. A useful scalar bound does not prove pointer origin, alias separation, native ABI, image/layout, IO or IRQ safety. Real complete-app helper calls are stronger evidence than a rewritten sample; retain full word domains, unrelated registers and actual JSR/RTS. Current char lowering differs by static/stack path (A=1/65 for 'A'); enclose both until a separately reviewed correctness change. Runtime array indexing is unchecked: Game.move_count/history bounds require reachable-state proof, not array declarations or intended game rules. Main app guards stay conservative. All named host Mach-O sections and386 normal target images are exact; no new target speed/size claim or promotion. Next per-access pointer origins and preserved native regions, not global asm/observer exceptions.


## R224: per-access origins are conditional until the consumer proves contexts

Expose a shared original-expression range query with typed proved bindings instead of cloning functions or narrowing source parameters. Keep literal pointer origins separate for each actual access/call edge; preserve full child widths, volatility, single/many pointers and half-open end65536. Check scaling/base/last-byte wrap with host-wide arithmetic. A local query must explicitly leave all-context joins, lexical reaching definitions, alias/native carriers/effects/image/IRQ proof to its consumer. Do not conflate an unrelated Board access with the screen/color literal pointer, or infer Board ownership from that separation. Source pointee bytes do not describe dummy native bus reads. Actual unchanged renderer proof separately counted373248 color-store reads and746496 ordered writes.

Save actual complete-app kernel inputs and physical body entry/return timings for later optimization comparisons.4608 original drawBoard cases establish40683..49557body cycles and7additional HW bytes, excluding12external harness cycles. The initial6-byte hardware expectation omitted pixelOffset's actual PHA/PLA spills; diagnose at native PC/SP, correct measurement, rebuild/source-bind and rerun, never weaken or mask actual stack behavior. Bounded full byte carriers are not exhaustive9-cell board/context/state proofs. Avoid indefinite enabling analysis: choose a concrete ordinary loop/address consumer or another broader recurrence with existing complete admission. No new target gains here.

## R225: measured closed affine sums (2026-12-10)

Parity factor before word modular reduction; reconstruct final source index and raw binary flags/last hardware spill, not only arithmetic result. Reuse complete existing admission, cap growth against compact running-term fallback, then reprove aggregate image visibility/separation/declared limit because a previously shrinking pass can now grow. Full source/native/actual call certificates cover both changed inputs;3563520 recipe pairs/107008 whole-program pairs and74VICE cases pass,1535Zig/fullhost/74sections green. One old fixture+90B/−9369cy; new runtime static3sum+260B/−3484032cy (84.16%), working/HW/ZP unchanged. Retain64 count0..3 regressions.30 matched ABI profiles and both complete apps unchanged; original321 history−6525B/−121963cy. No whole-app or competitor percentage.

Saved compiler already rejects full-word stack-loop benchmark additions with distant conditional branches; archived experimental source/asm/diagnostic is a correctness/enabling follow-up, not a valid stack performance result. Keep multiplication unsupported. Existing matched stack/static/explicit-call examples remain measured. No source narrowing or refactor rollback. Final compiler bb8ed76c…; frozen round225 record and installation.json bind promotion. Main thread only, overall optimization goal remains active.

## R226: stack condition range and canonical branch opportunity (2026-12-10)

Stack fallback conditions/for guards must use adjacent predicates and absolute distant edges, regardless of source body size or optimizer admission. Existing word-boolean removal consumes this canonical form: six prior fixtures net−132B/−3389cy; four wins and two retained short-for regressions (+6/+3B,+11/+5cy).30 matched profiles/both apps exact; original321 history−6526B/−121991cy.1537Zig/fullhost240pass/74sections, actual original source/native/VICE evidence green; source-bound normal ba53179f…. Saved R225 stack sums genuinely failed assembly; no fabricated old timing.

First-class full-word additions static/stack pair differs ONLY by ABI/arena:920/1214B and15644288/28914688cy over256cases. Static loaded918 includes27workingB; stack loaded1212 includes2workingB PLUS256B arena reserve/11B observed write high-water. ZP2/6B, additionalHW4/6B. Real six helper calls/full countbyte+seedword checked; no input/CPU substitution. Keep prior111 source archives unchanged and add three (114total). Preserve R225 multiplication-form sample. Next choose broader word-loop/stack traffic or a concrete regional application consumer from measured native output; no application speedup claim, no unsupported multiplication relaxation, main thread only/goal active/no commits. Frozen R226 record/install evidence controls promotion.

## R227: typed byte extension in real word comparisons (2026-12-10)

Consume `u8` as a virtual zero high byte, preserving the actual word high comparison and both operand orders. Shared selected frame planning/emission removes only now-unused compiler math scratch, with an EXTRA hardware-observer guard: general mixed staging/return addresses can be visible on HW page. Initial unit caught that omission; fix code, not test. Legacy mixed-always-two-scratch test now asserts stable mixed0/frame3 and effectful2. A test-only change altered normal binary identity, so final169eeaf6… ordinary evidence was refreshed; earlier2d7b… trials remain separate. Full source types/calls/public/module/ABI and rejection of unsupported stack exports/operators stay.

R226 additions stack−36B/−1569792cy over256cases (5.43%); new mixed mask stack−145B/−113440cy (29.12%), static controls exact. Mask arena256B reserved stays, observed write high-water6→4B; word2/byte1/bits1 source fields unchanged, compiler scratch2 removed. No case regressions. Prior355 corpus one−25B/−18816cy,354 exact; added recursive/value fixture−315B/−26393cy.30prior profiles/full apps/modules/sidecars/114 sources exact;117 archived source files after additions. Original321 history−6526B/−121991cy unchanged.1541Zig/fullhost241pass/74sections/133VICEcases32steps,536576 whole-native pairs/2146304 actual calls and12877824 parameter bytes perphase plus real sum/fixture witnesses and12 native/source adverse cases green. No HW-bus-journal/raw cross-ABI flag equality/QA-distribution or application speedup claim.

Prioritize actual complete-app consumer next. Tic-tac-toe's two asm blocks are only own-byte loads and fixed border/color stores; inspect bounded effect/layout summaries and exact native CFG/trap blockers for a SELECTED transform using4608 renderer baseline. Do not bless arbitrary asm/BRK, treat conditional Board spans as all-context proof or keep adding analysis without target output changes. Public/module/frame observers retain code; first-class ABI/arena examples stay, no source narrowing or flags. Goal active/main thread only/no commits; frozen R227 record and installation.json control promotion.


## R228: application leaf coverage (2026-12-10)

Reuse existing all-predecessor RAM availability/NZ-death and exact word packets with a concrete closed leaf admission. Literal bounds alone missed possible observations through application-owned Game/Board objects: close EVERY native immediate/indexed origin over its full containing frame, source index scaling and dummy-read page, and bind intervals to actual64tass addresses. Unknown origins/control/ASM/IRQ/HW/public/module/configuration decline. Bounded source ASM owns only byte loads and fixed border/color stores; its native preservation prologue stays. Keep fixed leaf extent with padding after RTS so source frames, entries, caller return bytes and policy artifacts remain exact. Do not generalize this to calls or whole-app movement without another proof.

Actual unchanged idiomatic Tic board renderer−5.315%cy over4608cases, startup/first-render−4.022%; original by-value Board startup−4.015%. Sizes7677/7518B and named working storage unchanged;48/84instruction bytes become equal padding. Two existing corpus images change at fixed size,354images/all350hostmetrics exact.30profiles7070freshcases and both static/stack benchmark pairs2048pairedcases exact;117sources/103modules/818sidecars retained.1547Zig/fullhost/74sections,7511046 source/native pairs,6source fallback controls+native fault rejection and four full interactive normal-IRQ VICE runs92steps green. Original321 history remains−6526B/−121991cy; no competitor/full-interactive speedup claim. See APPLICATION_LEAF_REGIONS_DESIGN_R228.md/frozen record/installation.

Provisional word-packet trial270cy/board grew to a5.3% gain by using the existing RAM pass. Owned-origin/IRQ guards were strengthened before promotion; QA fixture syntax/closing-line, runtime span and second-app census issues were corrected with logs retained. Preserve both full Board ABIs in future proofs. Next prioritize drawCell's repeated full-word offset loop, safe private explicit-static/stack recurrence coverage, and measured stack staging; no analysis-only round or unrelated features. Goal active/main thread only; no commits requested.

## R229: recurrence coverage in declared static roots (2026-12-10)

Original repeated-index AST chains2..16 now reach the existing exact affine native matcher/closed recipe. Explicit static policies remain retained roots with complete full-width cells/real calls; every policy/default must be static. New admissions exclude source CPU/HW observers because later passes can change caller-clobbered Y. Preserve other return bits/full final CPU and ALL actual hardware events after independently verifying own return bytes; do not call raw Y equal. Shared whole-image/layout/growth/fallback checks stay.

Same static additions920→1037B/15644288→6228096cycles (60.189% fewer) over256cases, working27B/HW4/ZP2 unchanged; loaded+117B. Keep16 count-one regressions+40cycles each. Stack1178B/27344896cycles and both comparison siblings exact; cross-ABI gap includes different loop lowering.356corpus images/350hostmetrics,30profiles7070freshcases,103modules/818sidecars/117sourcearchives and both complete Tic apps/Spreadsheet exact. Original321 cumulative−6526B/−121991cycles unchanged; R228 app gains remain prior history.

1550Zig/fullhost/74sections,74240 actual full-source native program pairs/445440real helper calls and2672640full physical parameter bytes perphase; five exact fallback controls and native arithmetic-fault rejection; four normal-IRQ VICE runs43cases/eightsteps green. Final normal source-bound compiler c91da60a…; provisional138ad2… and strict raw-Y trial retained. See DECLARED_STATIC_AFFINE_DESIGN_R229.md/frozen record/installation. Next: original remaining sum256 temporary/eight self-doublings, declared-stack loop/frame costs, then measured complete-app offset/address consumer. No new flags/syntax/source rewrites, no subagents or commits; broad goal active.

## R230: exact self-doubling source chains (2026-12-10)

Broaden the existing affine source/native matcher rather than inventing a multiplication AST: full loop-local word initialized from index,1..15 exact self-add assignments, accumulation/literal, unit step and immediate function return. Resolve the complete temporary and disjoint full source cells. Preserve observer/static-root/public/module/placement/image/growth proofs; original word temporary lifetime ends inside the loop.

Original static additions1037→1049B/6228096→685056cycles (89.0006% fewer), no256-case regressions. Loaded+12B/working27→29B: the unused full temporary declaration stays, whereas old downstream forwarding reclaimed it. Keep this memory regression visible. HW4/ZP2 and stack1178B/27344896cycles unchanged; both comparison siblings exact. Separate original additions baseline920B/15644288cycles now95.62% fewer with+129B/+2workingB, not a pure ABI overhead score.356corpus images/350hostmetrics,30profiles7070freshcases,103modules/818sidecars/117sourcearchives and complete apps exact. Original321 history−6526B/−121991cycles stays.

1552Zig/fullhost/74sections,296960 full native pairs (original8 and QA1/3/15doublings),1781760actual calls and10690560physical parameter bytes perphase. Changed third-helper returnY caller-clobbered; first two fullreturnCPU/allentries/fullprogramCPU/allorderedhardware events and raw remaining bits match after actual return-byte validation. Seven source fallbacks+new ADC255→254 fault rejection,43normal-IRQ VICE cases/eightsteps pass. Initial inventory name_owned/elision-comment QA failures retained; no production workaround. Normal32870d84…/frozen record/installation bind promotion; see SELF_DOUBLING_AFFINE_DESIGN_R230.md. Next: actual stack word RHS pushes/staging throughC900, shared typed direct operands; then stack recurrence/full app offset loops. Main thread only/no commits, goal active.

## R231: shared direct stack word operands (2026-12-10)

Reuse numericSlot RHS selection and the existing direct-word result emitter for compound-LHS word add/sub and word +=. Preserve original evaluation order, relative FP and all frame/arena reserve/capacity/trap/full-type/call contracts. New routes use the existing complete stack/image/HW observer guard; module/public/placement/frame/ZP/CPU/code observers retain exact old output. Keep scratch reserve because children/relative accesses need it and context proofs depend on full frame sizes.

Original stack additions1178→998B/27344896→17687296cycles (35.3177% fewer), no256-case regressions. Loaded−180B/working2B stays; arena256B/frame9,9,11 stays, observed write high-water11→7B/HW6→4B/ZP6 stays. Existing arena forwarding now keeps full word term in AX, not stale RAM;16699392independent source word publications checked. Static1049B/685056cycles and both comparison siblings exact. One356input fixture−16B/−30cycles,355PRGs/349otherhostmetrics exact.30profiles7070freshcases/103modules/818sidecars/117sourcearchives/fullapps exact. Original321 history−6526B/−121991cycles unchanged.

1555Zig/fullhost/74sections,369152full native pairs/1920000actual calls and17418240full parameter bytes perphase; ALL actual entries/returns/fullprogram rawCPU exact, full source FP/frame/capacity and logical word values checked. No raw private HW/frame equality claim: traffic intentionally differs; all actual JSR/RTS/PHA/PLA payloads/caller stack validated. Additional relative recursion uses changingFP/full15Bframe/source5Bparams and checks each parent link; static root link already elided by prior compiler, do not assume all roots have a two-byte link. Six exact fallback source controls/four native rejection controls,52normal-IRQ VICE cases/10steps pass.

Final6578212a… refreshed after legacy word-push assertion changed; test now also preserves compound RHS/byte staging and full scratch sizes. Provisional5d806591…/logs remain. QA compact out.*= rejected by existing lowering; formatter-style out.* = accepted by both. Keep parser gap separate; no syntax relaxed. Normal versus VICE label-format QA binding corrected. See STACK_WORD_OPERANDS_DESIGN_R231.md/frozen record/installation. Next: closed recurrences in declared stack loops, then measured full-application offset/address consumer. Main thread only/no commits; goal active.

## R232: shared closed affine stack sums (2026-12-10)

Reuse original sourceShape/closed arithmetic with a native stack packet certificate and stack-specific exit. Source all-context FP AND actual native FP/SP must agree; full frames/params/capacity/traps/calls/roots stay. Only exact canonical word latch permits Y=count/C1/V0 restoration; zero-trip V/Y remains. Intermediate values unavailable, no old term snapshots invented. Global zero-byte aliases keep shared symbolic +1 operands parseable; equates inside code made byte costs unknown, so fix placement rather than parser proof. Numeric VICE label mode is needed to independently bind equate values. Unknown/joined/recursive FP/public/module/placement/ASM/IRQ/HW/code/frame/ZP observers retain prior code. Aggregate growth repeats image/limit/separation/pointer checks.

Same stack additions998→1063B/17687296→714912cycles (95.9580% fewer),+65loadedB; working2B/arena256B/frames9,9,11/highwater7/HW4/ZP6 stay. No grid/per-helper sampled count0..255 regressions; saved full body curves show0/1/2/3 improvements too. Static1049B/685056cycles and both comparison siblings exact; shared math but distinct exits/caller lowering, no pure-call-overhead claim. All356corpus images/350hostmetrics,30profiles7070freshcases,103modules/818sidecars/117sources/fullapps exact. Original321−6526B/−121991cycles unchanged. Keep every old baseline/regression separately.

1559Zig/fullhost/74sections,74240fresh source/native pairs/445440real calls and2672640full parameter bytes perphase; full program/ALL raw entry-return CPU exact.16699392saved term AX publications checked; current closed loops have none, not fake RAM. Every actual call/stack payload/caller stack/source outputs/FP/capacity bounds checked. Eight exact source fallbacks/four native rejects,52normal-IRQ VICE cases/10steps pass. Relative QA source/image exact R231; historical294912pair witness not recounted fresh. Normal94a79105…/frozen record/installation, see STACK_AFFINE_DESIGN_R232.md. Next choose concrete full-app pixelOffset/word/address consumer using existing range/access/leaf-origin facts and renderer witnesses, then relative recurrence proof. No new features/flags/subagents/commits; broad goal active.

## R233: bounded selector additions and honest fixed-extent tables

Inspect the real native/source consumer before choosing a strength reduction: Tic pixelOffset has conditional +40 rows and membership-selected +1/+2, not multiply-by40. An original-source/native-packet matched terminal lookup can reuse R228 admission and preserve all raw registers/flags, full private word stores, PHA payloads and caller bytes. Default carry requires the original final CMP to be the maximum key; zero table holes mean no arithmetic/write, so reject literal zero increments. Guard the whole byte domain, restore index-clobbered X, retain Y and check decimal contexts. Do not infer any bound from a u8 argument or array declaration.

New compiler-owned table origins must be proved separately: original full-frame source/index/dummy-read enclosures still exclude the entire changed old code span; the new guard-bounded table intentionally occupies that span. Do not weaken the shared original-origin check, or feed the new table back as if it were an original source alias. Fixed extent trades51 live code bytes for9 readonly bytes/42 new padding; prior30 padding stays. Code/rodata maps change (readonly span includes padding); following labels/data/caller returns stay. This is2.26% renderer speed with zero image/RAM savings, and selector1 regresses4/3cycles. Keep that curve visible.

Actual original main startup and original renderer callers are distinct from isolated full-word leaf input-injection proof; name both scopes. Here all raw AXYP/SP/fullHWpage and ALL ordered writes match, but readonly instruction/data read journals change. Never inflate accumulated native QA cycles into an application percentage. A test-only source edit can still change a normal debug compiler hash: settle tests before final source-bound build and regenerate evidence on a stale hash rejection. No parser change is needed for an inline-asm fixture with incorrectly joined closing lines. Next row merging needs an explicit intermediate write/flag/observer proof; current successful endpoint equality is not permission to drop it silently.

## R234: complete nonleaf consumers of existing address recipes

A fixed-extent nonleaf region can preserve real JSR/return bytes when every JSR precedes every changed instruction. Parse size separately, then prove internal named branch targets/unique labels/no external interior references/real source callees; size completeness is not control proof. Branch target bytes before edits may relocate even while instruction widths/actual JSR PCs stay. Audit exact JSR addresses/bytes and symbolic prefix instructions, not false whole encoded-prefix identity. Keep saved bytes as unreachable tail fill and all following frames/functions/maps exact.

Reuse existing direct-base/captured-AX matcher/emitter rather than duplicating arithmetic. Full ordinary source base/index/V words and uniquely owned canonicalPpair must be disjoint; complete source/native origins still avoid changed code. R233 introduced guarded table is separate compiler data, with its own0..8/dummy-page bound, not an original unbounded source origin. By-value Board's global full-frame/dummy enclosure overlaps the candidate: preserve fallback until real native copy/range/address proof exists. Array width alone is not a bound. An incomplete native index object blocks direct-base folding but can still permit the older captured-register-only recipe, which moves no original source loads and keeps allP/Vwrites.

Direct-base folding drops only two transient compilerPpreloads. Native relations should identify those exact old opcode PCs and validate addresses/values, then compare every remaining ordered source/HW/finalP/Vwrite, rather than masking allZP traffic. Check mapped actual packet boundaries/fullAXYP/SP/PV/fullwords/pendingPHA/fullHWpage plus all physicalJSR/RTSbytes. Additional isolated full-word/decimal packet injection is explicitly local proof; actual complete main/renderer/VICE remain separate source witnesses. Here7.35% renderer/6.31% startup improvement uses52code→52padding/noPRG/RAM/ZP saving.324fewer transient writes/board do not free pointer bytes. Prior selector short-case regressions stay in history. Next measure software-frame guard/link/call traffic against retained profiles using existing source/native FP+SP proofs before undertaking costly new relative-loop analysis.

## R235: loop frame lifetime is distinct from ABI frame size

Common overflow guards were already gone; repeated SP reservation/pop remained. Move invariant private SP stores outside a closed loop only when original all-context source plans and actual native FP/SP agree at every real call/return. Track old callerSP=base versus newSP=top between calls honestly; retain original callee boundaries/full frames/link capacity/traps. Reservation lifetime grows without freeing memory. Indirect effective-address bounds are insufficient if computing the address reads SP; inspect pointer-pair aliases separately. Stack loop labels use start/end and separate condition-body namespaces.

A validated declarative width annotation is not a source publication. Recognize only its complete current schema; unknown/register-bearing fields remain barriers. Reuse existing source-aware producer cleanup to preserve raw ABI rather than deleting whole setup packets mechanically. All33 actual original/additional sources bind shared pre-loop stage exactly to saved normal assembly, isolating the pass. Original types/AST/frames stay.

Retain per-trip tradeoffs: fourteen rows improve3.7–8.1%, but239zero-trip cases cost10cycles and16masked-one-trip cases cost2; oneprofile+2B. Working/arena/high-water/ZP/HW do not shrink. Native whole-main wrapper peaks include an extra JSR, so differ by2 from timedbenchmark convention. Each relocated image must validate its own hardware return bytes; do not assert full private HWpage identity.97,860nativepairs/6,859,200sourceboundaries/23,806,760fullstackparambytes perphase plus fullhost/54VICEcases prove behavior; accumulated QAcycles are not application timings. Three full apps remain exact. Next choose broader loops/stack/app coverage by dynamic benefit/proof effort. See LOOP_STACK_RESERVATION_R235.md.

## R236: source-order indexed data proof and ignored ordinary dummy reads

Independent conservative address intervals can overlap even though native storage is structurally after a complete edited function. An offset-zero frame anchor after its code end plus full physical X/Y0..255/nonnegative offset/no wrap/ordinary0200..7fff bounds proves all actual indexed data accesses stay after edited code. The NMOS wrong-page read may reach earlier code, but its value is ignored and its entire page must remain ordinary RAM. Retain complete source/immediate origins and physical/code/IRQ/ASM/ZP/HW observer guards. Do not infer0..8 from Board9 or promise bus-value identity. Other consumers retain the old guard.

Actual by-value app two original LDA/STA operands bind to identical PCs6545/9037, base6615/fullframe18B; real full-index addresses6615..6870, dummy6400..6655.32768actual instruction pairs cover full index×64status;6400only-dummy value differences leave rawCPU/cycles/data/writes/readaddresses exact. Reusing R234 arithmetic gives7.39%renderer/6.31%startup gain with52code→52padding/noPRG/RAMsaving. All31sourcefunctions instrumented but13observed: name actual coverage, not all31executed.37408nativepairs/1763616sourceboundaries/5439360fullphysicalparams perphase plus fullhost/23interactiveVICEsteps.

The stack-oriented planner rejects some inferred ordinary static app aggregates, so QA must use untouched source/type registry plus actual native static frame bindings; never manufacture a narrowed AST to make a planner fit. Explicit root imports ensure filtered new module tests execute; an initial three-import-only run was not proof. Full1571suite passes. Preserve R235short-loop costs/history; next broader loops/recurrences/address work versus residual nested frame traffic by benefit/proof effort. See INDEXED_ORIGINS_R236.md.


The 2026-12-10 comparison pins installed R236 at30e8e539a9f8. Against
R212, unchanged original/pointer Tic-Tac-Toe sources save14.48%/14.26%
renderer cycles over the same4608 board/cursor/CPU contexts, with no case
regressions and fixed7518/7677B images. Fresh independent source-formal,
ordered glyph/color-write and real-call checks reproduce the accepted
regional results. Preserve the distinction between renderer-body timing,
interactive behavior and whole-game elapsed performance. Fewer live code
bytes become padding here, so this has no image/RAM saving. Sidetris and
Spreadsheet images are still exact R212 controls. Static leaf and reduction
gains carry50B/80B growth and short-trip regressions. The additional matched
ABI family uses retained R231 because R212 emits out-of-range branches for
its stack affine source; keep that baseline separate from the daily cohort.
Evidence is in optimization/analysis-2026-12-10.json and the dated outputs.


R237: source-complete regional branch simplification can safely cover calling loops when every actual JSR validates its own relocated return payload, with only JSR high/low ordinal roles normalized. Preserve raw source AXYP/SP/formals/PHA/PHP and all ordinary writes. Compiler-generated guarded tables need original-plan/native guard/immutable-owner/literal certificates before any origin-analysis projection. Merged label aliases may reorder map code.labels while preserving membership/layout. Final test-only compiler changes can reuse fast executions only through exact final target-byte/label/map re-emission, retaining original development hashes. Both full Tic renderers improve~2.35%, startup~1.85%, zero sampled regressions, no PRG/RAM saving. See REGIONAL_CONTROL_R237.md. Next rank broader loops, residual software-stack overhead and actual application consumers by measured gain/proof cost.


R238: private call facts require two independent predicates: actual native register preservation AND no may-write alias of the tracked ordinary byte. Source purity/type signatures or ABI clobber conventions are insufficient. Leaf-to-caller actual instruction unions cannot bootstrap recursive summaries; indirect/indexed/numeric/unknown effects kill facts. Shared Context/prepare/admits preserves the exact R237 source/native/lookup guards, independently bound to the saved normal CLI stage. Consumer-specific PHA/PHP/PLA handling can preserve X/Y facts because hardware-page effects are disjoint from owned0200+RAM cells, while existing default passes remain unchanged. Strict predecessor meets/NZ death still apply. Both full renderers save684cycles/board (~1.9%); no PRG/RAM saving, tail fill18/24B. See CALL_AVAILABILITY_R238.md; next rank broader loops/address work and remaining software-frame setup.


R239: dead SP/FP writes need overwrite-before-ANY-read on every forward path, including the address computation of an indirect pair even if its pointee is disjoint. Calls/RTS/traps/unknown notes/cycles pin state. Reverse selection must skip removed overwrite witnesses; source-aware dead-producer cleanup is separate. Full final source FP/SP/capacity/branch/layout proof independently revalidates. Actual last-call formal/CPU/write checks remain unmasked. This yields real4/40/24B PRG reductions, not tail padding; frame/arena/high-water budgets stay. First-class ABI examples intentionally repeat six/four real calls/output passes; native checks must model that exact original behavior. Fault runs need independent output-case paths. See TRANSIENT_STACK_STORES_R239.md. Next high-value candidate: pure recurrence prefix summary with one original final complete stack call, proving skipped effects and mapped last-call raw state rather than narrowing source helpers.


## R240 retained real-stack-call prefix

Shared linear wrapping-word arithmetic can summarize the first n−1 pure iterations while leaving the original full last call and latch. Current final guarded candidate907cb874… gives89.62–89.95% fewer sampled leaf-stack protocol cycles with130B growth; working/arena/high-water/HW/ZP unchanged. Four source profiles change, not the complete apps or original matched example pairs. Preserve192 sampled9-cycle short-count regressions, decimal30-cycle gate costs and all older regressions. Native200208 whole-source pairs map ONLY the retained private call to its last logical original call; full raw CPU/FP/SP/formals, own return bytes and final data/HW/arena compare. Never claim identical dynamic call counts/intermediate journals or a per-call ABI gain. Pure native read/formal/all-path definition proofs, decimal fallback and final entry/RTS FP/SP reproof remain mandatory. Final guard changes production admission compared with prototype;34 target byte bindings retain honest provenance. The old all-n verifier's expected rejection is preserved and shared verifier unchanged. See STACK_RECURRENCE_PREFIX_R240.md and frozen record for completed gates and installation. Next select a measured safe application loop/induction consumer versus broader nested-prefix frame reconstruction by benefit/proof effort; goal active/main thread only.


## R241 shared regional value/control consumer

Existing boolean retest folding alone can regress actual layouts: idiomatic4608draws+35008cycles/3560cases max+72, preserved and not promoted. Sharing source-aware dead pure values and bounded local JMP-chain bypass resolves it. Final measured original/idiomatic renderers161282630→159762506 and162231150→160380830 (0.94/1.14% fewer), no sampled regressions. PRG/working/HW/ZP unchanged;34/80B net new padding is not loaded-size saving. Original full source/types/frame/call interfaces stay.1,492,518 fresh actual native pairs/all31functions, full raw boundaries/formals/source writes/own returns and independent Boards pass. Fresh34unchanged original profile/static-stack controls reuse R240 timings by exact image/asm/label/map identity. See REGIONAL_VALUE_CONTROL_R241.md/frozen record for final gates/installation. Keep source/unknown notes live, reject cycles/range on jump threading, and never let deleted producers supply kill witnesses. Next prefer measured loop/address induction versus broader shared control facts by benefit/proof effort; main thread only/goal active.


## R242 full-word loop-formal invariants

Actual original/idiomatic renderers159762506→153707594 and160380830→154325918 over4608boards:1314cycles/board,3.79/3.78% fewer, no sampled regression. Startup41846/41826→40532/40512. Full private u16 formal copied once before positive range, actual13-instruction word/byte packet and all source/typed interfaces/real calls retained. Selected private stores162→18 per Board; native split journals retain every119752value-changing transition, full actual call formals/raw CPU and all other source/HW writes.217source-bound final candidate2af10bf…;1597units/fullhost/74sections/1492518fresh native pairs/46interactiveVICEsteps and controls in frozen record. PRG/working/HW/ZP unchanged;1livebyte becomes padding, whose reported code allocation stays fixed. All34static/stack profile/pair controls fresh byte-exact, accepted timings reused honestly. Write invariance must distinguish ordinary readonly/dummy reads from value-changing indexed writes; same-segment following unsigned indexed writes cannot write backwards, but symbolic origins/unknown/earlier writes remain guarded. A separate linear-prefix proof excludes any early read of the hoisted formal. Next byte-formal hoisting crosses a real prefix helper, so must prove read+write disjointness with guarded table bounds; the write-only invariant query is insufficient. See LOOP_FORMAL_INVARIANTS_R242.md. Goal active/main thread only.


## R243 invariant byte formals across actual calls

Full actual private byte/enum/bool argument publication can move before a positive loop only with complete source/native write invariance AND no earlier reads/writes across every prefix instruction/transitive call. Actual guarded readonly table windows need NMOS dummy-read proof: earlier wrong-page addresses can observe earlier frames, so current admission requires target frames after the table in the same monotonic RAM segment. A source-reordered real table/certificate test must decline. Shared word proof helpers now take explicit widths/skipped stores, retaining original word guards. Final dad99cbf… saves1476cycles/board (4.425/4.407%) in both complete Tic renderers, no sampled regression, no PRG/RAM/HW saving;3B more padding each. Exact source/CPU/formals/calls/finalRAM and all47408ordered value changes pass; physical selected stores1749276→194364. R242 word stores remain in ordinary ordered journal. Exact unmodified checker reused with newly bound byte-formal plan; no fresh native-build claim. Next compare private configured-static application admission versus remaining scratch/stack/recurrence traffic by measured benefit/proof effort. See LOOP_FORMAL_BYTES_R243.md/frozen record; goal active/main thread only.


## R244 finite parity membership

Source-bound {0,2,...,last} byte predicates can use an unsigned range/parity test without narrowing u8 values. Production512byte/incomingC evaluations prove actual old result+A/C/N/Z; whitelist proves X/Y/V/D/I/SP/memory unchanged. Current false disjunction also sets C, so SEC stays. Preserve old zero prefix/fast suffix addresses with exact interior unreachable NOP padding; no fresh labels/parser exception. Original assembly label order stays, while map alias-order can change when unused labels merge. Final42992d05… improves4608renderer totals0.407/0.401%; labeled54legal-value/cursor samples2.090/2.061%,36improved/18exact. No sampled regression/startup gain/PRG/RAM saving. Zero projected formal addresses in native plan: all ordered writes/raw sourceCPU/fullformals/finaldata/HW exact, realcalls/ownreturns fixed.1604units/fullhost/74sections/1492518native/46VICEsteps pass. Audit-only selected-source-name shadow fixed before freeze with unchanged execution inputs and explicit refresh proof. Next capture high-zero hoist reuses loop invariance, estimated450cy/Board; larger private local coalescing/inlining require real observation/SP/HW certificates, not arbitrary masks. See PARITY_MEMBERSHIP_R244.md.


## R244 independent comparison refresh against R236

Frozen installed `42992d05b856…` is the analysis identity, independent of live source edits. See `optimization/analysis-r244.json` and `outputs/zeropage-analysis-r244/`. Fresh unchanged full-source renderer totals improve13.118/13.244% versusR236, all4608cases each faster, same7518/7677B PRGs. The54case valid-game sample subset improves17.21/17.22%; keep it separate from the full byte-domain cohort and from full-game/FPS claims. Static six-family rankings remain unchanged; leaf-stack improves89.948% with130B growth and48/225cases9cycles slower. Its pure-prefix loop summary does not establish cheaper arbitrary stack calls. Nested-stack still costs36.15times static on its whole-operation protocol. Original/wrapper/tuned Sidetris and spreadsheet remain exact controls. Strict356-image corpus saves92B and30039hostcycles with median0%, not a representative application speedup. Fresh10915benchmark/18432renderer calls and46normalIRQVICE steps;330SidetrisVICE steps transfer by exact image identity. PreserveR231 supplemental ABI baseline and reportR236 deltas separately. Fixed Oscar1.32.273/Prog8 12.3.5/LLVM-MOS23.4.0 pins are for continuity, not a current-release ranking.


## R245 capture high-zero and checked host throughput

Full usize capture.high can move once after actual zero counter initialization only with positive literal2..255/header/latch/all-entry/disjoint full-word/native-body+transitive-write proof. Crossed prefix contains only header/lowstore, no early high read. Drop body LDA0 only with A/NZ death before any consumer; keep it on observation. Revalidate to transform multiple eligible loops, no new labels. Both complete renderers save450cy/Board (1.417/1.411%), no regression; startup38606/38586.2Btailfill/noPRG/RAM/HW saving. Separate exactly one capture-high ordered value-change stream, not an ABI formal; all full formals/other writes/rawCPU/finalRAM/actual ownreturns retained. Default high0 writes874638→97182 with0transitions;18432explicit1/255seed stress pairs and3faults check initialization without claiming patched-image timing wins. Forfuture non-idempotent private store coalescing this journal is insufficient; require actual read/observation equivalence and no-escape/first-read/lifetime proof. Do not assume capture lexical lifetime from grammar when backend lookup can be function-wide.

Same-source checked ReleaseSafe CLI a0154858… vsDebug2f99bbb8…:42exact target emissions/five diagnostics, appcompiles~8x/smallpairs11–13x faster in local3sample medians, lower sampledCLI RSS. Isolated checked Peddle runner147.25→22.58s with350metrics/outcomes exact.1610Safeunits111.76s vspriorDebugminutes, butreportedtest executionpeakRSS5G vs1G. No build defaults/newsourceflags changed; usefastprofilewithtargetedDebugownership tests. Modecomparison exposed one real partial test6502 assertion AST leak: Debugtest failedwithleak, parseTest6502Stmt errdeferexistingASTfree fixedit, unsupportedsyntaxstillrejected. Preserve final-source bindings/development evidence separately. See LOOP_CAPTURE_HIGH_R245.md/frozen/install evidence. Next private pure-helper X/high-store merge beforetableguard versus broader stack/recurrence/inliner work by measured value/proof effort; goal active/main thread only.


## R246 private local high-store coalescing

The source/native forward-CFG proof sinks three exact private u16-high STXs to one merge, preserving full words, real calls and all other instructions/labels. Actual original/idiomatic complete renderers save324cycles/Board (1.0351/1.0307%), startup38606→38282 /38586→38262, no current1492518case regressions. PRGs7518/7677 and working260/248B/HW/ZP/arena unchanged;6B becomes equal tail padding. Non-idempotent private transitions legitimately disappear: require a production no-read/escape/callback proof AND separately bound ordered actual-native read journal, not equal high value-change writes. All1417358reads match; a real premature read in both stress images is rejected even with exact rawCPU/fullformals/calls/otherwrites/HW/finalRAM. Selected cell is a private LOCAL, no actual formal projection. All31sourcefunctions/completefulltypedparameters remain checked.1613units/sixDebugtests/fullhost/74sections/46normalIRQVICE;34static/stack benchmark emissions byteexact with prior timings reused honestly,117sources103modules818sidecars exact. Original321history−6654B/−124290hostcycles and35additive retained. See [design/evidence](PRIVATE_HIGH_STORES_R246.md). Next select larger loop/recurrence, stack and reusable app coverage by measured gain/proof effort; main thread only/goal active.


## R247 retained nested stack recurrence

The original acyclic full-word nested helper algebra now shares the retained-prefix doubling recipe. New native closure must-definitions require every read fresh and EVERY possibly written arena byte freshly defined at EVERY return; otherwise skipped iterations could leak stale final locals. Exact full source frames, full last actual top/descendant call tree and final software protocol remain. Three original nested stack profiles345→499B/2650193→151484cycles (94.284% fewer), with48nine-cycle short regressions each and decimal gate costs retained. No RAM/reserve/highwater/HW/ZP reduction.183948fullsource native pairs compare the retained LAST complete tree rawCPU/fullformals/FP/SP/ownreturns/finalarena; no identical dynamic calls/intermediate-journal claim.27otherprofiles/fourfirstclass static-stack pairs/all356corpus/fullapps/modules/source archives exact; fresh7070profile cases percompiler/2048paired total. Measured549441bf… and final3f71768c… differ only an old test isolation fix; all34finalnormaloutputs bind exact. See [design/evidence](NESTED_STACK_PREFIX_R247.md). Next measured target: configured-static retained-call closures versus broader application recurrence; main thread only/goal active.


## R248 configured-static retained prefixes

Shared fresh-call-tree CFG analysis now serves actual stack domains and actual static source/scratch identities independently. Static leaf additionally proves incoming Y dead before any read/call; otherwise body/tree must preserve Y. Forward must-call/fresh-byte/final-write/spill-depth meets prevent skipped calls, inherited data and partial final locals. Complete last real call tree/full u16 formals/interfaces remain. Original configured-static leaf1604077→130663cycles/+128B; nested2973917→151029/+152B (91.85/94.92%fewer);96nine-cycle short regressions and decimal30cycle costs retained. No working/arena/HW/ZP savings.302856nativepairs compare5273352retained boundaries raw CPU/fullparameters/ownreturns/finaldata; static software FP/SP absent, metadata0 denotes absence only.1618units/fullhost/74sections/72normalIRQVICE;28otherprofiles including R247stack images/cycles exact, four matched first-class ABI sources exact;356corpus/117archives/103modules/818sidecars exact. Old all-n checker rejection retained, dedicated prefix routing required; static observer controls must target actual owned storage, not nonexistent software-stack controls. See [design/evidence](STATIC_RETAINED_PREFIX_R248.md). Main thread only/goal active; next actual application pure-helper loop costs versus padding reclamation by measured gain/proof effort.


## R249 regional compiler argument scratch DSE

Actual complete original/idiomatic renderers improve3.1378/3.0763% versusR248, removing two unused scratch STAs and one source-bound ordinary argument LDA per pixel; source/frame/calls/typedformals/screens stay. All-path retained overwrite-before-read/exit, transitive no-read/no-write callee effects, full X/Y+dummy-read bounds, protected alias frames and sequential witness reproof are mandatory. Owned RAM alone is insufficient for deleting a load: original identifier argument/native first-call packet plus source-consumer A/NZ death prove this one; other expressions keep reads. Selected compiler scratch read journal407554events exact, all actual formals unprojected, all other writes/rawCPU/finalRAM exact; real returnPCs shift−9 and own payloads checked.972cy/Board original; idiomatic891..963duebranch layout, no current regression. PRG/working/HW/ZP unchanged,9B live code→padding is NOT size saving.1622units/fullhost/74sections/1492518nativepairs/46normalIRQVICE;34static-stack outputs byteexact with accepted timings reused honestly,117sources103modules818sidecars exact. See [design/evidence](REGIONAL_DEAD_SCRATCH_R249.md). Next app invariant scratch/helper costs versus safe loaded-size compaction, by measured gain/proof effort; main thread only/goal active.


## R250 bounded private return tails

A reusable late private-region consumer duplicates only literal LDA/LDX/LDY and SEC/CLC suffixes ending RTS within the original JMP3bytes, with unreachable NOP padding. Complete original source/native/control/origin/lookup/HW/public/module guards stay; memory/calls/modes/cycles/oversized tails/source notes/function-entry aliases decline. All labels, actual call PCs, frames and every other loaded byte exact by independent whole-PRG reconstruction. Original/idiomatic renderer0.21105/0.209999%fewer cycles, legal subset0.38347/0.38071%,24..267cy/board; no measured regression. Modest cleanup, noPRG/RAMsaving; do not extend this whitelist ahead of higher-impact helper/loop work. Empty selected RAM set/full typed formals/rawCPU/all writes/finalRAM/actual rawHW exact in1492518pairs. Final41751af4… source guard leaves all executed images byteexact to provisionalca9c59a9…; native run reused once, final host/unit/source gates rebound.1627units/eight Debug/fullhost/74sections and one settled46-step interactive normalIRQ/KERNAL VICEbatch pass;34fresh exact static-stack emissions bind prior7070/2048timings explicitly. Original/prior/additive/module/source histories unchanged. Native carry fault rejects at real RTS despite equal finalCPU/writes/data; initial unreachable fault correctly had no effect and is retained. See [design/results](REGIONAL_RETURN_TAILS_R250.md). Next reusable application pure-helper inlining/loop-address transformations by measured gain versus proof effort; main thread only, goal active.


## R251 private native inlining in complete application loops

Shared original one-call census plus full original regional source/native/origin/observer proof admits read-only forward non-SP leaf CFGs into existing caller tail padding. One glyphJSR becomes61B reachable clone consuming58B of79B slack; original callable helper/full frame remain, every following source frame/function/remaining actual callPC fixed. Other memory/stack/mode/call/root/source-note/unknown/indexed/forced-width/escape cases decline. Independent actual-byte CFG and caller control relocation reconstruct ENTIRE final PRG. Complete original/idiomatic renderer3.3071/2.8484%fewer cycles with no current regression; noPRG/RAM/arena/ZP/HWpeak saving.1492518fresh final normal-CLI pairs compare raw AXYP/full typed formals/actual reads/all other writes/finalRAM;874638actual inline entry/join cuts use explicit actual pre-callCPU/SP equality and originalcallSP=callerSP-2 versus inlineSP=callerSP, never invented physical entries. Exactly1749276old validated return writes elided; all remaining raw HW events stay, comparison-only shadow never drivesCPU reads, final rawdifferences require exact removed last-writer provenance. Flags/read/roguePHA faults fail despite equal other/final state.1631units/seven Debug/fullhost/74sections/46normalIRQ-KERNALVICE pass;34fresh static-stack outputs exact with accepted7070/2048timings reused explicitly, all original/prior/additive/module/source histories unchanged. Final422350ee… source237files; provisional42a1ab94…/seven historical call-count test failures and decoder/HW-final assertion corrections archived, no production guard relaxed. See [design/results](REGIONAL_LEAF_INLINE_R251.md). Both current drawCell ASMs already have52B pointer recipe; old by-value gap must not drive planning without fresh evidence. Next compare substantial inlined-loop/liveness/address transforms with real late private-symbol loaded-size reclamation (unreferenced glyph201B), by measured gain and total proof effort. Main thread only, goal active.


## Optimization selection after R251 / R252 development checkpoint

Rank expected dynamic benefit and reusable coverage against implementation, verification and ongoing proof maintenance. Broader recurrence/loop transformations, residual software-stack traffic and safely widening complete-application coverage remain the user priorities. A small measured size opportunity does not justify an open-ended placement/proof campaign; require a concrete reusable consumer and reevaluate when effort grows. Current R252 assembly-only packing reclaims16B per application; no normal-compiler gain is accepted yet. Eleven native indexed load sites per application have range proofs from actual guards, which may be more valuable as shared application analysis than as a one-pair packing trick. Do not infer runtime index bounds from declared array lengths: current indexing is unchecked.

For constant-budget aligned packets, the reservation anchor precedes alignment; the guard/data label is what must be aligned. The original R252 prototype incorrectly asserted anchor alignment and failed despite correct assembled placement. The corrected probe checks actual guard alignment, same-page table bytes, exact payload values,16fewer loaded bytes and unchanged original non-table labels. Both the failed assertion and corrected evidence remain under round252. This is an assembly experiment, not host/Peddle/VICE acceptance, a timing result, or a promoted compiler.


## R252 private native spill forwarding

A balanced PHA/pure-or-disjoint-ordinary-read/PLA/STA can publish its exact existing STA at the PHA site and remove PLA/lateSTA when original private-leaf/source/native/physical/IRQ/control proof excludes observers, and A/N/Z are killed before every later consumer. C/V/X/Y/D/I/SP remain exact; decimal arithmetic is unchanged, not reassociated. Require canonical ordinary owned destination, no crossed labels/comments/notes/calls/branches/writes/SP/mode effects and disjoint actual reads. Keep the moved PHA A-read in liveness, and remove old PLAs as kill witnesses before proving earlier pairs. The original source/full formal/return contract remains; private does not license arbitrary masks.

An immutable selector producer note can block an otherwise valid liveness query. Project only note indices already certified by original source/native/table guard proof as non-value metadata, without changing native text or source publication events. Unknown/malformed/uncertified notes remain barriers. The first two-pair diagnostic is retained; validated projection enables all three actual pixelOffset packets,945cycles/board,3.2641/3.2325%fewer full renderer cycles and hardware peaks7→6. Six saved live bytes become tail fill, not loaded-size saving; software stack/RAM/reservations/ZP stay.

Both native phases already contain R251 glyph inlining. Compare actual raw AXYP/SP/fullformals and actual inline cuts identically, not the older real-call-vs-inlineSP relation. Independently bind old PHA/new STA sites from actual bytes; compare full prestate/prior destination, validate old actual PHA/PLA/late-store SP/value, retain all other raw writes and actual typed/local reads. A comparison-only hardware shadow never supplies CPU reads, and every final raw HW difference needs exact removed-last-writer provenance. Hardware high-water can decrease and must be measured separately; do not require peak equality to preserve a stale test. Fault SEC at real return rejects despite equal data/writes, rogue balanced push/pop rejects despite equal rawCPU/sourceABI/ordinaryRAM.

The earlier R25216B packing probe and incidental51B idiomatic key cleanup remain parked, not bundled/promoted. Exact original production storage/layout was restored; source/logs/images preserved. Range facts remain tested reusable infrastructure. Prefer larger current loop/stack consumers to expanding small spill or padding campaigns. See NATIVE_SPILLS_R252.md for full gates and current evidence.


## R253 private software-stack register availability

A real retained STA/STX/STY proves its source register equals that physical ordinary arena byte, just as a retained load does. Meet all predecessors, invalidate aliases/register writes/calls/stack/unknown effects and reject unrooted backward facts. An LDA can disappear when A already equals the byte and NZ dies; otherwise ORA0 exactly refreshes NZ, or TXA/TYA uses proved X/Y. No arithmetic/decimal/other flag changes or source width narrowing. Forced-byte normalized operands must not become absolute address facts. Run a bounded shared consumer after final frame/loop lowering: earlier placement hid A behind soon-removed setup and only found2B, final placement finds5B/6cycles per nested handoff. Real calls/formals/FP/SP/capacity stay.

Targeted filters may discover only wrappers when a lazily referenced module is not explicitly imported. Require substantive names/counts, not exit0 alone; root explicitly imports this module,28Debug tests actually run. Full suite1644 reflects four new substantive tests; earlier full discovery already included historical cases through other tests. New store/X producers legitimately change old whole-pass-null expectations; retain mismatched final reads and add store+register-clobber negatives, never discard observer coverage.

Both sides of R253 already contain accepted prefixes, so compare every actual source boundary/rawCPU/fulltypedparams and equal actual calls, not the older original-last-call projection. Reuse same actual static site/SP/byte return-role normalization only after own PC+2 writes/returns validate. Ordered ordinary/HW journals, arena/ZP/freeRAM and mapped source-object data remain exact; no comparison shadow drivesCPU reads. Existing all-n profile checker correctly rejects current static prefixes: route BOTH static/stack prefixes explicitly and retain rejection diagnostics.458752opcode pairs verify full status/D/page/SP relations;183948normal pairs verify full calling behavior.

Three nested contexts save5loaded bytes/1.0179%cycles at unchanged working/reserved/writtenhigh/HW/ZP;3host fixtures save14B/2756cy, of which8B/300cy belongs to original321and6B/2456cy to additive35. Fullapps unchanged, no new app timing claim. Next prefer a substantial finite-predicate/bit-mask loop transformation or per-origin bounds that unlock a measured application consumer over more small frame/tail cleanups. See STACK_REGISTER_VALUES_R253.md.


R253 final audit caught a verification-file collision: the native checker derives its journal filename from the cases path, so fault invocations must use their own copied cases files. They now do. Only the affected canonical151428case normal cohort was rerun; its aggregate output AND original full accepted journal SHA256 were restored exactly, with the other two cohorts unchanged. Never accept a truncated fault journal by refreshing its expected hash. `normal-journal-recovery.json` records the recovery; accepted cohort size remains183948, not an inflated count of duplicate runs.


## R254 finite predicate masks in complete applications

Pure private finite predicates can be partially evaluated over bounded induction into invariant decision trees of masks. Keep every physical byte value for enum/bool inputs; verify actual old native truth and generated setup over the full invariant domain. Setup's incoming A=0 must be native-proved; old predicate incoming flags stay unknown. A loop mask moves bool from A to C only at an explicitly private inline cut; full physical helper ABI remains untouched, and caller source-aware liveness must kill old A/NZ/C on BOTH successors. X/Y/SP/V/D/I remain exact. Reject forced-byte counter/capture operands even if effect parsing normalizes the symbol.

LSR high/ROR low has FOUR actual NMOS writes, including old-value dummy writes, and12cycles. Exhaustive actual Peddle33554432cases cover all16mask bits/status/SP/page states. New private cells require whole-source/origin/IRQ proof, every-entry initialization and exact final drain, not merely available tail fill. Conservatively price every physical invariant input and branch/page displacement; decline a cheap predicate. Keep original function/parameter/capture stores, normal helper bodies and independent source snapshots before any lowering. Renamed/counted variants demonstrate reusable shape, not renamed benchmark claims.

R254 full1492518native pairs preserve7104448actual source cuts/21219456fullparameterbytes/2683620realcalls/5367240ownreturnbytes perphase. Physical/rawCPU/formal cuts and private inline ENTRY cuts are exact; only oldA!=0 versusnewC at certified private exits changes representation. All other ordered writes and final actual RAM/CPU agree. Own JSR PCs move with the preheader: independently bind actual sites, validate each ownPC+2/SP/RTS using actual memory, normalize only comparison payload roles. Bind unmarked runtime GETIN sites as well; a function-only census correctly failed startup until those two byte-bound sites were included. No comparison shadow feedsCPU reads.

Renderer3.4870/3.4355%fewer cycles, startup/key smaller gains, kernels unchanged; no sampled regressions. Executable caller+2B, oldpadding−4B, newmutablemask+2B, loadedPRGs unchanged. Working260→262/248→250; hardware/software/ZP/reservations unchanged. Record0.10–0.12s median additional host compilation separately. All34static/stack controls/350hostmetrics byteexactR253; retain accepted measurements by image identity. Fullhost/1653units/74sections/46stepinteractiveVICEbatch pass; original/additive/module/archive histories stay intact. See LOOP_PREDICATE_MASKS_R254.md. Next target broader address induction/recurrences or residual stack traffic, with measured impact-to-proof cost.


## R255 finite word recurrences across actual calls

Shared selector source projection now derives bounded word offsets/byte strides, certified against every actual instruction of the current native helper. A final consumer proves counter/trip/capture/mandatory call, invariant full base/private cache/D, source-derived indirect stores and transitive effects; source/public/module/ABI/stack/ZP/physical observers retain fallback. Reject forced-byte operands globally where effect normalization could hide a truncated pointer base. Price whole-loop binary worst case (40 seed+53/step, including page crossings) against old minimum; cheap32trip family declines, renamed8/12trip families pass. No compiler-side exhaustive base simulation.

One real JSR target points to53B callable code+9B readonly strides inside72B old fill. Original body/entry/full u16/u8 formals/storage addresses stay, cache uses existing word,10fill bytes remain. Actual returnAX/Y/NZ/SP/DI exact; C/V only caller-dead until actual kills. Both phases already use R254 masks: never reuse old boolA/newC relation. Private cache intermediate writes differ only in two licensed cells during selected actual invocations; all other ordered writes/finalRAM and ownPC+2/SP/RTS checked. Generic source-call gates still reject generated fallbackJMP; run this consumer last and require proper private-entry/continuation facts before any later consumer. Native range tests directly analyze actual FINAL storage/layout, not weakened production topology admission.

Complete renderer13.0189/13.1452% fewer cycles, startup9.9323/10.1189%, keys9.6601/9.8425%, kernels exact; PRGs7518/7677, working262/250, HW6/10/16/2/softwarearena/newZP unchanged. Cumulative renderer sinceR25118.7921/18.8402%. No sampled normal regression, but267776focused pairs explicitly retain133888decimal regressions:126cycles/ninecalls,14/call in these layouts (possible15 at crossing elsewhere). Host compile medians1.0213→1.0865s /1.2531→1.3320s, separate noisy cost.

1660units/15targeted/fullhost/74sections/1492518full-source native pairs/267776focused pairs/46VICEsteps pass. Perphase7104448actual cuts/21219456fullparameterbytes/2683620JSRs/5367240ownreturnbytes;874638selected calls in97182groups, cachewrites3790098→1749276. Whole-image independent binding/source snapshots and actual opcode/stride/HW fault rejection retained. All34static-stack controls byteexact with prior timings transferred by identity;356corpus/117archives/103modules/818sidecars and original321/additive35history retained. See [design/results](LOOP_WORD_RECURRENCE_R255.md). Next compare substantial residual stack staging/address costs with broader paired-pointer/address loops from actual current output, by benefit versus total proof effort. Goal active/mainthread only/no git mutation.


## R256 delayed store-value loads

A canonical literal or private ordinary LDA immediately saved byPHA may move to its matchingPLA only when every crossed actual instruction kills incomingA/NZ before reading them, has noSP/mode/control/source-event effects, reads ordinary owned memory or canonical pointer scratch, and writes only that disjoint scratch. DelayedLDA exactly restoresA/NZ; otherrawCPU/SP and decimal arithmetic stay. Complete source/native/IRQ/origin/scratch policy certificates and calls-before-edits plus exacttailfill preserve source/fullformals/realcallPCs. Pure actualLDA is now accepted by shared source-derived indirect-write proof at value restoration, with every address op still required; markeralone never licenses alias projection. R255 recurrence remains active.

Renderer4.8233/4.7794% fewer cycles, startup3.5536/3.5552%, keys3.4458/3.4475%, kernels exact; cumulative sinceR25122.7090/22.7191%. PRGs7518/7677,working262/250,HWpeaks6/10/16/2/softwarearena/ZP unchanged.8executablebytes become8fill;1749276actualpush/pop pairs disappear, not globalpeak.1492518normalpairs restoreFULL raw flag and orderedcachewrite comparisons (both sidesalreadyR255);4actualpacketpre/postCPU/SP/valuecuts, oldPHA/PLA andnewLDA validated; onlyselectedoldpushes filteredincomparisonHWshadow. FinalrawHWdifferences requireexactlastwriter; noCPUreadsubstitution.786432focused actualpacketpairs/fullbyte/status/SP/everybase/bothD pass at exactly7cycles saved, no decimalregression.1663units/6targeted/fullhost/74sections/46VICEsteps; original/prior/additive/static-stack/module/source histories preserved. R255decimalfallbackcost remains historical. See [R256 design/results](STORE_VALUE_SCHEDULING_R256.md).

A healthy verifier diagnostic at a shared branch join was an unexecuted packet-end anchor, not a production failure: closeonlytheactualactivepacket. Defaultassemblerlabelsyntax and differing statementIDs also belong in binder diagnostics, not source-specific rules. Next compare substantial residualsoftwarestack/address-loop costs by dynamicbenefit versus totalproof effort; no more tinyspill/tail campaign. Goal active/main thread only/no git mutation.


## R257 scoped loop scratch publication

Shared finite_loop_control now supplies R255/R257 with original source-bound positive counted-loop initialization/guard/latch/entry proof and canonical relative-branch extent checks. Consumers still prove effects, aliases and mandatory work. R257 delays unread V-word staging until a final loop exit: mandatory actual u16 call→STA/STX sourceword, stable full word and X-high relation, canonical pairs, disjoint critical words/pointers, all-path CFG must-publication and conservative whole-loop cost.24B removed/16B exact word+guard-state restore added/8Bfill. All full source/types/formals/realcall PCs/targets/flags/SP/IO/finalRAM preserved; no arithmetic/decimal reassociation. Source-derived indirect proof now accepts absent unused V stores while requiring every address input/op, never trusting a note.

A global protected-origin query correctly fails on render_board indexed accesses near final scratch. Keep it unchanged. Retain global source/immediate-pointer origins, then prove EVERY actual indexed access/read/write and closed callee DURING the delayed interval avoids V; outside work sees its restored full word. Initial whole-function call checks also overconstrained pre-loop readonly table work. Source/IRQ/bank/code observers and forced-byte hints still decline globally. Final loop directly returns, all entry paths execute it; cheap/empty/missing publication, clobbers, alternate entries, unknown effects and expanded conditional branches decline.8/12trip renamed families pass.

Renderer4.9873/4.9396%fewer, startup3.6261/3.6277%, keys3.5122/3.5139%, kernels exact; cumulative sinceacceptedR25126.5638/26.5365%. Initial11%estimate double-counted word stores; actual1116cycles/board=9*(9*16-20). Privatebytewrites3498552→194364/36→2percell(94.444%), not allmemorytraffic/RAMsaving. PRGs7518/7677,working262/250,HW6/10/16/2/softwarearena/ZP/allmappedsections unchanged. Mapping code span includes padding; only live instruction/branch/RTS PCs shift, not mapped end.1667units/7Debug/fullhost/74sections/1492518normalpairs/163840focusedfullfunctionpairs/46VICEsteps. FullrawCPU/flags/typedformals/otherwrites/IO/finalRAM/HW checked; only actual2privatecells differ intermediate writes. Old8/new2writerPC/opcode/order/value and no-read sequential interval/finalword validated. No CPU/source substitution or memory shadow.

Focused directdrawCell has no Board argument: decimal colour addressing can legitimately write unused harness4000page. Remove only that unrelated Board immutability assertion in the separate checker; retain ALL actual writes/final bytes, normal source Board invariants and all other state checks. Explicit inputs are set only before a real JSR. Mode/SP/status/cell/index grid163840pairs saves124cy each, no regression. Physical SEC→CLC sameboolA, wronghigh publication and unlicensed privatewrite faults reject. Original/prior/additive/static-stack/module/source histories remain exact; prior timings transfer by explicit byteidentity, R255decimalcost stayshistorical. See [R257 results](LOOP_SCRATCH_SINKING_R257.md). Next broader multiword/pointer call invariants, substantial residual stack staging or concrete spreadsheet proof unlock; avoid more tinyspill/tail work. Goal active/mainthread only/no git mutation.

R257 final review: docs/abi.md already requires D clear for source arithmetic/address calculation. Source binary pointer bounds are admission under that contract; arbitrary decimal ADC addresses are not generally bounded by them. Ambient-decimal helper/fullfunction tests are additional machine evidence for the exact tested images/inputs, not a new source BCD promise. The local sink packet preserves arithmetic and current decimal controls, while global source alias reasoning still uses the existing binary ABI. Check the documented contract before adding hypothetical mode restrictions or claiming universal decimal addressing safety.


## R258: optional assembly is not an optimizer certificate

Three measured consumers now share prepareSourceApplication for pure programs: control simplification, return tails and pointer-store scheduling. Keep every prior source/native/public/physical/alias/IRQ check and revalidate output with the same admission. The broad all-consumer prototype added about80ms to the pure switch compile median without additional target gains; retain original prepare scope for other consumers until benefit and coverage justify their cost. Do not confuse absence of inline assembly with a new observer, or remove real observers to improve admission. Twelve images change/ten saved timings improve/171cycles inventory sum; all356loaded sizes and all34ABI controls/3completeapps unchanged.25declared scalar/optional functions4217008native pairs rawCPU/flags/writes/realreturns; no exhaustive pointer claim. Whole original pointer fixtures and new pure integration tests pass. Prior full-app and benchmark results transfer explicitly by exact image identity. Next substantial loop/address or stack work, not another pure-consumer census. See [R258 results](PURE_APPLICATION_REGIONS_R258.md).


## R259 literal formal values and native alias bounds

A source immutable pointer is a read-value fact only after actual full native initialization, staging/publication, unique private entries and every alias/write are proved. Keep global source/immediate origins; refine indexed aliases with actual native register ranges and correlated same-frame offsets. An analyzed unmodified function may have opaque calls if the range engine kills facts and entry topology is proved; editing eligibility is a separate obligation. Runtime physical label bounds must not make runtime data ordinary constant-value RAM. Equal call arguments do not need a finite loop-count proof. A mutable pointer does not invalidate an independent immutable pointer. Keep full types/publications/calls and reprove facts in later consumers; hints trigger analysis only. Cheap necessary AST shape filters can reduce host cost without granting permission. Equal immediate operands still require physical-observer/source D-clear ABI gates. Full image equality transfers measured CPU evidence after host-only/test changes; record that explicitly. Report-only controller failures remain diagnostic history and require independent case-row audit, not a fabricated successful producer. R259 saves648cycles/board, no PRG/RAM/HWpeak bytes; next remove substantive loop/address/call work.


## R260 invariant pointer address components

Redundant pointer state is a memory fact, not a textual duplication. Require consecutive complete source/native packets, all-predecessor X-to-word facts, preserved Y/offset/P-low and complete nonwrapping pointer origins. Keep the second low ALU computation to preserve carry in all tested modes even when its result is no longer published. Canonical P ownership proves2BSTA, whereas an isolated unresolved size graph conservatively counts3B: track actual and conservative extents separately and bind whole images. Preserve all later real call PCs by declining if an edit would precede a JSR. Audit actual old dropped writes for opcode/PC/address/value==actualmemory before omitting them from comparison; an adverse producer fault must reject. No comparison shadow may feed execution. Final test-only source changes require explicit fresh image equality before transferring native/VICE evidence. R260 saves729cycles/board,14instruction bytes becomefill, zero loaded/working saving. Returned-local sink estimates must subtract final RAM restoration:576/board, not648.


## R261 in progress: measured word-funnel arithmetic

Actual spreadsheet divide/mean `(a<<1)|(b>>15)` packet has a profitable exact-state carry-chain recipe:32cycles/iteration saved,11.9257/11.0753%fewer targeted function cycles across7343pairs,6589independent result oracles. Full source params/raw flags/ordinary writes/final RAM/packet scratch and allHWbytes match, realcalls/ownreturns validated. Fixed56Bextent keeps all old labels/callPCs/frames/otherbytes; no size/RAM saving or full-app timing claim. Two actual lost-seed/C-only faults reject. ExtraD1 original count0x10 loop executes10rounds, not16; retain the initially wrong harness diagnostic and require correct actual mode count, without widening source D-clear ABI. Existing complete-source/native gates genuinely decline configured spreadsheet intervals (code observation plus unbounded/banked layout). Do not relax them based on a good recipe or sampled output; implement precise region/ownership/control/observer proof and original source/native binding. Temporary CLI diagnostic was restored byte-for-byte. No production compiler pass installed yet; R260 remains accepted. Details in FUNNEL_SHIFT_R261.md; goal active/mainthread.


## R262 numeric layout and conditional owned views

Trace optional-proof failure reasons before attributing them to configured/banked layout. The spreadsheet first failed width parsing of$c000-1,x, then numeric byte selectors<$0400, not a demonstrated bank ambiguity. Checked16bitconstant arithmetic plus legal NMOS absolute modes and correct data-byte extraction now enclose495named objects/128code spans against actual64tass. Width is never effect/alias/control permission; byte-forcing and wrap decline. Source-owned direct pointer/int round trips need original scalar declaration/type/extent and exact scope; mutable backing value does not change address, mutable pointer or computed/ambiguous origin stays unknown. Conditional relative-span facts support both source frame conventions but require actual native carrier/escape/layout proofs before admission. Source observation remains unresolved, so good output/intervals must not remove a gate. R262target images all exactR260, zero speed/size/RAM gain. Keep R261prototype gains explicitly unaccepted and separate. A test runner can prefix the first diagnostic line; parse/audit it rather than silently omit a frame.

## R263 normalized funnels and mixed static regions

A measured canonical recipe must match final normalized output rather than displacing earlier useful passes. PHA/PLA and Y-normalized variants have different Y and surviving hardware-stack payload obligations; prove both, and restore old RHS bit6 carry rather than the new ROL carry. In actual division images the gain is15cycles/iteration, not the prototype32. Internal flag cuts catch faults that leave final CPU/results/RAM equal. Exact allocation-result schemas can admit existing consumers without granting value facts; unknown parameter notes/fields remain barriers. A mixed-call application can retain its original Program and actual private arena proof while selecting only static regions; this is not stack-expression support. Preserve all original benchmark domains and add same-input full-width paired controls separately. See WORD_FUNNEL_R263.md.

## R264 live literal guards

An early dead-guard pass can correctly retain a check because X remains live across a call. After constant pointer forwarding, select the exact literal guard with full output-state preservation instead: derive word carry/result/V, retain the original final CMP/CPX, old labels/overflow trap and fixed extent. Source Dclear ABI is explicit; reject native SED. Never weaken unknown/dynamic/overflowing capacity checks. A V-only fault may pass all ordinary results and require a V-set isolated packet control; full-source calls and packet tests complement each other. Known fill inside code must not relax the instruction/control parser: prove immutable original input and the exact selected recipe, then recollect complete physical output. R264saves2.68/3.09%in repeated stack workloads with no size/RAM gain; next loaded size needs real relocation and per-event hardware-return proof, not another blanket mask. See LITERAL_STACK_GUARDS_R264.md.


## R264 independent comparison refresh against R244

Frozen installed `6d5a9178345e…` is the analysis identity. See `optimization/analysis-r264.json` and `outputs/zeropage-analysis-r264/`. Fresh unchanged complete renderer totals improve37.3756/36.9640% versusR244, all4608cases each faster, hardware peak7→6, same7518/7677B PRGs. SinceR212 totals improve53.468/53.111%. Do not reuse the old renderer’s mandatory7-byte peak/physical glyph/pixel-call assumptions after inlining, masks and specialized recurrence entries. Current images bind byte-exact to approvedR260/R264 and execute unchangedR260 source-bound native checker/plans against freshR259 differential references; R244 baseline still executes its frozen old checker. Per-case source boards/cursors/status/SP match. No weakening or fabricated physical entries. Nested-stack protocol2650193→149942cycles (94.342%),345→494B,193faster/16three-cycle regressions/16exact. Whole-operation stack/static gap36.15→2.045, so the old36times remaining-gap claim is obsolete; retained-prefix loop summaries are not universal ABI call-cost reductions. Six primary kernel/static totals, all Sidetris variants and spreadsheet remain unchanged. Comparator PRG hashes checked and accepted timings inherited; no competitor rerun. Fresh3775benchmark calls,18432daily renderer calls plus9216reference renderer calls,1216startup/keyboard calls, threeSidetris1740assertion images and46normalIRQVICEsteps;330SidetrisVICEsteps inherit by identity. New division/guard metrics reuse acceptedR263/R264 timings only after fresh installed CLI images match. Keep supplementalR231 ABI baseline and R244 deltas separate. Size reclamation must prove every source/native/interior/export/assembly/data root and code-byte/address observer; padding/obsolete helper byte counts are opportunities, not released bytes.


## R265: relocation observations and existing analysis

Deleting unreachable normal code also relocates encoded operands before the deleted span. Prove all byte/address observations of that prefix, not just reachability and moved objects. Unchecked source indexes require actual native/value bounds. No fabricated after-entry can stand in for a removed private helper. Keep its old direct-entry matrix historical and all retained domains intact. A relocation checker must validate each raw own-image JSR/RTS and attribute every changed surviving hardware byte to its concrete producer; fault only provenance metadata to test this final obligation separately from real opcode faults. Record alignment regressions and distinguish padding predictions from actual measurements. Reuse byte_ranges rather than duplicating its engine. Diagnose exact lookup-isolation failures: a generated cold fallback JMP needs its own source/native continuation certificate, not blanket jump permission.


## R266: profile before generalizing, and separate interval from global facts

Actual dynamic weighting can reject an attractive but low-impact proof project: symbolic Game pointers save about0.053%of keyboard work and no renderer work, while invariant compiler staging yields5.8–6.1%renderer cycle reduction. Reuse early-prefix observer scans and interval-only scratch origin facts instead of duplicating engines or weakening a global immutable-formal predicate. Indexed effects outside the changed interval may touch scratch whose actual final bytes remain identical; every actual early read and interval write/call still needs its original source/native proof. Prove positive mandatory execution, invariant full values, complete alias/counter/capture effects, source-aware output liveness and unchanged native extents. Process planned moved packets before demanding next-PC identity; allow A/NZ differences only until the actual common pure LDA kill, with no state repair. Validate every moved load/store address/value and all retained reads/writes/full CPU/source/formals/real returns. Keep real opcode faults separate from verifier-metadata faults and host compiler costs separate from target performance. Favor a pre-private-entry consumer when the same original complete certificate is available, without pretending generated cold JMPs are ordinary calls.


## R267: source frame identity and static bridge links

A static callee has no software frame. `knownFrameOffsets` intentionally omits it; bind the original typed caller frame/source edge and independently prove EVERY native callee-entry FP/SP instead of reading a nonexistent static offset or adding resident static locals to SP. Relative saved-link stores can remain because early absolute selection would grow a block. Reuse complete native access bounds and a whole-program unread-byte proof, retaining reservations and all typed parameter publications. Recheck full output function-entry pointer facts; source syntax/name hints are not permission. Place the consumer before deliberately opaque literal-guard fill, without stripping it.

Validate each removed old store's actual opcode, effective address, payload, pointer reads and execution count; check the whole retained CPU and value-carrying read/write stream. Only exact certified old link cells may differ in final RAM, and new cells must remain initial. Check all256hardwarebytes with concrete own-JSR payload provenance, without idle-slot exemptions. Equal-value wrong reads must reject even with equal raw CPU. Keep opcode faults separate from verifier-metadata faults. Qualified source-call lookup must follow actual frontend mangling; absent after instructions are old-only identities, not fabricated after entries. Update obsolete final code-shape expectations while retaining the original bridge checkpoint. A rebuilt CLI can change hash after a test-only source edit: fresh image/map identity plus a final full host run makes evidence transfer explicit. Timed write high-water is not allocated high-water: removing two last written cells can lower its maximum by more than two while allocating exactly the same frames.


R268: retain complete AX return publications while borrowing source-proved dead Y for literal private cleanup. Prove actual distinct ordinary compiler scratch belowA000, use the existing independently bound C000–D000 arena/ZP domain and reject intervening labels/source events. Old LDX-high NZ can be reproduced for every X with INX/DEX; account for its4cycle/2B cost. A/X source carriers remain observable even with no physical spill. Reverse liveness edits must close entry so earlier plans cannot rely on removed kills. Fullnative changed transactions must validate exact old/new CPU on each side and consume actual common NZ/Y kills before resuming full lockstep; no global masks or state repair. Isolated exhaustive instruction proof complements, rather than replaces, source/full-native admission. See WORD_RETURN_REGISTERS_R268.md.


R269 foundation: a generated cold JMP can be bound without calling it a fake ordinary source call. Reconstruct only the original producer recipe (including its exact optimized pointer-store packet), rerun the complete original source/native proof and require exact current symbolic assembly replay. Expose real edge rows/code/table bounds; leave default gates unchanged until a scoped actual consumer uses them. A supplied valid alternate residual fill can replay legitimately; this certifies that input and is not permission to relocate bytes from a different image. Fresh profile budgets must be owner-scoped: drawBoard shares the compiler scratch high-byte name with drawCell. See WORD_RECURRENCE_CONTINUATION_R269.md. No target gain is attributed to the unused certificate.


R270: perform invariant full-word high-component hoisting inside the existing complete recurrence proof before creating private control. Actual source helper X/NZ entry kills and a finite positive first-entry-only liveness projection justify borrowing X earlier; no default gate needs relaxing. Charge only branches whose opcode or target actually moves; separately prove both entire caller layouts fit native relative branches and retain exact size, even when the cycle estimate scopes fewer branches. Absolute owned >=0200 LDX/STX costs8cycles. Use production retained emitter facts for static aggregate/array source inventory instead of a generic frame planner; bind every full original parameter and unchanged ASM. An equal-value early scratch read is still an observation: verify an independently assembled counterexample that passes only when the specific guard is disabled. Final HW producer metadata matters even when all raw bytes match. See LOOP_WORD_HIGH_ARGUMENTS_R270.md.


## R271: actual private-entry inlining and asymmetric hardware proof

The replay-bound recurrence certificate now has a real terminal fixed-extent consumer. Copy53Brecipe as57B(twoRTS→JMPdone,coldJMP→realJSR), replacing3BJSR and consuming54of55caller zero-fill bytes. Original normal/private entries/table and full source/parameters remain. Two original renderer domains gain4.015231/3.985596%; no size/allocated/peak-stack gain. Do not equate temporarily omitting two HW bytes with a lower whole-domain peak. Detailed evidence: RECURRENCE_INLINE_R271.md.

Source-only code/HW observation policy is insufficient for a native consumer: an injected raw HW load initially survived producer replay. Independently rebind actual numeric/symbol-alias/runtime-data/native indexed operands and reject HW/code observers and unresolved origins. Origin proof must cover grown code through consumed fill, not just the old live span. A local encoded-size view must not invent external helper declarations to masquerade as a closed CFG. Full original certificate binds external edges; local views only prove width/conditional spans.

For binary removed JSRRTS, prove the exact transaction's2BSP relation and real own return payloads, then full CPU/SP equality at the join. Decimal cold JMP→realJSR restores equal SP before the original normal helper. All other steps remain exact. Rebuild each of256final HW cells from its own actual initial bytes and hardware-write journal, including old-only writes; never manufacture after producers or normalize raw bytes. Explicit logical source call/formal checks do not make the copy an actual callable after entry. Equal-value raw HW read and metadata-only provenance faults need distinct negative controls.

Producer-invariant tests belong at the actual pre-inline checkpoint once final emission legitimately removes a physical call. Add separate final-pipeline tests retaining full original source and observing the new behavior; do not silently narrow the producer fixture. The final checker executable must be hash-bound after any adverse-driver changes, with current-domain matrix evidence retained. Main thread only/no git mutation;CLTSDK/libc remains operational.


R272 private call-input liveness: actual callee-prefix/source-consumer kills remove pure setup across one proved real private call; default CFG/return/public ABI barriers stay. Revalidate all deletions against final retained effects to prevent obsolete or recursive entry-kill summaries. Whole-source/width/FP-SP/memory/call contracts remain. Layout matters: unpadded −7B scalar core regressed +128cycles, so retain necessary unreachable tail padding to anchor later source/runtime loops; final scalar core −880cycles at unchanged size. All1709root/8Debug/165147native/fullhost/74sections/108VICEcases pass; original321 cumulative −6933B/−130532hostcycles, additive35 separate. Loaded-code savings do not release allocated RAM. All3fullapps exactR271, so next effort must target broader loop/recurrence transforms, substantial software-stack costs and safe whole-application admission. [R272 details](CALL_INPUT_DEAD_VALUES_R272.md).


R273 exact flag flow: forward must-facts refine both conditional edges and meet all predecessors/backedges; code entries and actual alternate targets start unknown, calls/status/unknown effects kill knowledge. Redundant CLC/SEC/CLV removal requires its exact raw flag value already present, never liveness or a mode/ABI assumption. Consumer reuses complete original source/native recurrence and physical observer proof, keeps source events/calls/entries/tables, returns2Bto unreachable caller tail. Both complete renderer domains save883716cycles(about1.10%), no size/RAM/peak gain.1715root/9Debug/1656358native/fullhost/74sections/46VICE pass, no sampled regressions; all39otherCLIcontrols and350timings exact. Independently execute each removed old instruction with full CPU equality/no effects; false-identity SEC/NOP prefix rejects even with equal pre-stepCPU, including when its precondition-only guard is disabled. Own256cell HWjournals remain mandatory. Next opportunity budget Dguards2985984+fastJMP1119744/application-domain is gross, not captured. Prioritize broader loops/stack/application coverage by benefit per effort. [R273 results](FLAG_FLOW_R273.md).


## R273 daily assessment and retrospective renderer history

Frozen installed `e7b0680a4d2b…` defines this refresh. See `optimization/analysis-r273.json` and `outputs/zeropage-analysis-r273/`. Daily points are latest saved assessment per calendar date:Dec8R179working/Dec9R212/Dec10R244/Dec11R273, not end-of-day release states. Do not split same-day R236/R264 reports into invented days. Dec8/9 full-source renderers were reconstructed freshly from frozen compiler binaries using the original independent4608case oracle:original196907221/196907221cycles, pointer197529301/197529301. Current R273 original79419284/pointer80041364,59.667/59.480% fewer versus first daily point; latest R264→R273 improves13.321/13.581%, all4608cases each faster. Current accepted native checker copied with ONLY optional JSONL reporting, inverse source replacement exact, every output aggregate equals accepted uninstrumented proof; actual full typed source/native/calls/ownreturn/ordered read/write/flag/HW checks unchanged. Same case/board/cursor/P/SP matched across all days. Static leaf1105605→86106cycles, nested-stack3413488→147372;92.212/95.683% fewer, separate operations not a completion index. Game PRGs7518/7677B remain unchanged; hardware usage7→6, nestedPRG410→494B. R265201Bcompaction trial is unaccepted and excluded: unchecked indexed reads can observe changed operands/code bytes. Latest corpus snapshots moved from AgentWorking/optimization/roundN-after.jsonl to build/opt-after/roundN/production/corpus-after.json; support both without inventing absent JSONL. Fresh3775benchmark calls,18432historical renderer+9216current+9216reference=36864renderer calls,1216startup/keyboard calls,threeSidetris1740assertion images,46normalIRQVICEsteps;330SidetrisVICEsteps inherit by exact identity. Comparator pins/timings retained with fullimage hashes and original source/case fingerprint equality; not a latest-release ranking.


## Canonical repository after reconciliation

Use `/Users/karlprosserpp/dev/c64projects/ZeroPageLang` and verify origin is `https://github.com/ReadyOS-C64/ZeroPageLang.git` before changing code. The older `zig64` checkout was retired after the full canonical suite passed and the merge was pushed. Its path is now only a symlink to this canonical checkout; its history is preserved in the merge, origin backup branch and local bundle. Both histories are preserved by the reconciliation merge and origin safety branches. Do not infer the active checkout from an old chat cwd. R274 remains provisional until its remaining native and VICE evidence is complete. See [the reconciliation record](RECONCILIATION_2026-12-11.md).


## R275 shared native byte facts

A compact four-byte interval/known-bit domain composes masks, shifts, modular counters and real compare edges without deriving bounds from source types or array lengths. Detached origins, stale flags and real/unknown call writes still kill knowledge. 1,726 root tests pass; the Peddle oracle executes 207,308,800 full-status cases in about five seconds and rejects three independently false value/edge certificates. `zig build native-values-test` imports production facts and is independently runnable. All 41 original profiles, 361 corpus images / 355 timings, 853 retained sidecars and fresh demo/spreadsheet PRGs remain exact: this is a foundation refactor, zero target saving. Keep R274's inherited allocation work provisional. The aggregate parallel build log had two missing metric records despite its successful footer; the strict snapshot validator rejected it. Recapture the frozen host runner directly for complete before/after numerical baselines; never reduce the expected count to fit a partial log. Next broaden actual call/effect/formal domains and loop consumers, with explicit public roots and legitimate physical observers retained.

## R276 transport, actual calls and historical source identity

Relative word arithmetic can replace an indirect compiler-result save/reload
with a balanced PHA/PLA under the existing arena/image/hardware observer proof.
Keep frame allocations and parameter slots unchanged when qualifying this
transport; hardware high-water can grow by one and must be reported. Full
native CPU cuts belong after real surviving definitions: existing liveness
cleanup may omit an intermediate Y definition, so compare after the actual
following LDY kill rather than masking/repairing Y. Reconstruct each phase's
compiler scratch and all hardware cells from its own writes. STA dummy reads
can see different retired temporary values; check exact addresses and own RAM
values without treating a dummy read as a source consumer. Peddle's PLA dummy
callback gap remains a limitation. Eleven million native pairs and six VICE
plans qualify the change; new stack pairs improve 3.72%/4.61%, original apps
remain exact. See [R276](RELATIVE_WORD_TRANSPORT_R276.md).

An explicit calling convention preserves an ABI entry, not every pure dynamic
source call. A pre-existing recurrence summary invalidated the old auditor's
one-call-per-iteration assumption even on the unchanged before image. Preserve
strict audit as the default; explicitly distinguish ordered retained calls and
eliminated pure source events for the old arithmetic profiles. Full typed
parameter/return checks still apply to every actual call. New multi-context
profiles require complete source-call coverage. Two old memory/DLL sources
changed during the first-class artifact migration: current unchanged-source
history is 319 of the original 321 inputs. Keep both fingerprints and cohort
counts, rather than relaxing hash checks or relabeling changed sources.

## R277 · Parameter retention and caller scheduling

A private explicit static entry can stay pinned while its caller writes
directly to its formal cells. Keep scheduling permission separate from the
ABI root reason and prove the complete copy and alias window per argument.
A later call blocks an earlier direct store. Even an unrelated retained
array can expose adjacent relocated bytes through unchecked indexing. Reject
that case without a complete bound. In tests vary hardware SP through wrap,
reconstruct each relocated JSR payload and compare typed inputs, returns
and final frames. A missing high-byte mutation must remove the instruction
actually emitted. The VICE harness can reuse a log
directory for two subsecond plans. Verify distinct final manifest paths,
hashes and plan IDs after the batch. See [R277](STATIC_CALL_SCHEDULING_R277.md).

Transient pointer restore removal can expose new equal stores. A leaf used
at two distinct frame addresses needs call-site context. For the next stack
round, account for a branch crossing from the PC *after* the instruction,
including zero-trip loops. Reassembled copies are useful for selecting work
and cannot certify compiler changes.

The shared call calibration runner can spend more host time building RAM
seeds and combining access bytes than executing 6502 code. Preserve a fresh
mutable copy per case and union all activity bits including high addresses.
Changing any runner file changes the frozen input manifest. Use a new output
directory and compare all per-case records. See the R277 timing follow-up.

## R278 • Repeated stack setup and branch cost

When a leaf has multiple callers, a global frame address can be unknown
even though a single outgoing call has exact pointers. Check equality
before updating the physical cell, including writes through aliases. Use
the caller's planned frame for link identity. The current FP may already
point at the child after transient restoration disappears. Check the real
callee's A/N/Z inputs with the entire deletion set hidden from liveness.

Charge 6502 branch crossings from PC + 2. In the expression benchmark a
branch at $08fe reaches $0961 without a penalty. A compact layout would
add a cycle to every zero-trip run. Verify final instruction locations
after any padding decision. See [R278](REPEATED_STACK_SETUP_R278.md).

## R279 · Scheduling arguments in application loops

A literal pointer proof does not permit an early formal write. Another
argument can still read the previous formal through an unrelated pointer.
Retain the original scratch writes and delay every formal until the last
possibly aliasing read. Check disjointness for later direct loads and the
entire register state at the real JSR. A new jump label needs a control
check against the proposed image. The old label inventory cannot certify it.

If two stages need the original call sequence, collect the plan on that
sequence, then bind it to the exact complete unchanged caller at commit.
Review the assumptions of intervening stages when changing their scope.
Track fixed-extent padding separately from shipped byte savings. See
[R279](LOOP_CALL_SCHEDULING_R279.md) and the candidate table placements.
