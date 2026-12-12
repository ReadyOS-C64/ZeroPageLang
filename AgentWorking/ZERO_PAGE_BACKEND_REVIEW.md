# Zero-Page Backend Independent Review

2026-11-10. Read-only review by the zero-page strategy/policy worker of the
main-owned draft `src/codegen/tass64/zero_page_allocation.zig` and its pipeline,
entry, placement and assembly-frontdoor integration. No shared backend files
were edited by the reviewer. Findings were sent to the main thread promptly;
status below distinguishes initial draft defects from supported limitations.

## Concrete correctness findings

1. **P1: buffer ownership after late-pass failure.**
   `pipeline.zig::emitProgramWithOptions` has an outer error cleanup for
   `assembly`. The existing finalizer consumes/frees that allocation on success.
   A new error from the subsequent policy pass therefore triggers cleanup of an
   already-freed old buffer, in addition to cleanup of the new optimized buffer.
   Introduce an explicit ownership-transfer flag when finalization succeeds.
   Exercise a deliberate policy error through the full public emit API under
   `std.testing.allocator`, not only the policy helper. Reported to main.

2. **P1: uppercase ROM-service checks can be bypassed.**
   The source inline-assembly analyzer accepts mnemonics case-insensitively and
   preserves their original spelling. `machine.Instruction.parse` uses a
   case-sensitive enum lookup. Consequently `JSR $FF87` / `JsR $A000` bypass the
   draft `validateServices` loop even though lowercase forms are rejected.
   Normalize the control-transfer mnemonic locally or use an explicit
   case-insensitive classifier. Add full-source mixed-case rejection cases.
   Reported to main.

3. **P1: address expressions bypass literal-only ROM checks.**
   The inline-assembly frontdoor accepts an external `jsr $a000+0` or
   `jsr $ff87+0`; these are valid assembler expressions. The machine operand
   parser returns `unknown`, and the draft service validator skips it. Reject
   unknown/expression call/jump operands in borrowed profiles unless their
   targets are rigorously resolved. Ordinary generated direct function/helper
   symbols can stay permitted. Indirect JMP is already rejected by the source
   frontdoor and needs no redundant source exception. Reported to main.

4. **P1 design/precondition: bare ownership begins before main.**
   A default BASIC SYS launch arrives with stock interrupt handling live. The
   entry helper snapshots/initializes claimed KERNAL bytes before user `main`
   can disable IRQ and CIA NMI sources. Merely declaring application interrupt
   ownership or putting SEI first in main is insufficient. Main accepted a
   source-level BASIC-stub rejection for bare mode and an explicit precondition
   that the external caller has completed IRQ/NMI takeover before entering
   `zeropage_entry`. No automatic takeover is promised by this first mode.

5. **P1 configuration conflict: a low-origin image can occupy the pool.**
   Existing image settings permit origins below $0100. An explicitly enabled
   allocator must reject low load/run origins or check actual assembled image
   extents against every physical zero-page claim. Otherwise a source scratch
   alias and executable bytes can occupy the same page-zero address, and entry
   initialization can overwrite code. Snapshot/helper resident storage must not
   overlap the owned pool either. A first-pass low-origin rejection is simpler
   than an incomplete overlap inference from assembly text. Reported to main.

## Checks that look sound by inspection

- Pointer aliases are rewritten consistently for console/string destination,
  generic pointer, and string/source pairs. `zeropage_kernal_ptr` remains an
  alias of the remapped string/source pair. Main also replaced startup-copy
  helper hard-coded $FB–$FE operands with aliases; bank-mask immediates must
  remain unchanged.
- A selected scalar scratch definition is replaced with an address alias and
  its old data directive removed. The initialization mask covers every selected
  scratch byte. Pointer and software-stack claims have separate lifetimes;
  software-stack initialization still occurs in the normal main prologue.
- Lifecycle save runs immediately after `zeropage_entry`, before startup copies
  or preloads. The call/leave wrapper is inserted before the source main code
  section, so normal returns from source main reach a single epilogue. The
  emitter orders main first; both static and software-stack main use this
  section boundary.
- Snapshot/init/restore use bounded absolute/zero-page indexed loops with
  counts <=249 and no $FF wrap. They do not use a remapped indirect pointer to
  restore that same pointer. A/X/Y/P are saved around the helpers, preserving
  decimal and interrupt status and balancing the hardware stack.
- Direct indexed scratch references, indirect references, address immediates,
  out-of-bounds offsets and named opaque-assembly references pin candidates.
  The first pass does not change array/indexed wrap semantics or share lifetimes.
- Applying allocation after prior optimizers preserves their existing proofs
  on the old compiler-owned RAM layout, avoiding a blanket reclassification of
  system zero page as ordinary RAM. Do not rerun those old-layout proofs after
  relocation without new owned-zero-page modeling.
- Free application bytes $FB–$FE are separate from the restoration mask;
  KERNAL-mode restores actual claimed BASIC bytes, bare mode actual claimed
  $02–$FA system bytes, and explicit reservations stay unclaimed.
- New pools reject module/loader coexistence until a shared zero-page ABI is
  represented. Existing omitted-profile builds should remain byte-identical.

## Proof obligations and supported limits

The old host runner stops at `test6502.pass` or `zeropage_test_exit`, before main's
RTS and the restoring epilogue. Entry/lifecycle tests must start at
`zeropage_entry` and continue through main/leave to the host return sentinel.
Main is changing this path; it must be validated using seeded complete zero
page and protected-byte checks, including early main returns and placements.

Opaque inline assembly using raw physical zero-page addresses must respect the
application's declared range/reservation contract. A useful additional guard is
to reject statically visible literal accesses that overlap actual selected
scratch claims unless they are intentionally declared; unclassified raw ROM
calls must not be presented as checked safe calls. Self-modifying control flow
and replacement ROM/cartridge behavior are outside the stock KERNAL proof.

Current compiler scratch definitions are individual labels, but the collector
would need extra canonical-alias handling if two labels were later emitted at
the same cell. It presently selects only the final alias whose next line is a
data directive; moving it alone would strand an earlier alias at the old
address. This is a future emitter-shape hazard, not an observed current scratch
layout regression (module alias groups are excluded).

Normal return restoration does not support asynchronous STOP/RESTORE BASIC warm
entry, arbitrary BASIC ROM calls during borrowed execution, or reentrant entry
snapshot stacks. These are explicit limitations rather than reasons to block
ordinary KERNAL/BASIC-off programs and their measured optimization gains.


## Follow-up status

The main thread implemented the reported buffer ownership transfer, local
case-insensitive/expression-aware control-transfer classification, bare BASIC
stub rejection and low-image rejection. A further direct-symbol-offset bypass
(`jsr main+$9800`) was reported and added to the rejection matrix. Review remains
read-only for shared backend files.

The separate `zero_page_backend_tests.zig` worker-owned module now covers these
public error paths under the testing allocator, compatibility structure, actual
scratch aliases/init/entry wrappers, BASIC capacity fallback, pointer remapping,
address/index/ASM pinning, module boundaries and map-address disagreement. Native
lifecycle tests are owned by the independent integration worker.

The dedicated backend matrix now passes: 12 new substantive tests plus two root
import tests, using private caches and the testing allocator, with no leaks.
`build/zero-page-agent/backend-unit-final.log` records the completed run. It
verifies the reported case/expression/offset ROM errors, lifecycle entry policy,
low-origin rejection and public pipeline cleanup paths. Positive assertions use
actual current call-argument scratch, rather than assuming an older arithmetic
scratch shape. This closes the review's identified draft defects at the unit/
generation layer; native lifecycle and real KERNAL proofs remain independent.

## R21 private-parameter review

Reviewed the current `collectParameters`, `candidateUses`, mixed request replay,
rewrite, lifecycle masks and parameter map metadata. This is an independent
source review; native execution and performance measurements remain owned by
the main/integration workers.

- Actual static-frame ownership, a unique definition and exact AST parameter
  type/width are all required. Colocated labels pin every member of an alias
  group; duplicate definitions deliberately produce duplicate facts. Flattened
  aggregate fields and return/local cells cannot qualify by label shape alone.
- Named address expressions, indexed/indirect/out-of-width references and
  opaque source assembly pin the affected storage. Graph eligibility excludes
  public/configured ABI roots, placements, nonstatic/module frames, recursive
  SCC members and retained opaque assembly. Ordinary known nonleaf callers can
  qualify; pointer parameter values do not imply slot-address escape.
- Whole scalar cells move without lifetime overlay. Both scratch and parameter
  claims participate in initialization, owned-byte reporting and normal-return
  restoration. Moving a parameter does not change caller/bridge symbol names.
- Allocation ranking can overestimate benefit for explicitly forced absolute
  modes; that affects profitability, not instruction/addressing correctness.
- Raw numeric accesses into an application-owned pool must be excluded with
  `.reserve`. A source pointer to `$02` can alias a newly promoted parameter if
  the application admits that address for compiler ownership. This boundary
  must be explicit in the language/memory contract and exercised with reserved
  ranges; the late pass does not reconstruct arbitrary physical-pointer
  aliasing from source expressions.

The original map policy replay proved physical claim/address consistency but
accepted a parameter-kind claim without independently checking its source
identity or eligibility. The new isolated `zero_page_parameter_map.zig` helper
closes that metadata gap: one exact marker per AST parameter, exact scalar
width, source graph/ownership restrictions, no phantom/public/duplicate claims,
and consistent allocated/spilled/excluded statuses. Its synthetic facts only
describe declared parameter widths; they explicitly do not prove old frame
layout, aliases or indexing after that storage has been removed. Those remain
the trusted producer's extraction proof. Its five substantive private tests
pass, including all allocator failure points, with results in
`build/zero-page-agent/parameter-map-unit.log`.

A conservative diagnostic edge was reported and resolved with main: the source
classifier's slot-address escape follows some storage-shape exclusions. Thus a
source `&parameter` combined with aliased/indexed/malformed storage can have a
valid earlier storage exclusion, while clean synthetic facts expose
`address_escape`. The map helper permits only those earlier storage exclusions
in that case, still requiring excluded status and no claim. Later
`assembly_sensitive` cannot conceal a source escape. The unit matrix explicitly
checks accepted aliased/indexed exclusions and the rejected later exclusion.
