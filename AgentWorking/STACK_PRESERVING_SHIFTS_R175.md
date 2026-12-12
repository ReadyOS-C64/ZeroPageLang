# R175: faster widened shifts with physical stack preservation

R175 extends the R174 zero-high-byte shift optimization to the actual
`ASL/PHA/TXA/ROL/TAX/PLA` packet emitted by exported static functions. It retains
PHA and PLA and replaces only the three middle instructions with BCC/INX/a
new label. The packet remains six bytes. Every original address, stack write,
stack read, value and SP transition remains. PLA restores N/Z, so only C needs
the existing all-path dead-output proof. X must have a local reaching zero
definition; unknown calls, interior entries and source observations decline.
Separate scratch counters preserve all R174 Y-packet names and behavior.

The two new first-class source examples in `examples/benchmarks/calls/` compare
static parameters and a private stack-parameter bridge to the same exported
static arithmetic helper, returning `2 * byte + 1`. Direct stack shifts and
exported stack helpers remain unsupported. The bridge is an ordinary supported
stack-to-static call, not a claim that the arithmetic itself uses stack slots.
Both frozen compilers compile the same new sources.

| Scope | PRG bytes, before → after | Mean cycles, before → after | Improvement | Working RAM | Extra HW stack | Live software allocation |
| --- | --- | --- | --- | --- | --- | --- |
| Public static helper | 124 → 124 | 52 → 49.5 | 4.81% | 9B | 1B | 0B |
| Public entry through stack bridge | 319 → 319 | 293 → 290.5 | 0.85% | 12B | 5B | 3B |
| Same bridge, caller prefix 253 | 319 → 319 | 299 → 296.5 | 0.84% | 12B | 5B | 256B including caller |

Cycles average 65,536 input/register-context cases per public-entry row, under
the D-clear source ABI. Each invocation saves two or three cycles. Whole-main
rows separately include real initialization, calls and output writes; their
hardware peaks are 5B/9B. The stack example reserves 256B regardless of its live
3B allocation (one parameter byte and two saved-FP bytes). All these footprints
remain unchanged. Raw primitive tests additionally cover D-set status, all AX,
four Y values and branch-page relocation.

The original fourteen benchmark profiles are unchanged from R174, including
nested static 316B/2,208,565 cycles and stack 410B/3,413,488 cycles. Seven of
344 historical corpus examples save 91 cycles total, with zero byte changes
and no regressions. The original 321-image R137–175 corpus is cumulatively
4,718 PRG bytes smaller and 64,233 cycles faster. These totals aggregate
individual fixture runs; they are not a single application's speedup.
All 103 module/placement PRGs and 818 module/disk artifacts remain identical.

Verification passes 1,210 Zig tests, 14 report tests, the full host suite
(229 language pass, 571 compile-fail, 9 runtime-fail and 109 smoke cases),
74 section fixtures and a focused two-step VICE run of the public stack example.
There are 41,943,040 fresh primitive pairs and 532,480 fresh source pairs:
42,475,520 fresh pairs total. Another 6,397,952 historical source domains and
41,943,040 unchanged Y-primitive domains transfer SHA-checked old evidence
under exact identity. They are explicitly not counted as fresh executions.
Additional main/boundary/timing probes are separately recorded.

The stronger public comparator compares all 256 hardware-stack bytes and the
entire ordered stack bus trace physically. It adds no inactive-stack mask.
Stack-to-static saved-FP ownership requires exact canonical push/pop sequences,
independent typed AST policy and actual JSR PCs. Missing ownership descriptors
are rejected. Prefix 253 fits exactly; prefix 254 traps before the arithmetic
helper. These boundary probes compare all 64KiB except the three changed opcode
bytes. Independent Python X/CFG/exact-edit auditing and deliberately corrupted
assignments, arithmetic, flags, stack operations and bridge descriptors all pass.

Frame planning is unchanged. An actual AST inventory executes once per source;
explicit equivalence records prove the after inventory from equal planner
sources and common inputs. There is no fabricated second generator execution.
Sample software allocation peaks at completed call boundaries: reading a
two-byte pointer between its individual stores can produce a transient value
which is not an allocated frame.

Host Debug compilation medians vary between −0.78% and +1.31% in the retained
alternating local samples; this is noise-scale indicative evidence, not a
host-compiler speed claim. Target gains above come from instruction execution.

Frozen compiler SHA: `fa74e60d508b46db6c83152b63afc46e2b5999adc5114aa5a481cda020690196`.
The source patch, full measurement record, before/after corpus, verifier sources
and proofs are in [the immutable record](optimization/round175-stack-preserving-shifts.json).
The record generator replays byte-identically. No external competitor was rebuilt.

Next: the public helper still emits `STX zeropage_shift_value+1` immediately
followed by `LDX` of that exact owned scratch byte. Prove ordinary RAM/nonvolatile
ownership and dead N/Z, retain the store, and remove only the redundant read.
Then evaluate bounded low-byte shifts and separately proved scratch-allocation
reclamation. Do not delete physical stack writes behind a broader memory mask.
