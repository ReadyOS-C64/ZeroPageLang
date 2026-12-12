# R264: preserve live results while selecting literal capacity checks

The existing stack guard elider requires A/X/C/NZ/V dead after a check. Literal guards can survive because X is live across the following call, even after earlier pointer forwarding has proved both operand bytes. The new selector replaces the actual constant arithmetic and successful comparison path with LDA/LDX/CLV, the original final CMP or CPX, and a JMP to the old success label. It does not remove or weaken a dynamic guard. A known overflowing result also retains its original check/trap.

The consumer matches exact original NMOS instructions, labels and branch forms in a proved private arena. It derives the two-byte carry, result and overflow bit; requires the original input/result within the actual C000-D000 arena; and preserves full A/X/Y/P/SP. D clear is the existing source arithmetic/address ABI; native SED anywhere declines. Source functions/parameters/frame types stay unchanged. Public/module roots, explicit ZP settings, unknown entries/notes/effects, code observers, unsupported layouts and failed private ownership proofs retain their fallbacks.

Every original label and call PC remains fixed. The old overflow label and its JMP-to-trap bytes survive, including any separately valid incoming entry. The old 20/22-byte prefix becomes 10 instruction bytes plus 10/12 fill bytes. This saves cycles, **not loaded size or working RAM**. No new scratch labels or source statement counters are used.

The pass runs after word recurrence and before word funnels. The instruction graph intentionally rejects fill inside a code section. Keep that rule: prove the complete immutable original input with the existing source/control/physical-observation certificate, then validate the exact selected recipe and full output physical enclosures including every literal fill byte. Do not run permission checks on an input with configuration, effects or directives stripped. This ordering preserves R263's normal funnel selection in the division engine.

## Normal CLI results against R263

| Workload | Same-input pairs | Before cycles | After cycles | Reduction | Loaded bytes | Working bytes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Full-word XOR, stack wrapper/static helper | 225 | 2,445,568 | 2,380,102 | 2.676924% | 370 | 20 |
| Byte nested stack calls | 257 | 2,386,913 | 2,313,263 | 3.085575% | 339 | 15 |
| Full-word division, stack parameters/static engine | 5,879 | 42,948,495 | 42,783,883 | 0.383278% | 568 | 23 |

All loaded/working sizes are unchanged. Each reserves 256 software-stack bytes; high water remains 9/8/8 bytes respectively, hardware peaks 10/8/8 and distinct ZP use 6/6/6. The first two guards save six cycles per dynamic execution; the page-crossing division check saves fourteen. Division retains the same original 5,879 inputs/flags/SP contexts as R263. From the original R262 division baseline of45,770,415cycles, current42,783,883 is6.525027%fewer; derive this from endpoints rather than adding round percentages.

The paired static division image is exact R263: 504 loaded /29 working bytes and41,808,699cycles over5,879cases. Its current timing transfers only by exact PRG/ASM/labels/full-map identity. The static and stack variants still use the unchanged common static engine; stack word shifts/bitwise expressions remain unsupported. Original affine and mixed comparison static/stack pairs remain exact and included in the analysis.

## Behavior proof and controls

`scripts/verify_literal_stack_guards.py` freshly compiles actual source with the saved R263 and candidate CLI. All original labels/maps/frames/reservations must agree; every byte outside the exact guard prefix must agree. The independent assembler prototypes also match the selected normal images, but prototype timings are not counted as installed improvements.

Current full-state Peddle proof covers6,361whole-programpairs with independent original protocol/result oracles and384additional isolated instruction-packetpairs. Whole runs execute actual startup, main, callers and real JSR/RTS. Source/guard cuts include full CPU, all owned frames, all ZP, the declared arena and all256hardware-stackbytes. Ordered ordinary/compiler writes and all non-code final RAM agree. Every own return payload is checked against the actual call PC, actual PHA/PLA values are checked, FP/SP restore to the original base, arena canaries/capacity and high-water/HW peaks remain equal. The isolated packet tests vary all supported input status bits with D clear and A/X/Y/SP, including wrapping hardware SP; these supplement whole-source execution and supply no new optimizer admission.

Per phase there are69,888guardcuts,236,522combined source/guardcuts,76,956realJSRs and153,912own-return bytes. Six real opcode faults reject: an X-result literal fault and CLV→NOP overflow-only fault per image. Some preserve final CPU/results/RAM; guard cuts catch them. XOR's overflow fault requires the independent V-set packet control, illustrating why ordinary output cases alone are insufficient.

A separate freshly built current-source Peddle calibration library reruns both changed original profile protocols (482cases per compiler); before metrics exactly equal their saved histories and after totals agree with the full-state proof. Do not count these overlapping cases as additional distinct inputs. All34old profile/paired controls are freshly emitted:32remain byte/ASM/label/map exact, while two changed stack profiles carry fresh metrics.6,588other saved profile timings and2,048prior paired timings/resources transfer explicitly by identity.

The full prior356-input corpus keeps original source/input digests. Nine images/timings improve with no size changes or regressions. Total rounddelta0B/−8,170hostcycles: original321tier0B/−180cycles and additive35tier0B/−7,990cycles. Closed-affine stack137,019→135,177cycles and closed-linear recurrence stack173,442→167,406; seven smaller ABI fixtures also improve. Original321cumulative history is−6,662B/−126,382hostcycles. Keep all prior regressions and tiers; never replace them with the favorable new controls.

All117sourcearchives,103modulePRGs/818sidecars and all three full applications remain exact. No new full application gain is claimed. Prior fullapp native/46-step interactive VICE evidence transfers only by complete identity. The settled new normal-IRQ VICE batch covers six saved/current images,54independent cases and12plan steps across all three changed calling workloads. External harnesses preserve all original code/data except a same-width BASIC SYS launcher and check actual original main/output oracles/restored FP/SP. Peddle supplies timings/peaks, not VICE wallclock.

Other checks:1,682checked root+15checked runner units;11targetedDebug tests, including three substantive new tests; full host241languagepass/571compile-fail/9runtime-fail/109smoke;74assembler/sectionchecks. No host build-mode speed claim. Five alternating host compile medians remain noisy and separate in `build/opt-after/round264/compile-time.json`.

## Next priorities

Repeated stack overhead remains worth attacking, but this literal check is now shipped. Broaden to original caller/frame bridge work only after quantifying payoff and inspecting existing specializations. Reuse current full-width static/stack inputs and baseline histories.

Loaded size has not improved in these rounds. The unused normal glyph body201B and Tic fill357/406B are concrete next application targets. Establish complete retained roots, public/module interfaces, source/native code observations and relocation behavior before removing bytes. Changed call PCs require real per-image own-return validation and explicit attribution of each changed hardware-stack byte to its corresponding actual call event; no blanket stack or flag masks. Broader recurrence and safe complete-application coverage stay priorities. Full Spreadsheet still needs original pointer/int carrier, computed-pointer and opaque-effect proof; native enclosure precision alone is not permission.
