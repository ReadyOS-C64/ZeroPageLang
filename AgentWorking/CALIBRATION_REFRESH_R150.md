# Pinned native calibration at R150

The same frozen input/output protocol and source kernels were re-executed
through 21 native images: R118, freshly built R149 and R150, Oscar64 size/speed,
and Prog8 stock/no_sysinit. All 2,191 calls pass independent result, input-read,
output-write, copy-prefix/suffix, caller-stack and boundary-canary checks.
R150, R149 and R118 reproduce identical PRGs and complete per-case timing
metrics for all three ZeroPage kernels. Recent stack improvements are therefore
not credited to these static workloads.

| Workload / cases | ZeroPage R150 PRG / cycles | Oscar64 -Os | Oscar64 -O3 | Prog8 no_sysinit |
| --- | ---: | ---: | ---: | ---: |
| Odd constant multiply / 262 | 313 / 115,673 | 349 / 91,383 | 349 / 91,383 | 449 / 183,662 |
| Bounded reduction / 33 | 635 / 128,394 | 463 / 138,045 | 463 / 138,045 | 670 / 396,345 |
| Page-cross copy / 18 | 495 / 46,499 | 226 / 105,630 | 238 / 102,084 | 300 / 203,431 |

Cycles sum the supplied inputs, from benchmark entry through its RTS. They
include internal calls and protocol RAM accesses, with no timed ROM/device
shims. PRG size includes startup and the two load-address bytes. Stock Prog8
has identical timed cycles and 73 more PRG bytes: 522/743/373. Its six fixed
launcher KERNAL shims, versus two for no_sysinit, occur outside timed work and
are explicitly counted. The flat 6510 harness does not model VIC/CIA/ROM time.

ZeroPage uses its frozen default compatibility ZP policy: timed touches are
2/2/4 bytes, resident mapped work 8/28/24 bytes and additional hardware-stack
peaks 4/5/6. Oscar64's native defaults touch 6/12/10 timed ZP bytes under -Os
and 6/12/9 under -O3; Prog8 basicsafe touches 8/14/8. Linker reservations,
outside-load writes, initialization and teardown are separate fields in the
measurement JSON. Do not equate a linker reservation with touched or live RAM.

The pins remain Oscar64 1.32.273 at revision
`443e3232275d43e02928c5f39681ccf4186afeb8`, native `-n -Os` / `-n -O3`, and
Prog8 12.3.5 with `%zeropage basicsafe`, default optimization and the explicit
no_sysinit variant. Their existing native PRGs and companion metadata were
verified against the prior manifests and executed again. No claim about latest
compiler releases is made. Source hashes, commands, image hashes, runner hash
and raw per-input observations are retained in
[the refresh report](optimization/round150-calibration-refresh.json) and
[complete round proof](optimization/round150-literal-word-scratch.json).

The current measured gap is specific. Odd multiply is 36 PRG bytes smaller
than Oscar64 but uses 24,290 more cycles across 262 inputs. Reduction runs
9,651 fewer cycles but is 172 bytes larger. Copy runs 55,585 fewer cycles than
Oscar64 -O3 but is 257 bytes larger. All three are faster than the pinned Prog8
profiles, with copy still larger. Three kernels do not establish general
compiler parity or equivalent language/aliasing/ABI contracts.

Next add the branch/leaf/nested calling workloads to this native protocol,
with volatile runtime seeds so optimizers cannot precompute the result. Freeze
ZeroPage static and stack sources before porting the same algorithms to C and
Prog8. Declare a common image bound below protocol RAM through main-application
code artifacts, and verify all outputs stay inside it. Otherwise a default
whole-address-space image observer can disable ZeroPage's private optimizations
even when the small measured image does not overlap the protocol ports.
Keep the original frozen default-policy calibration separate from this new
machine-ownership profile. Report all ABI/ZP/startup differences.

Profile the current odd-factor kernel to separate call/parameter movement,
arithmetic and result stores before choosing another pass. For copy, investigate
size costs and alias guarantees rather than claiming the fastest result is also
the smallest. Keep the older guarded copy/table prototypes deferred until their
actual read/write and layout proofs are complete.
