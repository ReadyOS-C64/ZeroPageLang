# R260: reuse invariant address components between pointer stores

The new native consumer removes a repeated offset-high X load, an already-equal low-pointer publication and a repeated Y=0 load from the second of two adjacent source pointer stores. All original low/high address ALU operations, CLC/ADC instructions, source writes, full declared parameters and real calls remain. Savings are9cycles/pixel,729cycles/board. This extends the application loop/address work using shared full source/native/alias proofs, rather than changing arithmetic or narrowing source domains.

## Measured applications

| Workload | Original before → after cycles | Idiomatic before → after cycles | Pairs per app |
| --- | ---: | ---: | ---: |
| Renderer | 94,984,088 → 91,624,856 | 95,979,416 → 92,620,184 | 4,608 |
| Startup | 928,416 → 905,088 | 927,968 → 904,640 | 32 |
| Keyboard scenarios | 22,778,469 → 22,225,158 | 22,766,743 → 22,213,432 | 272 |
| Helper kernels | 56,341,651 → 56,341,651 | 56,435,554 → 56,435,554 | 741,347 |

Renderer reductions3.536626%/3.499950%; startup2.512667%/2.513880%; keyboard2.429097%/2.430348%. No sampled regression.14static instruction bytes become14tailfill; loaded7518/7677B, working262/250B, softwarearena0, zero-page claims and HWpeaks6/10/16/2 stay. Fill343→357/392→406. **No loaded-size or RAM saving.** All mapped spans/storage/policies/source call PCs and targets match; only private branches/RTS within the edited interval relocate by0..14.

The old actual renderer executes373,248extra P-low stores/app; startup2,592 and keyboard61,479. Every such old write is proved at its real opcode/PC/address and must write the value already present in actual memory before it is excluded from the comparable journal. These are redundant compiler-carrier writes, not a claim that all pointer or source writes disappear. All other actual ordered writes and finalRAM compare. No fake CPU state, memory shadow feeding reads or expected-trace refresh.

## Native certificate and integration

`pointer_store_reuse.zig` consumes R255's complete original counted-loop/source/native/call/indirect-store certificate **before** redirecting its real source JSR to the existing compiler-owned recurrence entry. An all-predecessor native backward query requires a retained LDX/STX definition of the exact offset-high byte on every incoming path, with no call, mode/SP/X clobber, alias write, unproved cycle or foreign entry. The full caller frame has protected source/immediate origins. Both actual address packets must be consecutive, canonical and individually coupled to original source stores. A separately rebuilt R259 full literal-pointer certificate and the whole-source index enclosure exclude wrap into the exclusively owned compiler page-zero carrier. Unknown pointers/ownership/configuration/public/physical observers decline.

The first store preserves X and Y, the offset word and P-low. The second identical low computation remains to generate exact carry, including additional native decimal controls. Removed LDX N/Z is killed by the following LDA; removed LDY N/Z by the following value LDA. Every other register/flag/stack/address operation stays. Source arithmetic/address ABI remains D-clear; supplemental decimal cases do not establish source BCD semantics. Existing ordinary source and native ABI widths stay unchanged.

A conservative isolated size graph lacks the outer P equate and counts its store as3bytes; actual canonical owned page-zero STA is2bytes. The implementation tracks8conservative vs7actual bytes/pair explicitly, validates branches and pads actual14bytes. The initial mismatch16vs14 correctly declined emission until this distinction was implemented; it was not bypassed with guessed padding. Any later real JSR blocks reuse, preserving actual call PCs and hardware return payloads. The original R255 helper body, full interfaces and53Bentry remain.

## Verification and provenance

1667ReleaseSafe root units plus15runner units,7targeted Debug tests (4substantive), Python14/4/4reporting/protocol tests, fullhost241/571/9/109/350exactmetrics and74assemblersections pass. New tests retain complete application AST/calls/ALU/store widths, verify renamed functions/locals, exact actual-vs-conservative byte extents, and reject changed registers/operands/modes/hints/labels/notes/latercalls, incomplete literal/store certificates, wrapping bounds and configured ABI/ZP settings. No unsupported syntax is accepted. A test initially used unsupported `.allocation=.none`; corrected to exercising actual configured Program fallbacks as the existing tests do. Its known-failing obsolete full run was stopped, retained, and superseded by the complete final-source suite. No failure is counted green.

1,492,518whole-source pairs compare rawAXYP/SP/full typed params/actual source and inline cuts/ordered writes/IO/finalRAM/realJSR/RTS ownpayloads/HW. Both phases already include accepted R259. Counts perphase7,104,448cuts/21,219,456formalbytes/2,683,620realJSRs/5,367,240ownreturnbytes.163,840additional actual full drawCell pairs save81cycles each; HWpeak4 and rawhardwarebytes stay. These cover256cell values,64status states,4SPs plus full byte index/selection/D controls. Focused perphase6,881,280cuts/20,971,520formalbytes/1,966,080JSRs/3,932,160ownreturnbytes. Only the unrelated Board-argument oracle is absent for this function; all actual4000page writes/finalbytes compare. No new flag or source-state masks.

Three actual opcode faults reject: retained wrong ADC high operand, return-Z-only CMP mutation with equal outerCPU/writes/finalRAM, and an old dropped publication's ADC producer changed so its real write is no longer redundant. Independent reassembly binds entire normal CLI images. One settled full-app normalIRQ/KERNAL/interactive VICEbatch passes46steps. Native/VICE evidence explicitly transfers by complete fresh image equality after final test-only source changes; initial and final source-bound compiler builds are retained. No unchanged target rerun is claimed.

356fixed inputs: only2fullapps change, sizes all fixed;354PRGs and350host timings exact. Original321history stays−6662B/−124761hostcycles; additive35separate zero round delta.117archives/103modulePRGs/818sidecars exact. All34static/stack controls freshly emitted/exactR259;7070profile/2048paired accepted timings/resources transfer by full image identity, zero fresh unchanged timing claim. Prior regressions and all baseline tiers retained; target scenario cycles are not added to the host-inventory sum.

| Paired benchmark | Static PRG/cycles | Stack PRG/cycles | Stack written high-water | HWpeak static/stack |
| --- | ---: | ---: | ---: | ---: |
| Affine sum | 1049B /685056 | 1023B /702112 | 7B | 4B /4B |
| Mixed comparison | 637B /254294 | 669B /268504 | 4B | 4B /4B |

Both stack examples reserve256B; static reserves no software arena. Timed/startup distinct ZP use remains2Bstatic/6Bstack. These are accepted R253 measurements, explicitly transferred through unchanged R260 images, not fresh runs or R260 gains. All original30profiles also remain controls, including R253's actual nested-stack gain.

Host compile costs are separate in `compile-time.json`: five alternating CLI+64tass calls, each exact image. Current medians1.484132→1.492563s original,1.793881→1.798572s idiomatic,0.210693→0.198768s pure-switch. These locally noisy samples overlap other verification and do not demonstrate a host speedup; full-app differences are under1%. R259's earlier ~88–92ms added host cost stays historical, not erased by this round.

Frozen source patch, per-input before/after histories, current/prior/original controls, native/focused proofs and installation audit are under `AgentWorking/optimization/round260-*` and `build/opt-after/round260/`. Goal active, main thread only; no git mutation or direct competitor rerun.
