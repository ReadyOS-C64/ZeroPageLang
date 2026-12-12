# Forward a final stack scalar into return registers

Round 140 removes a private scalar slot's final store and immediate reload
when a declaration, assignment or add/sub compound update is followed by
`return` of that exact slot. The value is already in A or A/X. The emitter
keeps the original expression evaluation and arithmetic, then emits the same
return cleanup. It does not mutate the AST, remove statements beyond the pair,
or change frame reservations. Early returns within branches use the same path.

The returned name must resolve to the exact parameter/local slot, and its type
must match both the return expression and function result. Eligible types are
bool, u8, i8, u16, i16 and usize. The existing private-frame and movable-image
proofs exclude external entries, modules/placements, retained assembly and
relevant stack, zero-page, register or resident-address observers. No new
source syntax, calling convention or optimization flag is introduced.

The removed reload established N/Z from the low result. Calls need not leave
those flags related to A. Widened character values also finish with `LDX #0`.
A typed producer check inserts `ORA #0` when needed, retaining C/V and the
value while restoring the original low-byte N/Z. Compound arithmetic already
establishes those flags. Unknown producer forms conservatively normalize.
The source binary-mode ABI and hardware stack balance remain unchanged.

| Workload | PRG bytes saved | Peddle cycles saved |
| --- | ---: | ---: |
| Existing word arithmetic fixture | 17 | 36 |
| Existing stack-to-static bridge fixture | 6 | 13 |
| Existing static-to-stack bridge fixture | 17 | 34 |
| Earlier byte arithmetic fixture | 8 | 15 |
| Earlier word-page arithmetic fixture | 17 | 35 |
| New return-forwarding fixture | 137 | 276 |

Across 324 matched builds, six shrink and all six run faster, saving 202 PRG
bytes and 409 Peddle cycles. The 323 preexisting builds save 65 bytes and 133
cycles. The baseline is the frozen R139 compiler and snapshot plus one fresh
baseline run for the new fixture. Every paired source/import hash matches.
All three static/stack benchmark pairs remain unchanged; they are retained in
both performance and size analysis rather than credited with unmeasured gains.
[Complete matched comparison](optimization/round140-comparison.md)

The 103 saved module/placement control binaries, 818 DLL sidecars/disk payloads,
all zero-page records, non-code section sizes and label sequences match. The
96 standard demo PRGs are unchanged. A fresh VICE program executes a forwarded
word result through an exact-fit six-byte frame at `$C8FF` and checks the border.
Configured storage, benchmark frame sizes and measured stack usage do not grow.

Verification passes: 1,028 Zig tests, 14 report tests, 74 assembler section
checks, 209 host language-pass cases, 566 compile-fail, nine runtime-fail and
109 smoke cases. Native verification covers 1,444,356 differential cases with
all byte pairs, all word values and selected word-pair domains at aligned and
page-crossing frames. Cases include declarations, assignments, compound
updates, parameter targets, branch returns, calls, casts, signed bytes,
booleans and a different-slot control. Static-call bodies are also modified
in the verifier to return legal flags unrelated to their value; the compiler's
source/observer proofs are not bypassed in production code.

Another 8,192 cases check character widening and casts to u16/usize over input
flag states. Four direct/branched main-return cases check the original pointer
cleanup and live stack balance. Results, A/X/P/SP and live software pointers
match the baseline. These checks do not promise stable private local bytes
once a callee returns. The initial lowered prototype exposed that widening,
as well as calls, needs N/Z normalization; verification uses the corrected
compiler pin. Unsupported character escape syntax remains rejected.
[Native return evidence](optimization/round140-native-return-forwarding.json),
[widening evidence](optimization/round140-native-widened-characters.json),
[main cleanup](optimization/round140-native-main-cleanup.json),
[hashes and VICE manifest](optimization/round140-return-forwarding.json).

Across the same 321 programs measured before R137, R137–140 save 757 PRG bytes
and 4,135 Peddle cycles. Three added fixtures are excluded from that cumulative
comparison. Historical original application/core baselines remain separate
from same-source compiler measurements.

The next prototype removes unused math scratch from selected private frames.
The loop demo's greatest live SP falls from five to three bytes above base;
the recursive demo falls from 38 to 28. PRG size, cycles, border result,
hardware-stack depth and final software pointers match. The application-owned
1,024-byte reservations are unchanged by the prototype. Integration must share
operation selection with emission and distinguish zero/one/two scratch bytes
through typed expressions, conditions and call arguments.
[Allocation design](SOFTWARE_STACK_SCRATCH_LIVENESS_PLAN.md),
[prototype evidence](optimization/round140-next-unused-math-prototype.json).
