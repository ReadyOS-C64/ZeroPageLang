# Local register folds and boolean returns

R66 simplifies generated high-byte transfers between a PHA and PLA.
An identity TXA/TAX pair can disappear. AND with zero and OR with 255
can become a single LDX immediate. The PHA and PLA still write and read
the same stack byte, leave the same pending byte and restore A and N/Z.
The resulting X is exact in either decimal setting. Literal identity
operations on X can also disappear when present.

The second fold recognizes a complete short-circuit return sequence.
Each CMP originally branches over a carry set and an absolute jump on
the true path. The replacement branches directly to the false return
and shares a single SEC just before RTS. The original comparisons,
data reads, literal results, labels and return remain. The literal
load supplies N/Z, the shared SEC restores carry, and the remaining
CPU state is preserved. All new relative displacements must fit a
conservative original-width bound. Control references into internal
labels pin the original sequence.

The shared layout check validates monotonic resident layout, unique
symbols, represented operands, physical image visibility and typed
address observations. It rejects opaque assembly, invalid operands,
address observers, layout-dependent directives and stack inspection
hooks. The selected window supplies its own entry and exit proof.
Unrelated trailing labels in the core do not need to be proved
unreachable. The module, loader, placement and explicit ABI guards
remain in effect.

| Same-source workload | PRG bytes R65 → R66 | Peddle cycles R65 → R66 |
| --- | ---: | ---: |
| Tic Tac Toe core default | 4,058 → 4,050 | 535,769 → 533,380 |
| Tic Tac Toe core scalars | 3,743 → 3,735 | 520,357 → 519,593 |
| Tic Tac Toe core scratch | 4,069 → 4,061 | 534,719 → 532,203 |
| Local fold regression | 237 → 223 | 371 → 346 |

The remapped VICE probe shrinks from 417 to 403 bytes and passes
11 steps covering high-byte masking, low and high OR, and all
three boolean paths. All three matched standalone calibration images
are byte-identical, including odd multiplication at 500 bytes and
229,774 cycles.

The private reassembly of the frozen R65 corpus identifies 38 bridge
sites and three boolean functions admitted by the shared layout
check. Its independent Peddle measurement steps test-hook JSR/RTS
and compares returned CPU state, stack and external RAM. A direct
matrix covers 29,360,128 instruction-packet pairs, half with decimal
mode set. See [counterfactual and native proof](../build/r66-broad-profile-agent/README.md).

Two earlier optimizer tests compare whole final assembly. Their
shared test harness now applies this last pass after its independent
earlier-phase comparisons. The compiler rebuild after this test-only
change has a new Debug hash, so the host suite is replayed on it and
the focused VICE input is recompiled byte for byte.

The two compiler builds produce identical host logs and identical
PRGs, assembly, labels and zero-page maps for all 294 passing host
inputs. The final build passes 899 unit and harness tests and 847
host cases. Of 300 corpus builds, 14 shrink and run faster, saving
114 bytes and 5,883 cycles across their measured runs. The 286 other
PRGs are identical. All 300 label sequences and physical zero-page
layouts match, along with 103 saved module and placement binaries.
See [corpus results](optimization/round66-comparison.md) and
[VICE results](optimization/round66-vice-verification.json).
