# Round199: refreshed pinned compiler comparison and next inlining target

The installed R198 compiler remains unchanged. Fresh matched kernel runs show
that Oscar64 remains the main cycle target. ZeroPage static uses2.14–2.98 times
its cycles on these three kernels. ZeroPage static is smaller and faster than
default Prog8 for leaf/nested work; Prog8 wins branch timing. These are three
controlled workloads, not an overall compiler ranking or an equal-ZP-budget test.

| Profile | Branch PRG / cycles | Leaf PRG / cycles | Nested PRG / cycles |
|---|---:|---:|---:|
| ZeroPage static | 310 B / 1,338,769 | 230 B / 955,525 | 293 B / 1,930,261 |
| ZeroPage stack | 342 B / 1,551,624 | 277 B / 1,465,215 | 389 B / 3,113,551 |
| Oscar64 size | 208 B / 448,967 | 191 B / 342,606 | 235 B / 901,144 |
| Oscar64 speed | 208 B / 448,967 | 191 B / 342,606 | 235 B / 901,144 |
| Prog8 default | 365 B / 1,063,678 | 379 B / 1,540,127 | 459 B / 2,897,247 |
| Prog8 no_sysinit | 292 B / 1,063,678 | 306 B / 1,540,127 | 386 B / 2,897,247 |

Oscar64 size/speed emit byte-identical PRGs for all three kernels; retain both
requested modes without interpreting them as independent algorithmic wins.
Prog8 no_sysinit saves73 PRG bytes per kernel; its timed benchmark cycles match
default Prog8. PRG bytes include launch/data code, while timed cycles cover the
matched benchmark entry only. Real startup/teardown are measured separately;
Prog8's documented ROM setup/cleanup calls outside the kernel use inert return
stubs. These are CPU-emulated cycles, not real-device/VICE wall time.

All eighteen images freshly execute4,242 protocol calls:257 branch cases and225
leaf/nested cases per profile. Leaf/nested use16 word-seed edges crossed with14
count edges plus a canonical example. Branch uses16 seed/sample values with
rotating count edges plus a canonical case, not a full Cartesian product.
Independent integer recurrence oracles, poisoned working RAM, required input
reads, actual output writes, canaries, caller-stack bytes and SP balance pass.
The six current ZeroPage images match R198 exactly; original/prior baselines
remain separate from competitor results. Both parameter conventions remain.

Memory policy materially differs. Timed and complete-lifecycle ZP byte sets
must not be confused. For nested work:

| Profile | Timed ZP / lifecycle ZP | Lifecycle hardware peak | Software written / reserved |
|---|---:|---:|---:|
| ZeroPage static | 2 / 2 B | 6 B | not declared by this protocol |
| ZeroPage stack | 4 / 6 B | 8 B | 17 / 256 B |
| Oscar64 | 7 / 14 B | 4 B | not declared by this protocol |
| Prog8 | 10 / 14 B | 8 B | not declared by this protocol |

ZeroPage resident working data is26/19/25B for static branch/leaf/nested and
24/19/19B for stack variants, already inside their loaded images. Stack written
high-water is3/4/17B inside each256B reservation. Oscar64 linker BSS/stack/ZP
ranges and Prog8 BSS/scratch metadata are retained in the record; their schemas
are not a comparable single total-RAM number. Traced ZP use is not a declared
reservation. A lower hardware peak does not release the hardware page.

The largest concrete next candidate is late single-call inlining of closed
internal control flow. The early inliner cannot fit the still-large nested
helper into the caller's short-branch budget. Repeating it at that checkpoint
produces only the existing first inline. Later optimization shrinks the helper
but introduces an internal zero-high shift branch, which the current
straight-line-only matcher rejects. Oscar64's inspected listing has no helper
call in its hot nested loop and carries4*i and salt by recurrence.

A separate unshipped probe admits closed internal labels/branches when the
branching body has no hardware operations. It retains unique entry checks,
existing short-branch budgets, exact body operations and all static frames.
The actual225 nested cases pass integer results, input/output/canary checks,
real startup/teardown and caller-stack/SP balance. Its result is:

| Nested static | Installed | Diagnostic prototype |
|---|---:|---:|
| PRG bytes | 293 | 289 |
| Aggregate cycles | 1,930,261 | 1,801,813 |
| Lifecycle hardware peak | 6 B | 4 B |

Every sample saves exactly12 cycles per loop iteration:128,448 total,6.654%.
Static-frame declarations remain byte-identical. This is a diagnostic result/
timing grid. It does not prove full logical source-word/ABI boundaries or freed
hardware-cell lifetimes and is not installed or counted as an optimizer gain.
[The next implementation/proof requirements](BRANCHING_INLINE_DESIGN_R199.md)
make that work concrete. No production pass, compiler binary, source benchmark
policy, ABI or reservation changed in R199.

Pins: Oscar64 1.32.273 at443e3232275d43e02928c5f39681ccf4186afeb8, executable
a5239904…; Prog8 12.3.5 JAR aee4b749…; assembler1.60.3243; existing pinned Peddle
calibration library. ZeroPage is the actual169e24fc… frozen R198 executable,
not either older ZeroPage entry in the sibling tool manifest. Exact full hashes,
commands, source snapshots, all case metrics, linker data and prototype inputs
are in [the record](optimization/round199-compiler-comparison.json). No VICE or
broad compiler rerun is claimed for this research-only increment; R198's verified
production compiler remains the same.
