# Runtime-input calling calibration

R151 adds six first-class ZeroPage applications and equivalent C/Prog8 ports.
The compiler remains R150, SHA-256
`1ce72fc6a1af443dad4269e368ec7a58503fa8fdad009fba1c8b63cc2293db4e`.
This is expanded measurement, not a compiler-gain claim. Volatile RAM seeds and
byte loop counts prevent the benchmark from being one fixed-result program.
All images fit below the shared protocol RAM and ZeroPage declares that bound
in its main application's `memory` artifact.

| Workload / cases | ZeroPage static PRG / cycles | ZeroPage stack | Oscar64 -Os / -O3 | Prog8 no_sysinit |
| --- | ---: | ---: | ---: | ---: |
| Branching / 257 | 353 / 1,587,502 | 363 / 1,699,697 | 208 / 448,967 | 292 / 1,063,678 |
| Leaf / 225 | 314 / 1,964,185 | 326 / 1,974,905 | 191 / 342,606 | 306 / 1,540,127 |
| Nested / 225 | 436 / 3,856,170 | 561 / 5,664,921 | 235 / 901,144 | 386 / 2,897,247 |

Both Oscar64 settings produce identical PRGs on these three sources. Stock
Prog8 has the same timed cycles and 73 more PRG bytes: 365/379/459. Each number
sums the same cases within a workload; totals across different workloads are
not comparable averages. PRGs include startup and load bytes. Timed work starts
at the actual benchmark entry and ends after its RTS, including internal calls
and port accesses. Language/ABI/inlining policies remain visible differences.

The primary ZeroPage entry explicitly uses `callconv(.static)`; kernel helpers
use the default static convention or explicit stack. The C boundary alone is
`__noinline`; inner optimization is normal. Prog8 uses basicsafe with stock and
no_sysinit launchers. Oscar64 is the pinned 1.32.273 native toolchain; Prog8 is
the pinned 12.3.5 jar under OpenJDK 21.0.10. No latest-release claim is made.

The expanded matrix contradicts any broad parity conclusion from the earlier
three arithmetic/copy kernels. Both ZeroPage modes are slower on these calling
workloads. Defaults also expose a useful control: omitting only the benchmark's
explicit convention keeps its actual static ABI and timing label, but enables
private passes currently gated by any configured ABI function.

| Static entry policy | Branch PRG / cycles | Leaf PRG / cycles | Nested PRG / cycles |
| --- | ---: | ---: | ---: |
| Explicit convention | 353 / 1,587,502 | 314 / 1,964,185 | 436 / 3,856,170 |
| Implicit default static | 272 / 1,534,261 | 251 / 1,730,885 | 373 / 3,623,190 |

Stack controls remain byte- and timing-identical because their explicit stack
helpers still trigger those gates. The default static control remains slower
than Oscar64 and Prog8. It is a source-policy difference, not a compiler fix.
The gates include single-call leaf inlining, fixed-address loads/stores,
word-Y bridges, local folds and leaf coalescing. Audit their actual root/alias /
frame requirements before changing them; preserving an ABI entry need not imply
disabling independent private transformations everywhere.

Memory is measured separately. ZeroPage primary static working storage is
27/25/35 resident bytes; the default-entry controls use 19/19/29. Stack variants
use 24/19/19 resident bytes plus a 256-byte reserved frame region, with written
high-water marks 3/6/19. These traces do not measure active software SP peaks.
Timed ZP touches are 2 bytes for ZeroPage static and 6 for stack, versus
Oscar64 2/3/7 and Prog8 13/10/10. Oscar64 lifecycle ZP touches are 9/10/14;
do not substitute those for timed usage. Primary lifecycle hardware peaks are ZeroPage
static 7/7/9, stack 6/6/8, Oscar64 4/4/4 and Prog8 6/6/8. Linker reservations,
outside-load writes and startup/teardown are retained in raw JSON.

There are 4,242 primary calls across 18 PRGs and 1,414 default-entry control
calls. All pass independent integer oracles, input/result access checks, live
caller-stack preservation, port canaries and ZeroPage stack-region canaries.
Read requirements follow result dependencies: Oscar64 skips the unused branch
sample at count zero; after enough nested doublings some seed bytes cannot
contribute. This is ordinary RAM with inactive interrupts, not a volatile-I/O
conformance test. No timed ROM/device shims are permitted. Stock/no_sysinit
Prog8's fixed launcher shims remain outside timed work and are counted.

All 18 rebuilt primary PRGs reproduce the first images exactly. The portable
repo-owned C++ harness also reproduces every per-case metric, access footprint
and result across 21 earlier images / 2,191 control calls. Inputs, sources,
tool pins, actual binaries, commands, scripts, metrics and footprints are
bound in [the verification record](optimization/round151-calling-calibration.json).
[Examples and reproduction](../examples/benchmarks/calls/README.md).

## Odd-factor profile

The current frozen odd-factor kernel still uses 115,673 cycles over 262 inputs.
Instruction-level replay matches every case's cycles, instruction count and
output. All helpers are already inlined: there are zero timed JSRs, so call
removal cannot explain or close its remaining gap. The masked expression owns
49,649 cycles (42.9%); transfers consume 19,912 and hardware saves 5,502.
Instructions addressing compiler scratch consume 24,628 cycles, overlapping
the opcode groups rather than adding to them. These are instruction costs,
not separately counted bus accesses or all provably removable overhead.
[Exact profile](optimization/round151-odd-profile.json).

Next audit scoped private optimization eligibility around explicit ABI roots,
then runtime-byte-bound loop induction and parameter/data traffic. The loop
drivers currently keep word counter high bytes even when a byte bound and
canonical unit induction could prove them zero. Reuse source/alias/call-effect
proofs; do not assume native inputs, implicit no-alias semantics or unused
public fields. For odd factors, investigate masked staging and result-store
publication, with actual observer/liveness proof. Keep original compiler
baselines, the older default-policy calibration and this new family separate.
