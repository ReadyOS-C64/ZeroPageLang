# R216: native return demand and measured loop candidates

This is an analysis increment, not a new emitted-code optimization. The installed
R215 compiler remains `16986594cebfcc6943e1d9a6d2e2c1d4d1f2f0ea966cbe7ee792c5e4a3585d31`.
Its original/prior size, cycle and memory history remains authoritative. No
additional size/performance gain is claimed here. Existing first-class source
memory, calling convention and zero-page declarations are retained. Main thread
only; no commits, remotes, flags, syntax or ABI changes.

`src/codegen/tass64/private_return_demand.zig` is test/QA-only for now: ordinary
compiler emission does not import it. It borrows the exact emitted assembly and
uses the complete actual CLI-loaded source AST for function ownership and roots.
The fixed point models known JSR-to-entry edges and every real caller
continuation at private RTS. Context unions can retain extra demand; they do not
omit a real context. Actual register reads in callees account for earlier
forwarding/reload elimination. Source assignment publications are consumers;
unknown notes/effects/control, non-call entries, aliases, fallthrough, code
address observers and unknown owners retain conservative protections. Public,
module, placement and explicit ABI roots retain full return-state protection.
AX, SP, I and D stay protected even for private byte/void returns. Only Y/C/V/N/Z
can receive a private return-dead result. This does not redefine any ABI.

Mutation wrappers invalidate the entire fixed point. Removing a caller or nested
callee overwrite, or closing a replaced entry, recomputes demand before another
query. The existing local CFG proof still stops at calls and scope boundaries;
its global return-mask setter is used only temporarily for one anchor's scope,
and is reset after the query. A future replacement still needs its independent
identity, source, memory, observer, layout and cost proof. Do not enable this
analysis in production just because a mask is nonzero.

Eleven focused tests cover unioned callers/branches, actual incoming register
reads through nested calls, real overwrites, invalidation at both caller and
callee, configured/exported/alternate entries, source publications/unknown notes,
recursive propagation, loop reads preceding overwrites, unknown calls/code
observers/fallthrough, and physical flag reads before writes. The full test build
passes1486 tests plus14 optimization-report/4 byte-protocol/4 real-call tests.
The prior R215 audit still reproduces16964 hashes,380 exact emissions and106
source archives. No new Peddle/VICE timing run is attributed to this analysis.

## Actual CLI/source/native census

`build/opt-after/round216/census.py` appends a QA entry to an unchanged copy of
`src/cli.zig`, executes its actual private loader/import resolver, and analyzes
all350 retained corpus images and30 calling profiles. Source hashes/import
input digests and actual assembly hashes are bound to the prior measurements.
The optional `.r216-return-census.zig` shim is removed after building; the exact
QA source/executable/output and hashes are retained in the round directory.
The existing movable-image/hardware-observer guard admits178 images; this is
an image-guard census, not blanket production eligibility for all other passes.

Return demand alone exposes **zero** extra removable pure literal loads, flag
clears or register transfers against the source-aware local CFG proof. A second
census of existing ordinary-static PHA/high-operation/TAX/PLA packet shapes finds
**zero** additional Y bridges. These negative results justify keeping the new
analysis out of production until a measured arithmetic/register recipe needs it.
A separate raw widened-byte high-constant census finds only the two deliberately
ineligible0x19 control helpers, one in each static/stack fixture. Merely broadening
the constant domain would not improve the retained calling matrix.

A source-aware CFG query opting into existing coinductive unread-cycle reasoning
finds **four** new pure candidates under the image guard, all `LDX #0`:

| Native image | Raw assembly line, zero-based | Candidates |
|---|---|---:|
| `parity/control/byte_bound_induction.zp64` |83,153|2|
| static byte branch profile |50|1|
| static byte nested profile |58|1|

These are candidate counts, not measured PRG/cycle savings. The latter loads
repeat in loop headers. The legacy proof rejects revisiting a live query even
when the cycle has no read. The opt-in query checks every reachable consumer,
exit and boundary while closing a read-free backedge. Any removal must be proved
against the retained program with its own writes marked removed, so another
candidate cannot serve as a disappearing kill. No private return mask is needed
for these candidates: actual return state and call barriers stay fully protected.

Next implement a small late pure-value cleanup using this existing opt-in CFG
reasoning, independent of the return-demand experiment. Start with tests for
positive unread cycles and negative first reads, branch exits, source events,
unknown operations and simultaneous removals. Keep pure instructions only and
preserve all real memory/hardware-stack events. Measure all30 static/stack
profiles and350 corpus inputs against R215, then native Peddle full-source/call
state checks and a batched VICE check if the bundle is admitted. Do not weaken
public/configured roots or remove CLV merely because it looks redundant: the
byte-bound counter pass deliberately preserves the old high ADC's V=0, including
at loop exit, while a zero-iteration loop can retain its incoming V.

Reference lesson: pinned Oscar64 `NativeCodeGenerator.cpp::NeedsLive` explicitly
accounts for register-addressing reads and ADC/SBC/rotate carry consumers;
`RequiresYReg` also treats native call requirements explicitly. These support
actual emitted effects and CFG demand, not a generic caller-clobber assumption.
Pinned Prog8 assembly push/pop and register cleanup remain useful targets, but
there is no new compiler comparison in this increment.
