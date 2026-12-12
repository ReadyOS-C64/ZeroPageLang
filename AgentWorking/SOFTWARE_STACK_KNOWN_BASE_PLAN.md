# Fold stack bridges entered with known base pointers

Implemented and verified in R142. See `SOFTWARE_STACK_KNOWN_BASE.md`; the next
measured step is `SOFTWARE_STACK_CONSTANT_ARGUMENT_PLAN.md`. The text below
records the original prototype and its proof requirements.

The next measured performance target is the static-to-stack bridge in pure
static callers whose SP and FP are both known to equal the configured base.
Main's static entry initializes both pointers. A completed private bridge
restores SP to its frame base and leaves FP there. Repeating the same bridge
from such a static caller need not reread these pointers or check a fitting
constant reservation at runtime.

The R141 prototypes specialize one bridge in each static benchmark driver.
The driver is called only by static main. It starts at `$C800`, each bridge
returns to that same state, and every selected callee frame fits within 256
bytes. Updating just SP's low byte publishes the new end; its high byte and
both FP bytes already have the required values. Arguments retain their order.

| Stack workload | PRG bytes saved | Peddle cycles saved |
| --- | ---: | ---: |
| Branching accumulator | 31 | 2,560 |
| Leaf accumulator | 31 | 2,048 |
| Nested update | 31 | 1,537 |

All three retain the complete workload result, A/X/P/SP and software pointers
at their assertion hooks. The nested workload's dynamic stack-to-stack guard
is retained. These are assembled prototypes, not enabled compiler behavior;
see `build/opt-after/round141/known-base/verification.json` and the durable R141
next-prototype report. Unused overflow-trap bytes remain in the prototypes.

## Required proof and implementation

- Reuse the private stack and movable-image proof. Keep modules, placements,
  exported interfaces and raw memory/register observers on their existing ABI.
- Establish main's initial state from its actual convention. A stack-mode main
  has an active frame and cannot seed a generic base-state assumption.
- Build the retained source call graph. A static function is eligible only
  when it is reachable from main and every possible incoming context has base
  SP/FP. An incoming call from a stack function introduces an unknown active
  extent. Propagate unknown state through static callees; handle static cycles
  as a graph, rather than assuming recursive depth is known.
- Treat opaque runtime effects and unresolved calls as unknown until their
  SP/FP preservation contract is proved. Do not derive pointer state from
  runtime calls merely because their return type is scalar.
- Audit argument evaluation against bridge publication. The current bridge
  explicitly rejects `exprContainsCall` arguments; preserve that rejection.
  Nested argument calls must not inherit an outer bridge's base-state fact if
  this language restriction is later extended.
- Keep the exact reservation guard when the constant frame does not fit.
  Preserve trap timing/state for those paths and avoid claiming a successful
  comparison against a baseline that traps.
- Preserve the old guard counter for omitted checks and later dynamic calls.
  Keep source labels and the same callee frame/parameter offsets.
- Change only pointer bytes that differ. Prove the unchanged high-byte case
  from base plus frame, and handle page-crossing tops by publishing both bytes
  as required. Do not assume the default `$C800` or default ZP pairs.
- Exercise mixed static/stack incoming edges, pure static recursion, runtime
  barriers, remapped pointer pairs, nonzero base low bytes, exact fits,
  undersized reservations, nested calls and all three benchmark pairs.

First share these state facts with bridge emission without changing ordinary
unknown-state bridges. Then integrate the fitting-base specialization and
measure the current full corpus. Both size and cycle reports must retain all
static counterparts, the pre-pass snapshot, hardware stack depth, live SP peaks
and written/reserved software stack bytes.
