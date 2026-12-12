# Optimizations

[R318](../AgentWorking/ARGUMENT_COPY_R318.md) reuses a second word
argument across private wrapper calls. The sum and expression
benchmarks save six cycles per iteration and four to five bytes in
both static and software-stack builds. All parameter stores remain
in the wrapper.

[R317](../AgentWorking/COUNTDOWN_R317.md) uses a single subtraction
to preserve both binary and decimal trip counts before switching
to DEY. The division programs each save two bytes and another 6.50%
to 6.86% of benchmark cycles.

[R316](../AgentWorking/REGISTER_REMAINDER_R316.md) carries the
high remainder in X. Removing two temporary pushes per iteration
reduces peak hardware stack use by two bytes. Both division programs
shrink by 13 bytes and use 22.85% to 23.80% fewer cycles than R315.

[R315](../AgentWorking/EXIT_STORES_R315.md) keeps the count in Y
and reconstructs four private bytes at the division loop exit.
Both division images shrink by three bytes and take 17.89% to
18.50% fewer cycles than R314 with unchanged memory footprints.

[R314](../AgentWorking/RESTORING_STEP_R314.md) combines a private
16-step unsigned division loop into a carry chain and a conditional
increment. The two division examples save 54 PRG bytes each and use
31.53% to 32.26% fewer cycles. The report includes matched Oscar64
and Prog8 runs and distinguishes the full application from its engine.

[R313](../AgentWorking/PRIVATE_SHIFTS_R313.md) recognizes pairs of
private word shifts. In the two division profiles this saves 14 PRG
bytes each and 8.11% to 8.28% of benchmark cycles. The arithmetic
engine is static in both cases.

[R312](../AgentWorking/FALLTHROUGH_R312.md) removes dead jumps and
padding after proven constant stack checks and word shifts. Four
paired benchmark images shrink by 8 to 31 bytes and use 1.36% to
2.50% fewer cycles. Working memory and stack peaks are unchanged.

[R311](../AgentWorking/SHARED_LINKS_R311.md) recognizes two distinct
frame bases for a shared helper. Removing the unused saved frame
pointer stores and loads saves 10 bytes per stack word image and
12 cycles per iteration. The sum and expression profiles use 3.34%
and 2.30% fewer cycles. Their static controls are unchanged.

[R310](../AgentWorking/RECURRENCE_SEED_R310.md) sends a known
zero-index binary first iteration directly into a rotated display
loop and forwards arguments across a private leaf. Both games save
53 bytes and 459 cycles per board with unchanged stack peaks and
zero-page reservations. Decimal execution retains the source helper.

[R309](../AgentWorking/RECURRENCE_CLONE_R309.md) reclaims 87 bytes in
each game by removing the unused out-of-line recurrence routine and
padding while retaining both nine-byte tables. The idiomatic selector
now fits on one page. The board and keyboard suites keep R308 timings.

[R308](../AgentWorking/PRIVATE_ARGUMENTS_R308.md) eliminates five
overwritten argument stores, moves two invariant stores outside a
private display loop and drops three loads. Both game examples save
22 bytes and 316 cycles per board. Their renderer suites use 3.33%
and 3.28% fewer cycles with the same stack peaks.

[R307](../AgentWorking/PRIVATE_Y_R307.md) follows Y through private
calls and returns. At eligible word returns it saves the low byte in
Y while calculating the high byte. It drops a literal Y load only
when all paths discard its Y, N and Z results. Both stack word
benchmarks shrink by six bytes. The four paired word profiles save
0.65–3.93% of their previous cycles.

[R306](../AgentWorking/PRIVATE_PLACEMENT_R306.md) removes a private
routine after all its native calls have been inlined. Its parameter
frame is still used and stays in the image. A bounded search orders
code and data together so the two games save 201 bytes each with
unchanged measured execution time. This currently applies only after
closed display placement. Exports and configured module layouts retain
their existing treatment.

[R305](../AgentWorking/SCREEN_PAGE_R305.md) carries the screen page
in X across a bounded binary loop. Both complete game examples save
40 cycles per cell, or 360 per board. PRG size and working storage
stay unchanged. The decimal path and both indexed store addresses
remain intact.

[R304](../AgentWorking/PRIVATE_WORD_WRITES_R304.md) tracks unused
local word writes across private calls. On word sum and expression
this saves six bytes and eight cycles per iteration with static calls,
18 bytes and 24 cycles per iteration with stack calls. Frame capacity,
hardware peak, zero-page usage and the ABI stay unchanged.

[R303](../AgentWorking/EXPRESSION_STACK_R303.md) keeps an intermediate
low byte on the hardware stack and stores each arithmetic result directly
to private scratch. Word expression saves 11.27% of cycles and seven
bytes with static calls, 10.63% and ten bytes with stack calls. Static
calls also use one fewer hardware stack byte at peak.

[R302](../AgentWorking/WORD_LOOP_LAYOUT_R302.md) keeps the high state
byte in X through an in-memory loop increment. Reordering the loop
and private helpers also recovers up to 35 bytes of branch padding.
Four word programs save 7–42 PRG bytes and 0.66–1.30% of cycles.
Static XOR saves seven bytes and 3.32% of cycles.

[R301](../AgentWorking/INDEXED_FRAMES_R301.md) reuses the low frame
pointer in Y when every incoming frame shares one page. The stack
word sum benchmark saves 7.67% of cycles and three PRG bytes. The
stack expression benchmark saves 11.84% of cycles at the same size.
The compiler preserves hardware stack peaks and working RAM.

[R300](../AgentWorking/WORD_RETURNS_R300.md) uses A and X from a
word return to populate the next private stack frame. The stack
word sum benchmark uses 3.15% fewer cycles and 10 fewer PRG bytes.
Word expression uses 1.94% fewer cycles and 6 fewer bytes. Both
retain every local and argument store and their original stack peaks.

[R299](../AgentWorking/LOOP_CARRY_R299.md) reuses the loop counter in A
and the high byte of a running total in X. The branch workload uses
6.54% fewer cycles and 9 fewer PRG bytes with static calls, and 7.11%
fewer cycles and 6 fewer bytes with stack calls. Working storage,
formal writes and hardware stack peaks are unchanged.

[R298](../AgentWorking/STACK_ENTRY_R298.md) skips private software-stack
parameter reloads when every caller already supplies the required register
and flag values. The branch benchmark saves 3 bytes and 3.40% of cycles.
The nested benchmark saves 5 bytes and 1.06% of cycles. Both keep the
same parameter writes and stack reservations.

[R297](../AgentWorking/DISPLAY_SLOTS_R297.md) carries a captured
index in Y and places runtime data and routines in unused call padding.
Both games save 50 PRG bytes and 36 cycles per board with unchanged
working storage and hardware stack peaks.

[R296](../AgentWorking/DISPLAY_CALLS_R296.md) reuses staged arguments
across a read-only leaf and initializes invariant arguments before a
private display loop. Both games save 354 cycles per board. File sizes,
RAM and hardware stack peaks stay unchanged.

[R295](../AgentWorking/MASK_SHIFT_R295.md) shifts a predicate mask
at full width on the first iteration. When the remaining bits fit
one byte, later iterations use a single shift. Both games save 405
cycles per board with unchanged size and memory use.

[R294](../AgentWorking/NESTED_FORWARD_R294.md) reuses the first
word argument of a private stack call when it duplicates a local
and survives the call unchanged. The explicit nested stack benchmark
shrinks from 494 to 480 bytes and uses 1.74% fewer cycles. The paired
static benchmark stays at 447 bytes and 138,290 cycles.

[R293](../AgentWorking/DISPLAY_LAYOUT_R293.md) shares identical
display stores across two arms, shortens the branch and checks the
page costs of two routine orders. The programs shrink by 46 and 74
bytes. Each dispatch saves one or two cycles.

[R292](../AgentWorking/ROTATE_PUBLICATION_R292.md) keeps the high
offset of a private display loop in X and reuses its pointer low
byte. The compiler writes the remaining private results at the loop
exit. Both games use 2,268 fewer cycles per board, about 17.5%,
with no change in PRG size, RAM or stack use.

[R291](../AgentWorking/INDIRECT_DISPLAY_R291.md) extends display store
sharing to closed programs with a bounded, counted record. It checks
the record's initialization, aliases, writes and subscripts before
moving code. The two Tic-Tac-Toe programs save 693 and 659 PRG bytes
and about 0.56% of gameplay cycles compared with R290. Each uses one
byte of existing padding as scratch.

[R290](../AgentWorking/GAP_CLEAR_R290.md) reuses private startup padding
after rotating a counted loop. If a separate runtime entry patch is
also private, the screen clear can execute eight iterations per branch
without growing the loaded image. Both Tic-Tac-Toe applications save
669 cycles per redraw with unchanged data and stack usage.

[R289](../AgentWorking/DISPLAY_COMPACTION_R289.md) shares identical
initial display writes between two branches and reuses known X
values. In closed direct images, the compiler can spend part of
the recovered space to execute two or four screen clear iterations
per branch. All seven affected demos are smaller and faster than
R288, with 156 bytes and 3,054 cycles saved in total.

For repeated literal screen and color stores, the compiler can keep a
constant in X and share matching instruction suffixes ending in a
return. [R288](../AgentWorking/DISPLAY_RUNS_R288.md) reduces seven
demos by 332 bytes and 259 cycles in total. Each uses one more byte
of private scratch. The pass checks the cycle cost on both edges
and keeps every screen and color write in order.

For a private counted loop with a word stride, a mask and two
page-aligned pointer stores per arm, the compiler can move the binary
loop test to the end and keep the high byte in X. The original decimal
loop remains. [R287](../AgentWorking/ROTATED_LOOP_R287.md) saves
15.39% and 15.26% of renderer cycles in the two Tic-Tac-Toe programs.
The faster loop fits in existing padding and uses no extra RAM.

A private binary stride can keep its table index in Y across both
the first iteration and later updates. Only the decimal helper return
reloads the selector. [R286](../AgentWorking/STRIDE_INDEX_R286.md)
saves four cycles per pixel at unchanged PRG size in both games.

A closed static image can reuse space from repeated register definitions
and compiler scratch stores at startup. A jump skips the relocated call
arguments. The compiler checks each operand for observers and keeps
all user initialization stores in order. [R285](../AgentWorking/STARTUP_PLACEMENT_R285.md)
saves eight PRG bytes and 305 startup cycles in both games.

The compiler can use Y to copy an argument across a predicate while
keeping a word in A/X. Both arms must overwrite Y before its next use
and the first addition must replace the flags from the omitted reload.
[R284](../AgentWorking/SELECTOR_REGISTER_R284.md) saves 324 cycles
per board redraw in both games at unchanged size.

In a private inlined word recurrence with proven clear carry, the compiler
can test decimal mode by adding one to $99. The binary path reuses clear
carry for the stride. The decimal path restores the original register and
flag state before the helper call. [R283](../AgentWorking/CARRY_GUARD_R283.md)
saves 306 cycles per board redraw without changing program size.

In a private counted loop the compiler can store the captured index
directly to the argument of an inlined word recurrence. It preserves
both stores and proves the intervening reload's flags are unused.
[R282](../AgentWorking/CAPTURE_FORWARDING_R282.md) saves four cycles
per pixel in both games.

For an inlined loop that updates a private word by a byte stride, the
compiler can keep the low byte in A and increment X only on carry.
This requires a proven binary path and no later use of the changed flags.
The decimal fallback stays intact. [R281](../AgentWorking/BINARY_STRIDE_R281.md)
saves another 357 cycles per board redraw at unchanged PRG size.

The final layout pass can move private byte arrays and compiler lookup
tables into unused padding after a return. It checks each indexed load for
bounds and page crossings, then verifies that code and writable addresses
are unchanged. [R280](../AgentWorking/CONSTANT_PLACEMENT_R280.md) saves
67 loaded bytes in each Tic-Tac-Toe application at unchanged cycle counts.

A counted loop calling a private static helper can reuse proven pointer
constants and an index already in Y. The compiler keeps potentially
aliasing argument reads ahead of parameter writes. It retains the real
call and its address. The [renderer tests](../AgentWorking/LOOP_CALL_SCHEDULING_R279.md)
measure 333 fewer cycles per board at unchanged PRG size.

For consecutive private software-stack calls, the compiler can reuse a
saved frame link and the existing frame and stack pointers. It proves the
values at the particular call, even when other callers use a different
frame address. It checks which registers and flags the callee reads, keeps
all parameter stores and verifies the final branch layout. The
[stack measurements](../AgentWorking/REPEATED_STACK_SETUP_R278.md) cover
two real nested calls across a range of input sizes.

A private `callconv(.static)` helper can receive scalar arguments directly in
its existing parameter cells. This saves the copy through compiler scratch
while retaining the real call and frame. Each argument must be safe to write
early. For example, in `pair(first, later())` the first value stays staged
across `later()`. A proven final word can still use direct stores. The
[ABI rules](abi.md) describe the register and memory checks. The
[paired measurements](../AgentWorking/STATIC_CALL_SCHEDULING_R277.md) include
the unchanged software-stack controls.

Native value analysis combines unsigned bounds with known bits. Actual logical
instructions, shifts, wrapping byte updates and comparison edges can establish
tighter facts than intervals alone. Calls and aliases invalidate affected facts;
source types and array lengths do not substitute for native control-flow proof.
These facts support optimization eligibility while separate checks retain ABI,
memory, volatile-access and image-observation requirements.

Within generated function blocks, flag-aware cleanup removes redundant
hardware-stack push/pop pairs and RAM reloads. It tracks whether N/Z describes
A, or proves the affected flags unused before their next definition. Reloads
require canonical compiler-owned frame/scratch storage and an unchanged byte
already held in A. Calls, aliases, unknown accesses, volatile reads, assembly,
and control-flow joins revoke the relevant facts. Decimal ADC/SBC does not
establish the N/Z-to-A relation. Module relocation paths retain their existing
lowering. Assembly records the removed pair/reload counts in a trailing comment.

Adjacent typed struct/array reads can reuse a pointer already held in `$fb/$fc`.
The pass uses explicit NMOS register/flag/memory effects and frame byte offsets,
including overlapping root/field labels. It proves the pointer source lies in
ordinary RAM using conservative layout bounds; names alone are insufficient.
The removed copy's A/N/Z outputs must die before use. Target reads retain their
width and order, and proven disjoint local stores can keep the cached base.
Source/scratch writes, unknown or indirect stores, calls, control-flow joins,
unmarked indirect/volatile accesses, opaque assembly, and unknown instructions
invalidate it. Module images keep their existing relocation-covered path.

Ordinary static comparisons select immediate or compiler-owned static-slot
`CMP`/`CPX` operands when possible. The left operand is evaluated first, so a
call can still change the right operand before it is read. Word comparisons
test high bytes before low bytes. Indirect/volatile right operands keep their
full-width reads; module images retain relocation-compatible staging.

Static `if`/`while` comparisons and logical conditions branch directly without
materializing intermediate booleans. Short-circuit effects and stable source
control labels are preserved. Module and software-stack conditions keep their
established paths. Tight clear-screen/multiply helper loops use bounded page
padding when necessary to prevent taken-branch page-cross penalties; this can
increase PRG size, as recorded in the measurement history.

Suitable literal multiplications use target-cost-bounded shift/add sequences.
Byte-result operations retain low-byte behavior; A/X word-result operations
preserve full-width results. Zero/one factors still evaluate the other operand,
and word volatile accesses retain their original read width. Dense constants
and sequences that would exceed the byte-cost bound use the general helper.
That helper consumes multiplier bits through the shift carry flag, avoiding a
separate load-and-mask test on each of its 16 iterations.

`zp64c` selects immediate `ADC`/`SBC` instructions for integer literal addition
and subtraction. Addition accepts the literal on either side; subtraction
preserves operand order. Word operations propagate low-byte carry/borrow into
the high byte and return the result in A/X under the existing ABI. This avoids
temporary memory and excess hardware-stack traffic. It does not change the
accepted language or promise register/status preservation beyond the ABI.

Static bounded loops can hoist a proven-zero index capture high byte and substitute
immediate zero for high-byte reads. Captures remain `usize` in source and retain
their complete static frame representation. Initialization, prefix read ranges,
callee effects, aliases, and dead setup registers/flags are checked before
moving a store. The low capture byte is still written each iteration. Zero/one
trips, unknown writes/calls, recursive callees, and opaque assembly retain the
original stores. Module and software-stack lowering remain separate paths.

Direct ALU operands avoid stack/scratch staging for scalar ADC/SBC/AND/ORA/EOR.
Mutable right operands are read after left-side effects. Commutative compound
assignments keep right-side effects before reading the destination. Loops can
also hoist invariant pointer-base setup through proven scalar callees while
leaving every target read at its original position.

Literal unsigned shifts select small target sequences for zero, one, byte
extraction, and residual byte shifts. Other constant counts share specialized
entry points and kernels, avoiding repeated count staging. Dynamic kernels
use X as a counter instead of modifying a memory byte every iteration. Unused
directions, count storage, and helper bodies are omitted. Operands, including
volatile word loads and zero-shift effects, are still evaluated once, and
oversized/signed/unsupported literal shifts remain rejected. Module images
retain their relocation-compatible shift routines. See the engineering history
for complete register/flag proofs and cost tradeoffs. Left 14/15 share a fast
byte-operation outline; a single such count alongside a dynamic left kernel
can cost five/six additional bytes for the measured CPU saving.

Existing code generation also prunes helpers through feature-use flags,
compacts large aggregate copies, and applies conservative adjacent assembly
peepholes. Private-function tree shaking follows an exhaustive AST call graph;
unused function code, static frames, and helpers used only by those functions
are omitted. All declarations are still validated before pruning.
Roots include `main`, explicit source and DLL exports, fixed function placements,
and explicitly configured ABI functions. Reachable opaque assembly conservatively
retains all source functions. Generated assembly records removal/retention
reasons when pruning occurs. Global constant-data pruning is a later pass.
DLL exports must remain callable by external clients even when the compiling
application contains no direct call. See [module contracts](reu-overlays.md).

Optimization work is measured against fresh unchanged-source baselines.
[Testing](testing.md#optimization-measurements) describes report generation and
timing limits. The engineering [roadmap](../AgentWorking/OPTIMIZATION_ROADMAP.md)
and [history](../AgentWorking/OPTIMIZATION_FINDINGS.md) record research, tradeoffs,
and measured results.

Constant-result scalar switch expressions choose between constant output,
a guarded interval, and a bounded byte-indexed table using a complete byte
cost, including bounds, defaults, holes, and data. Selectors execute exactly
once, including volatile word accesses and selectors whose result is discarded.
Word bounds check both bytes; signed scalar keys retain their raw representation.
Biased absolute operands avoid decimal-sensitive index subtraction. Low custom
images account for an unbiassed prefix instead. Every constant prong is validated
through ordinary lowering before selection. Dynamic results, captures, module
relocations, and explicitly assembly-referenced dispatch blocks keep the existing
path. Tables have compiler-owned readonly sections; source control-label counters
and names remain stable, with optimized dispatch anchors coalesced.

Y can retain the value of a canonical ordinary-RAM byte across unchanged RAM
reads and proven disjoint local stores. Reloads of that byte become TYA; a
redundant load/TAY pair disappears when A/N/Z die before use. Facts describe
retained instructions only. Source writes, aliases, index changes, calls,
control-flow joins, IO/unknown reads, opaque assembly, and uncertain layout revoke
them. Volatile reads remain in place. This extends the explicit NMOS register
and memory model rather than relying on register-name text matches.

Relative software-frame word arithmetic can retain its low result with one
balanced hardware-stack temporary while Y addresses the high operand. The
existing private arena, image and hardware-observer proof must all pass.
Frames, full-width parameters and scratch reservations remain unchanged;
physical/public/module/foreign observers keep the prior software scratch path.
The emitter preserves raw AX/Y/status/SP, and subsequent ordinary liveness
cleanup may remove an actually dead Y definition. This saves four to six base
cycles per selected operation, at the cost of a possible extra hardware-stack
byte. See [R276 measurements](../AgentWorking/RELATIVE_WORD_TRANSPORT_R276.md).

Constant record strides can share fixed-factor multiplication helpers after
counting their actual generated call sites. The complete helper/call cost and
one global generic-helper credit determine selection. Supported factors are
powers of two or one more than a power of two; small/excess-cost cases retain
existing lowering. Source indexes still evaluate once at full supported width.
Unmatched/placed users keep the generic helper; assembly/private-helper name
references pin the old path. Removing the last generic user prunes its RHS and
loop while retaining required LHS/result scratch. DLL lowering stays unchanged.

The helpers specialize the generic NMOS sequence, including decimal zero-plus-
source adjustment, final carry, overflow and high-byte NZ; they do not insert CLD
or alter Y/stack balance. This exact helper proof is stronger than ordinary
binary-source semantics. Source address calculations under external decimal mode
can depend on relocated frame addresses; normalized-frame probes are explicitly
separate from untouched production-PRG checks in the engineering history.
