# R217: source-aware pure values across unread cycles

R216 found four retained hot-loop `LDX #0` candidates. R217 adds a final pure-value
cleanup using the existing opt-in coinductive CFG liveness proof. The legacy
query defaults stay unchanged. The actual normal compiler candidate is
`2b079e0b9659cee40d442d71ba15730e47de71588aa1e3925e940df2c7b20f70`,
against installed R215 `16986594…`; final installation is recorded separately.
Main thread only. Existing source/refactor artifacts, source types, settings,
public interfaces, labels and calling conventions stay intact. No new flags or
syntax, commits, remotes or subagents.

## Selection and proof contract

`cfg_dead_values.rewriteUnreadCycles` shares the existing pure literal-load,
carry-setup, numeric logical-identity and register-transfer candidate definitions.
No memory load/store, hardware-stack operation, control instruction or mode-bit
setup is a candidate. A numeric logical identity leaves A unchanged, so only its
N/Z outputs need a dead-value proof. Other candidates require all actual outputs
to be dead. CLV is deliberately retained by this candidate set.

The source-aware query sees actual scalar/parameter/arena assignment consumers;
unknown notes and effects close proofs. Every real call and return still exposes
all surviving CPU state. This pass does **not** use R216's private return-demand
analysis, source result-type masks, or generic caller-clobber assumptions.

A read-free backedge can close a query, but every reachable branch, read, exit
and boundary is checked. The candidate's own write is marked removed before
proof. Reverse selection retains every earlier accepted removal in the mask,
so a later proof cannot rely on a disappearing overwrite, including its own.
Rejected candidates restore their instruction. Tests exercise simultaneous
removals, first reads, indexed reads, physical status consumers, source events,
unknown notes, live exits and zero-trip CLV behavior.

The standalone image/domain proof excludes module policy and fixed placements,
opaque assembly, image/code and hardware-stack observers and ambiguous control.
Software-stack images use the existing narrow overflow-trap-aware proof, with
all overflow/link/frame behavior retained. Explicit static/stack entries require
no ABI relaxation: all call/return state remains live. Only bytes are deleted;
labels, source markers, storage, operands, actual memory/hardware events and
source/helper counters retain order and identity.

## Measured output against R215

All30 calling profiles have fresh7,070 Peddle calls per compiler. Two improve;
28 remain exact, including every software-stack profile and all six retained
explicit real-call static/stack profiles. Every per-case delta is retained and
none regress. Both conventions remain in the size/performance/memory analysis.

| Profile | PRG bytes | Protocol cycles | Working RAM |
|---|---:|---:|---:|
| Static byte branch |244→242|1160352→1135288|17→17|
| Static byte nested |244→242|1269966→1244902|18→18|

These gains are2.16% and1.97%, respectively. Each saves exactly one2-cycle
instruction per loop-header visit, including the zero-trip header. Across the
two separate images:−4PRG bytes/−50128protocol cycles; no working-memory gain.
All ZP byte sets, software-stack reserved/written budgets and hardware peaks are
equal across all30 profiles. These are workload results, not compiler-wide rates.

The350-image corpus has one changed retained fixture:
`parity/control/byte_bound_induction.zp64`:360→356PRG B/30102→28044cycles,
with13working bytes unchanged. The `counter` and `continued` native functions
each lose one load; `partial` and `nonzero` are retained controls. All declared
u16 counters/return values and u8 parameters remain complete. Other349 corpus
images are exact. This fixture was added after the original R137321-input
baseline, whose distinct cumulative history therefore remains−6156B/−106917cy.
Do not add new-fixture or calling-profile deltas into that original comparison.
All106 prior source archives and103 module/placement PRGs/818 sidecars remain
exact. Public exports/ordinals/signatures/relocation and bank/lifecycle metadata
have not been rewritten.

## Verification retained

* Five new feature tests, full1491 Zig tests,14 report/4 byte/4 real-call tests.
  The initial missing-API/test compile errors and their corrections are retained.
 74 section fixtures still assemble identically after stripping section notes.
* Full host235 language-pass/571 compile-fail/9 runtime-fail/109 smoke passes.
  Unsupported/unused source still goes through the authoritative full frontend.
* Four actual backend-selected native primitive pairs pass786432 cases. They
  include linear/diamond cycles, simultaneous loads/logical identity and four
  register transfers. Eight counter edges cover every X and all64 C/Z/I/D/V/N
  settings; supplements cover every counter/every raw P with derived X. A/Y are
  derived and SP rotates among16/127/241/249. Raw endpoint A/X/Y/P/SP, independent
  counter/zero-trip CLV/stored-A oracles, ordered RAM/hardware events and live
  stack match. This is not a Cartesian all-register/SP proof.
* Exact complete-source CLI pairs pass294912 native cases:81920 per changed byte
  profile and32768 for each of the four original fixture helpers. Profiles cover
  all seed/count bytes with derived selector plus eight seed/count edges/all
  selectors, at source D-clear/P24/SPf7. Helpers execute through real external
  JSR/RTS, all count bytes/four incoming AX contexts/all32 C/Z/I/V/N settings,
  derived Y and four rotating SP contexts. Not every three-byte input tuple or
  all CPU states is covered.
* Full raw physical call/return/root CPU and actual complete parameter bytes
  match at917504 boundaries.41041920 actual source register publications and
 436335232 source/scratch/ZP/port read/write events match. Corresponding complete
  RAM and live caller stack match. Hardware journals validate real encoded JSR
  return bytes before comparing callsite identities; **no deleted-spill or idle
  exceptions** are used. Actual fetch/dummy/read domains and every write are
  checked. No CPU/source shadows or public return masks. Raw internal register
  equality at every instruction is not claimed.
* Every257 cases of each changed profile has fresh actual opcode/page-cost traces:
 514 pairs reproduce every saved instruction/cycle count. Each saves exactly
 `count+1` instructions/`2*(count+1)` cycles. Branch/indexed residual costs are
  equal; independent NMOS minimum opcode costs account for all cycles.
* Four independent faults are rejected: wrong physical parameter address, wrong
  actual source register selector, wrong source RAM event identity, and an
  independently assembled extra real PHA/PLA pair in a primitive.
*56 normal-IRQ VICE oracle cases/10steps retain all original native code/data:
  two changed profiles, both software-stack controls and all four original
  fixture helpers. Only same-width BASIC SYS2061→4096 selects an external
  harness. Fixture host-only test6502 main is not executed in VICE; actual helper
  calls use AST-validated full parameter cells and independent AX expectations.

The strengthened QA memory guard initially failed to compile, and a runner was
mistakenly launched against its previous executable. That run was stopped and is
not final proof. The corrected harness now compiles to a new path, promotes only
on success, records source/binary hashes, and every full-source/trace/adverse
runner checks those bindings. All294912 full-source cases,514 traces and four
fault checks were rerun against that verified build. Initial/failed/stale-run
logs remain as history; authoritative final evidence is in the bound proof files.
The normal compiler candidate was unaffected throughout.

Reference lessons remain target-specific liveness/register cleanup: pinned
Oscar64 `NeedsLive`/`RequiresYReg` and backward live-register propagation account
for addressing and flag reads, while pinned Prog8 assembly cleanup explicitly
tracks Y modification and excess register loads. R217 uses ZeroPage's existing
source-aware CFG proof and stronger call/return/source guards, not their ABI or
an assumed LLVM-sized generic register model. No new competitor run is claimed.

## Next measured target

The static byte-branch hot body still assigns a private u8 `delta` through three
ordinary RAM stores (29/3/17), then loads state and adds that cell. A larger useful
step is native register selection for such a sealed private branch-selected
scalar, using a genuinely dead X after the consumer. R217 removes the redundant
header definition; source-aware unread-cycle liveness can establish real X
availability without relaxing a return ABI. First audit original AST/local type,
mutability, every definition/use/alias and logical inline ownership. Preserve
assignment values through actual register publications if storage changes.

A candidate recipe selects constants in X, then TXA/CLC/ADC state, retaining full
binary byte addition C/V/N/Z and original typed values. This is **not implemented
or measured**. Require explicit no-X-read selector paths, actual default/all-path
initialization, no escape/observer/public/frame dependency, closed rewritten
entries and all raw physical call/return state restored by actual later code.
Do not assume source u8 results make X dead. Measure all30 profiles/350 inputs;
keep stack and explicit real-call controls, full parameters, original/prior
history, and native/normal-IRQ proofs. Array/struct/pointer loop selection remains
another larger target if this register recipe has inadequate measured scope.
