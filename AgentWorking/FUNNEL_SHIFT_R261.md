# R261 work in progress: word funnel-shift selection

Status: **measured unaccepted prototype, no compiler change installed**. Accepted R260 remains `67c787358c010e70456feffdbd937be9f9801205156b5293d7f84f6199c98118`. All production source files were restored exactly after a temporary diagnostic. This work moves from renderer-specific wins to actual arithmetic in the35058B spreadsheet application. No new syntax, flags, source narrowing, git mutation or subagents.

The actual `math.divide` and `math.mean` implementations repeatedly evaluate `(word << 1) | (other >> 15)`. The emitted packet uses35instructions/56bytes, including seven LSRs and nested hardware pushes. A carry-chain selection preserves the full word result and every outgoing A/X/Y/P/SP bit, existing math/shift scratch values and their ordinary write order, and every final hardware-page byte. It restores the old carry from bit6 of the other high byte with two final ASLs, then restores result A/N/Z. This matters even when the following source statement would kill carry; no new flag mask is used.

The probe replaces each of two real56B packets with41instruction bytes (including a3B jump over15Bfill). Every original label, function/parameter/local frame, real call PC/target, mapped address and every byte outside the two packets stays exact. Current loaded size remains35058B and working/arena/ZP allocation unchanged. No PRG-size reduction is claimed. Compact emission could remove the fill and skip jump only after the appropriate relocation/observation proof; that is not measured or accepted here.

## Current measured function results

| Actual original application function | Pairs | Before cycles | After cycles | Reduction |
| --- | ---: | ---: | ---: | ---: |
| `math_divide` | 5,943 | 25,308,777 | 22,290,537 | 11.9257% |
| `math_mean` | 1,400 | 6,250,185 | 5,557,961 | 11.0753% |

The fixed-extent selection saves32cycles per executed packet/loop iteration:512per ordinary16-round call. These are targeted complete-function results, **not overall spreadsheet performance**. Both phases execute actual unchanged source functions from the complete application image. No source or CPU substitution is used; parameters are supplied only before a real JSR. Actual ordinary/compiler/volatile-remainder writes, final noncode RAM, raw CPU/flags/SP, source entry/return cuts and full word formal bytes compare. Actual packet pre/post CPU/scratch/all256hardware bytes also compare. Actual PHA/PLA behavior and real JSR/RTS own return bytes are validated; hardware write traces may differ because pushes disappear, but final bytes and peak match. HWpeak stays4B.

7,343pairs pass across numerator values0..65535 sampled every127,11full-word denominators including0/1/2/3/255/256/257/32767/32768/65535, signed high/low edge grids,64status inputs and4SPs. No declaration/parameter width is narrowed. This is not an exhaustive multiword input proof. Perphase231,904actual packet pre/post cuts,17,486source cuts,69,944formal bytes,8,743realJSRs and17,486own return bytes compare.6,589independent host result/remainder oracles validate ordinary binary divide and mean cases within the existing mean algorithm's mathematical domain; all remaining sampled inputs still compare baseline source execution exactly.

Additional D1 controls preserve the old program's actual behavior. Its original `count -= 1` uses decimal SBC: a count initialized to0x10 reaches zero after10iterations, versus16in binary. The first harness incorrectly required16even forD1 and rejected both otherwise-equal images. The original diagnostic/source are retained; the correction explicitly requires the actual10or16iteration count for that mode. Source arithmetic/address ABI remains D-clear; this does not create source BCD semantics.

Two actual opcode faults reject. Replacing the low ROL with ASL loses its input bit. Replacing only the second final carry-restoring ASL with LSR leaves final outerCPU/source cuts/ordinarywrites/data equal but changes an internal packet's C flag; the raw packet comparison alone rejects it. No expected state or trace mask was refreshed.

## Why this is not installed yet

A temporary diagnostic loaded the complete original source through the actual CLI import loader without editing its memory settings. Both candidate intervals report `observesMovableImage=true` and `boundedLeafIndexBytes=null`. The existing complete-image native bounds collector also declines (`139frames`, no complete bounds) for this configured/banked program. Therefore simply removing the `memory.placements` gate would discard genuine unresolved proof obligations. The diagnostic test source/log are retained under `build/opt-after/round261/`; the exact original CLI file was restored and its hash rechecked.

The prototype establishes a useful target payoff and a concrete exact-state recipe; it is not a generic optimization certificate. Next implement the reusable source/native word-funnel recipe with original types and actual ordinary owned operands, scratch separation, complete native entry/control checks, and source/physical/IRQ/code-observer conditions. Extend per-region configured layout/access facts precisely enough to admit this work where valid, keeping unsupported/unknown cases on their old path. Do not copy a Program with placement/assembly removed, infer permission from a marker, hardcode spreadsheet names in production, or pretend unknown native entries do not exist. Existing full source static/stack profiles and both paired benchmark families must remain controls; no new performance claim is made for them here.

No full host, compiler-unit, assembler-section or VICE rerun is claimed for a compiler pass that is not integrated. Peddle supplies this targeted evidence; normal full-app/VICE verification belongs after production settles. Direct competitor reruns stay deferred. Prior R260/R259/original/prior/additive history remains intact and the goal is active.


## R262 follow-up

Exact diagnostics attribute the old native layout failure to checked numeric indexed arithmetic (`$c000-1,x`) followed by numeric low/high byte row tables (`<$0400`). After those analysis fixes, native enclosures cover495named objects/121frames and128source code sections against actual assembler addresses. The earlier generic configured/banked description did not establish the cause. Source observation and arbitrary assembly obligations remain unproved; the funnel recipe remains unaccepted/uninstalled. See NATIVE_LAYOUT_PROOFS_R262.md and the current next plan.
