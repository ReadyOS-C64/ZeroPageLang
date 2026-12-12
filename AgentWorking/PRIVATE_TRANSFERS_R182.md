# R182: caller-proved private register transfers

R182 replaces a private static load with TAX, TAY, TXA or TYA only when its
source register holds that exact byte at every actual call and along every
internal predecessor path. This builds on the Oscar64 call-graph facts and
Prog8 register-availability techniques researched for R180. The transfer defines
the same destination and N/Z as the load, including when flags are live; C/V,
other registers, SP, stores, allocations, labels and actual stack events remain.
There is no X↔Y transfer instruction, new calling convention or compiler flag.

The existing default-entry static branch improves from **262 to 256 PRG bytes**
and **1,395,435 to 1,371,235 protocol cycles** (1.734% fewer). Three absolute
high-byte loads become TXA; exactly one executes per helper call. The 257-case
protocol makes 12,100 calls, so savings are exactly 24,200 cycles. Separate
instruction traces at counts 0/1/255 reproduce each output and saved cycle total,
with no branch-page contribution. The other thirteen original profiles and all
six supplementary public static/stack sources are unchanged. Working RAM,
software reservations, hardware/software peaks and timed/total ZP footprints
agree for every paired profile. Both calling conventions remain in the analysis.

The 344-program corpus has three improved programs: **11 fewer bytes and eight
fewer measured cycles**, with no size or cycle regression. Eight loads are
replaced after proving nineteen caller edges. Arrays saves four bytes/four
cycles, enum arrays two bytes/four cycles, and switch payload captures five
bytes with equal timing. Actual opcode decoding after byte-identical independent
reassembly of both phases finds three absolute and five immediate loads in the
corpus; immediate→transfer saves one byte with equal two-cycle timing. The
benchmark's three absolute loads separately save six bytes. There is no data or
padding contribution, branch-page effect or indexed-page effect in these cases.
Across the common 321-program R137 pre-optimization corpus, cumulative savings
are 5,209 bytes and 69,266 measured cycles. All 103 module/placement control PRGs
and 818 module/disk sidecars agree. No competitor was rebuilt or ranked.

Source/caller/root guards remain those of R181: closed all-static programs,
ordinary owned bytes below $A000, no inline assembly or actual alternate entry,
and no public/module/placement/explicit ABI root. Image and physical stack
observers prevent relocation. All predecessors must preserve the source byte;
register changes, aliases, unknown effects, calls and backedges reject a proof.
A retained local reload cannot manufacture an incoming caller fact.

The independent edit verifier accepts only one old load→one legal transfer,
with equal raw line counts and every other line retained. It checks the loaded
destination, actual source byte, all callers and forward CFG value meets against
the original assembly. Pointwise transfer equivalence then justifies simultaneous
replacements: before the first hypothetical divergent edit, old and new states
are equal and the certified load/transfer produces the same state. This avoids
assuming that another replaced definition disappeared. No dead-NZ exemption is
used for transfers. The structural/source protocols normalize only certified
sites; all assignments, frame geometry, calls and controls remain strict.

Verification:

- Nine new unit tests; all 1,274 Zig tests and 14 report tests pass.
- Real NMOS Peddle compares all 256 byte values × all 256 incoming status seeds
  for each of four transfers against both absolute and immediate loads:
  **524,288 instruction pairs**. It varies other registers and SP and checks
  exact A/X/Y/P/SP, explicit N/Z definitions, PC increments and 4→2 / 2→2 cycles.
- **69,632 distinct fresh source pairs** cover every word seed at count one and
  edge seeds at every byte count for the changed default-entry branch. The same
  pairs execute again under the stronger engine, checking all 256 hardware-stack
  bytes and the entire ordered stack bus. Only validated actual JSR return-byte
  identities are normalized; non-JSR writes clear identity. These repeated
  executions and instruction-domain pairs are separate counts.
- **7,925,760 unchanged domains** transfer prior oracles only after complete
  phase-specific source/frame/control/call protocols and image/source/planner
  identities match the saved after phase. The stale report filename encountered
  during verifier adaptation was corrected; the whole suite then reran.
- Twenty-three false transfer certificates, six stale source protocols and an
  extra PHP/PLP are rejected; eight hardware protocol categories pass.
- Full host: 229 language passes, 571 compile failures, nine runtime failures
  and 109 smoke cases. All 74 section-marker round trips, actual-main, overflow,
  original calibration and twelve primary hot profiles pass. Focused VICE runs
  the actual default-entry branch source at seed FFFF, sample159 and255 calls,
  checking the independent recurrence result with normal interrupts enabled.

Alternating local Debug compiler subprocess medians increase130.3→134.7ms for
static branch (+3.36%),118.0→120.5ms for leaf (+2.10%) and151.0→154.2ms for nested
(+2.10%). Larger/stack controls range−0.40% to+1.07%. Raw dispersion and concurrent
host load are recorded; these local host costs are separate from target cycles.

The [immutable record](optimization/round182-private-transfers.json),
[comparison](optimization/round182-comparison.md), implementation patch, twenty
complete source copies and verification drivers preserve prior-round and
pre-optimization baselines. Only named proof paths contribute claimed checks;
inherited unused utilities are retained for lineage. Existing native engines
are reused with identical source/binary hashes. Main thread only continues;
independent verifier processes use unique temporary module paths.

Compiler SHA256:
`60c46f1f15bcd52586ee3ff5f992367aa6ceace8afd877106e2ee35e4adb922c`.

Next target is the original **stack branch** helper's second sample read:
`LDY #2; LDA (zeropage_stack_fp),Y; CMP #$A0`. The first sample load already put
that byte in A; CMP and the branch preserve A. Existing stack-pointer proof knows
the second read's address. Retain Y setup (it is live on return) and test deleting
only the redundant load. Expected opportunity, not landed: two bytes and five
cycles per second comparison, or45,105 cycles in the existing branch protocol.
This needs local dominating-load/alias/CFG and actual arena-address proofs,
not an incoming-register promise for stack entries.
