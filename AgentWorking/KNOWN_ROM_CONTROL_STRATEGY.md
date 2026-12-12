# Known returning KERNAL control targets

Read-only eligibility research against immutable R30 artifacts. No pass source,
public API, language syntax or production behavior is changed. The proposed
first scope is compiler-generated JSR to CHROUT $FFD2, GETIN $FFE4 and SETNAM
$FFBD, under their ordinary KERNAL ABI. Calls retain their full effects/barriers.

This closes a real eligibility gap, but its immediate measured reach is modest:
the 288-file corpus gains no new for-counter or HH00 comparison site under the
existing ASM/module/placement guards. The separate accepted real-ROM fold
application exposes one nine-iteration for site. Neither full tic-tac-toe app
becomes eligible because both contain retained ASM. Do not predict broad
application gains from a ROM-address whitelist alone.

## Generated targets and current typed information

| Target | Compiler source of the call | Initial disposition |
| --- | --- | --- |
| $FFD2 CHROUT | `runtime.emitKernalStringRoutine`, reached from `BuiltinCall.kernal_puts` via `c64_emit.emitKernalPuts` | Candidate known normal-return entry |
| $FFE4 GETIN | `c64_emit.emitKeyboardReadPetscii`, and both loops of `runtime.emitKeyboardWaitRoutine`; AST `Expr.c64_read_petscii` / `.c64_wait_petscii` | Candidate known normal-return entry |
| $FFBD SETNAM | `c64_emit.emitKernalSetName`, AST `BuiltinCall.kernal_set_name`; also disk-loader setup | Candidate only in ordinary non-loader program context |
| $FFBA SETLFS | `Emitter.emitModuleDiskLoaderRoutine` / dependency-row disk loader | Keep excluded with loader scope |
| $FFD5 LOAD | Same module disk loaders | Keep excluded: loads/overwrites RAM and dispatches through a writable vector |
| Computed numeric window + ordinal*3 | `emitModuleAssignedWindowDispatch` / `emitModuleDirectWindowDispatch` | Keep excluded, even if its numeric value equals a recognized ROM address |

These five are the fixed numeric JSR targets found in the C64 emitter/runtime.
The remaining numeric dispatches are module entry windows. Source inline ASM
can name arbitrary addresses and remains a whole-pass barrier.

Typed origin already exists in AST and `c64_emit.zig`; generated runtime usage
flags distinguish KERNAL-string and keyboard-wait helpers. The CLI's
`moduleExprRequiresKernalRom` / `moduleStmtRequiresKernalRom` traversal already
walks these typed cases through calls for bank validation. Its boolean result
alone is insufficient: it also includes disk loading and opaque ASM, neither of
which should become a known returning target here.

Prefer one shared internal external-control classification for R29 and the word
planner, derived from these exact generated service kinds and verified numeric
operands. It is control-entry knowledge, separate from register/memory effects.
An internal emitter marker or typed context can bind origin to the actual call;
the consumer must validate the adjacent unchanged JSR/target. Source ASM cannot
use a marker to bypass its existing global guard. No user compiler flag or new
source option is needed for ordinary supported builtins.

## Firmware contract and its limits

Pinned stock C64 ROM source revision:
`5af165d73077625cbb0ebde68c603d7927a6110f`.

- `rom.cfg` puts JMPTBL at $FF80. `kernal/vectors.s` defines the jump-table
  entries: CHROUT is `bsout: jmp (ibsout)` and GETIN is `getin: jmp (igetin)`;
  SETNAM goes directly to `setnam`.
  [ROM map](https://github.com/mist64/c64rom/blob/5af165d73077625cbb0ebde68c603d7927a6110f/rom.cfg#L32),
  [jump table](https://github.com/mist64/c64rom/blob/5af165d73077625cbb0ebde68c603d7927a6110f/kernal/vectors.s#L27).
- `kernal/declare.s` KVECTORS begins at $0314 and places `ibsout` at $0326,
  `igetin` at $032A and `iload` at $0330. `init.s::restor/vector` installs or
  copies the RAM vectors, with stock `nbsout`/`ngetin` destinations. Therefore
  CHROUT/GETIN are **not unconditionally fixed ROM-only call graphs**.
  [RAM vectors](https://github.com/mist64/c64rom/blob/5af165d73077625cbb0ebde68c603d7927a6110f/kernal/declare.s#L178),
  [initialization](https://github.com/mist64/c64rom/blob/5af165d73077625cbb0ebde68c603d7927a6110f/kernal/init.s#L44).
- Stock `channelio.s::ngetin` selects the current input device, reads the
  keyboard queue in the normal device-0 case, and returns; `editor.1.s::lp2`
  removes a queued character and returns. Other selected devices follow their
  channel routines. `nbsout` dispatches output to screen, serial or cassette
  machinery. These calls perform I/O and may block or use other system handlers.
  [GETIN/channel paths](https://github.com/mist64/c64rom/blob/5af165d73077625cbb0ebde68c603d7927a6110f/kernal/channelio.s#L3),
  [CHROUT](https://github.com/mist64/c64rom/blob/5af165d73077625cbb0ebde68c603d7927a6110f/kernal/channelio.s#L137).
- Stock `init.s::setnam` stores A/X/Y into filename length/address and RTS;
  adjacent `setlfs` stores logical/device/secondary address and RTS.
  [SETNAM/SETLFS](https://github.com/mist64/c64rom/blob/5af165d73077625cbb0ebde68c603d7927a6110f/kernal/init.s#L182).
- LOAD explicitly loads/verifies RAM at an alternate or file-supplied address
  and dispatches through `(iload)`. Its normal-return entry is not sufficient
  proof that compiler code/private entries remain intact. It stays excluded.
  [LOAD](https://github.com/mist64/c64rom/blob/5af165d73077625cbb0ebde68c603d7927a6110f/kernal/load.s#L1).

The needed ABI assumption is precise: supported ROM calls execute with KERNAL
visible and valid normal-return channel/vector handlers. Handlers may perform
their documented I/O and invoke valid whole subroutines, but must not transfer
into compiler-private mid-function labels, synthesize private return PCs,
overwrite executable code, or violate private/static-frame ownership. Numeric
code-address introspection into optimized private instructions is outside that
contract. Custom vectors and replacement ROMs must satisfy the same contract;
the optimizer does not prove their internals or reset them automatically.

This is not a no-callback, purity, no-alias, register-preservation or guaranteed
termination assertion. STOP/RESTORE, reset/cartridge/NMI escape behavior and ZP
normal-return restoration retain their documented limits. IRQ/NMI handlers must
continue respecting application/compiler ownership as before.

Oscar64's pinned `include/c64/kernalio.c` is useful precedent for wrapping actual
ROM entry points with explicit inline-assembly operand effects and native
wrappers, including `krnio_chrout` and `krnio_setnam`. It does not justify erasing
external-call effects. Its BANKIN/BANKOUT macros in this file are nonempty for
Plus/4; they are empty for the C64 branch, so this file must not be cited as
automatic C64 banking protection.
[Pinned Oscar64 source](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/include/c64/kernalio.c#L326).

## Preconditions for a later implementation

1. Keep all existing retained-ASM, module-image and memory-placement guards.
   Also exclude program `.modules` loader/window configurations initially, so
   a computed RAM module dispatch coinciding with $FFD2 cannot be mislabeled
   as a ROM service. Unknown numeric JSR, every numeric JMP, indirect control,
   offset/expression controls and unresolved named entries still decline.
2. Prove the original compiler image cannot own any recognized ROM target.
   A conservative first bound is an ordinary unplaced executable with validated
   load/entry metadata and an enforced image upper limit at or below $E000.
   A more permissive interval proof can follow later. Never infer this from the
   address's spelling alone or from a synthetic census buffer. Banked-out RAM
   at the same address is not a ROM call. Builtin KERNAL visibility remains its
   execution ABI precondition; no new banking side effect should be inserted.
3. Exempt only exact JSR operands $FFD2/$FFE4/$FFBD whose typed/generated origin
   is known. No broad $FFxx or entire jump-table range. The ZP ownership
   `allowedKernal` table answers a different question and must remain separate.
4. Keep each JSR in the actual graph with its existing full barrier/effects.
   X/A facts still reset across calls, CFG outputs remain live at calls, and
   no alias/read/write/lifetime proof gains information from this classification.
   No expression/read/call is reordered or deleted.
5. R29 still requires consecutive header LDA/CMP/branch and unique body entry;
   word reduction still requires the fresh exact shape plus real all-path N/Z
   query on the current buffer. There is no new call inside either matched
   instruction sequence, so external register/workspace changes elsewhere do
   not bypass those local proofs under the ABI entry contract.

The helper could be shared to keep both control guards consistent. Its scope
should remain known control targets; do not extend dead-call-storage alias
proofs, private-parameter eligibility, or generic call clobber knowledge in this
round.

## Frozen census: real apps versus pure cores

Inputs are the 288 immutable R30 actual-stage corpus buffers plus ten accepted
native-source buffers. All stage and original PRG hashes were verified. Every
original corpus image lies below $25FC, well outside the ROM target region.

| Domain | Images containing one of the three numeric calls | Survive existing ASM/module/placement guards | Additional for sites | Additional HH00 shapes |
| --- | ---: | ---: | ---: | ---: |
| 288-file corpus | 75 | 7 | 0 | 0 |
| 10 native-source cases | 1 | 1 | 1 | 0 |

Among the 75 corpus images, 63 are module/placement guarded and five have retained
ASM; the remaining seven are strings/PETSCII, mutable strings, keyboard input,
enum/struct game, optional/union event, C64-builtin smoke and keyboard smoke
fixtures. Their current source loops do not match the new for/HH00 opportunities.
Static three-target call-site totals are CHROUT 5, GETIN 18 and SETNAM 105 across
the corpus, including guarded loaders. These are static sites, not executions.

Both full tic-tac-toe artifacts contain ten generated for bodies and two GETIN
sites, with no word diamonds. Both retain source ASM, so the proposed change
still admits zero sites there. Their image ranges are $0801–$255D and
$0801–$25FC respectively. The ReadyOS root source also has ten for loops and
three ASM blocks, with additional imported shim ASM; it remains excluded too.
The three pure core variants have seven for bodies and no ROM calls. They
already receive the prior loop optimization, so rerunning the branch pass on
their post-branch stage correctly adds nothing.

The one additional eligible site is `fold` in the accepted
`cfg_identity_rom_roundtrip.zp64` application. It contains generated CHROUT and
GETIN, no retained ASM, and image $0801–$0A4C. The analytical result is one
otherwise-admissible hidden-counter body reload, with no added HH00 shape.

Existing-code Peddle execution directly calls its frozen private `fold` at D=0
with value $5BA0. It independently returns $5BA8, executes 186 instructions in
632 cycles before final RTS and hits the existing absolute-LDA body at $08B8
nine times. The initial LDA→ORA substitution projects 18 instruction cycles;
the already available separate dead-N/Z CFG cleanup could project removal of
all nine four-cycle reloads (36 cycles) and three nominal body bytes. These are
existing instruction costs, not assembled after-code or measured speedups, and
exclude downstream branch/page/layout effects and the app's I/O timing.

The accepted R30 normal-entry/real-VICE proof already exercises stock CHROUT,
GETIN, IRQ jiffy change and normal return for this source; that evidence proves
the existing app's supported ABI execution, not the proposed optimization.
See `AgentWorking/optimization/round30-targeted-vice.json` and its provenance.

## Analytical method and next validation

For census only, each recognized numeric JSR is symbolized as an invented named
external target with an appended RTS stub. Calls remain JSR barriers at the same
raw line and conservative instruction size. Unknown numeric controls remain
unchanged. A data barrier separates original trailing aliases/unknown
fallthrough from synthetic stubs. No projected assembly is assembled or executed.

Both original and projected `storage.Model` frame and label facts are asserted
exact (owner, bytes, validity, RAM class, domain, bounds, frame/offset). Thus the
stub namespace neither moves original frames nor supplies a new RAM proof. Word
candidate N/Z results are queried on the **original actual buffer**, and checked
equal against the projected graph; JSR barriers are never replaced with NOPs.
This is counterfactual eligibility research, not an implemented whitelist.

If implemented, tests must include all three actual typed builtins, exact
allowed targets and RAM/ROM-shadow image rejection, decimal/address-expression
and numeric-JMP negatives, unknown RAM/ROM calls, loader/dynamic-window collision,
ASM and placement/module controls, and calls as live-state barriers in both
producers. Add a representative ordinary I/O application with these source loops,
then freeze its same-source baseline and verify native full state/side effects
plus actual stock-ROM entry/normal return. Existing full tic-tac-toe performance
must not be used as a claimed result until its separate ASM boundary is solved.

Evidence under `build/rom-control-agent/`: `inputs.json`, `census.jsonl`,
`summary.json`, `frequency.py/.json/.log`, and private coherent census tooling.
The tooling contains copies of the frozen passes; no pass implementation is
modified. The source references are cached/pinned under
`build/optimization-research/zero-page/`.
