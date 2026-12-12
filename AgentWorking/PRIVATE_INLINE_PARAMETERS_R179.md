# R179: unread private inlined parameters

The original static leaf benchmark already inlined its small helper, but still
published the input word to a parameter object that no remaining instruction
read. R179 removes those two stores and the exact two-byte allocation. This
extends the existing private scalar store pass; it adds no language feature.
The source refactor to first-class memory/calling-convention declarations stays
intact. Both static and software-stack benchmark families remain in every run.

| Original profile | PRG bytes R178 → R179 | Protocol cycles R178 → R179 | Working RAM |
| --- | ---: | ---: | ---: |
| Static leaf | 249 → 241 | 1,191,365 → 1,105,605 (7.20% fewer) | 23 → 21 B |
| Default-entry static leaf | 221 → 213 | 1,268,125 → 1,182,365 (6.76% fewer) | 19 → 17 B |
| Default-entry static nested | 312 → 304 | 2,606,317 → 2,520,685 (3.29% fewer) | 27 → 25 B |

These are the existing 225-case protocol totals, with independently calculated
outputs. Each changed case saves exactly eight cycles per loop iteration.
There is no branch-page timing contribution: 18 independent instruction traces
cover counts 0/1/255, both leaf entry profiles, and static/stack nested controls.
The other eleven original profiles, including every software-stack profile and
both expression-chain profiles, remain unchanged. Hardware/software stack peaks,
software reservations, and timed/total zero-page footprints agree in each pair.
All six supplementary public parameter examples also remain unchanged; their
public interface deliberately prevents this private-storage optimization.

The saved 344-program corpus has eight changed images: 68 fewer PRG bytes,
444 fewer measured host-emulated cycles, and 17 fewer static frame bytes across
eleven parameter objects. No corpus size or cycle regression occurs. The common
321-program R137 pre-optimization corpus now totals 4,837 fewer bytes and 64,761
fewer cycles. These sums describe those fixed tests, not a general speed claim.
All 103 saved module/placement controls and 818 module/disk sidecars agree.

The proof requires a scalar parameter from the actual source AST/frame plan,
one genuine inlined site in a static caller, no remaining real callee entry,
call, address or other reference, and no public/module/placement/explicit ABI
root. Every declared byte must have exactly one emitted writer before that
site, in its real caller section. Full emitted reads, aliases, escaping address
expressions, unknown effects, source image/stack observers and incompatible
storage geometry keep the original code. Canonical whole byte/word objects alone
can disappear. All producers, live registers/flags, actual calls and stack
accesses stay. A distinct typed parameter event records the argument at its
actual caller-side publication; it is never presented as a callee local write.

Verification:

- Seven new tests; 1,244 Zig tests and 14 optimization-report tests pass.
- Full host suite: 229 language passes, 571 expected compile failures, nine
  expected runtime failures, and 109 smoke cases. All 74 section-marker fixtures
  reassemble byte-identically when comments are stripped.
- 208,896 distinct fresh Peddle input pairs cover the three changed original
  profiles, with all word seeds at count one and edge seeds at every byte count.
  Independent integer results, caller states, typed source assignments and
  source boundary values, logical storage and ordinary RAM agree.
- The same 208,896 pairs are executed again with the stronger comparator: all
  256 hardware-stack bytes and the entire ordered stack bus agree. Only actual
  validated JSR return bytes receive call-identity normalization; every other
  write clears that identity. These are additional executions of the same
  domains, not additional distinct test inputs.
- 7,786,496 unchanged source domains transfer prior oracles only with matching
  image/source/frame/protocol evidence. They are explicitly separate from fresh
  executions. No raw primitive matrix is claimed as freshly rerun this round.
- Two corrupted/missing runtime parameter publications fail source verification
  even while raw result/registers/calls/IO agree. Ten false parameter certificates
  fail independently. An extra PHP/PLP sequence is rejected despite equal raw
  ABI/result, and all eight hardware protocol categories pass.
- Actual-main, overflow, original arithmetic/copy calibration and primary hot
  profiles pass. Focused VICE execution runs the real static leaf for 255
  iterations at seed FFFF, checking its independent result with interrupts on.

The immutable [record](optimization/round179-private-inline-parameters.json),
[comparison](optimization/round179-comparison.md), implementation patch, source
copies and verification drivers live beside the earlier baselines. The record
checks actual executable/generator/source hashes; copied legacy proof prose
with old round names is explicitly identified there. Native binaries are exact
verified reuse, with no new native engine build claimed. Host compiler wall
times are retained with their dispersion and are indicative local timings.

Compiler SHA256:
`5210996e7b33cab20be9795f9a983de4693271bf066f46fd88152f27d9d62bc0`.

Next: use the actual branch/nested PC profiles to remove redundant private
callee entry loads when every real caller proves the incoming byte and the
changed NZ flags are dead. Keep the stores and parameter allocations for that
separate pass. Do not infer AX arguments from calling convention names: the
nested caller ends with TXA and A is zero, not the argument's low byte.
