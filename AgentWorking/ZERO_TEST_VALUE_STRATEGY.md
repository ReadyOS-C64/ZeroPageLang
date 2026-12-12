# Compact zero-test boolean values

Private implementation/review checkpoint, not yet integrated or accepted as
R38. R37's bounded domain repair is separate. Main owns
build/zero-test-implementation; independent review is
build/zero-test-qa-agent/REVIEW.md. No parser syntax, source configuration,
public module/DLL ABI, memory placement or local allocation changes.

The current compiler materializes some zero/nonzero results using CMP #0,
conditional branch, JMP, LDA #1, JMP and LDA #0. The matched region is 14 bytes.
For every input byte, CMP #1 places nonzero in carry. A normal result uses
LDA #0 / accumulator ROL / SEC (six bytes including CMP). An inverse result
uses LDA #0 / BCS old_false, with LDA #1 / SEC on the zero fallthrough (nine
bytes including CMP). All original labels stay in their original order. Both
restore CMP #0's final C=1 and exact A/N/Z; X/Y/V/I/D/SP and physical RAM are
unchanged. No canonical bool input or D-clear premise is needed.

The smaller eight-byte inverse ROL/EOR/SEC alternative was measured and rejected:
it is slower for nonzero inputs when carry stays live. Its native and targeted
logs remain as v1 history, excluded from accepted v2 reuse. The revised inverse
is seven cycles for nonzero and ten for zero, before page penalties, versus
nine/ten originally. Existing CFG cleanup can independently delete a dead SEC.

The exact-shape matcher requires casefold-unique internal definitions and no
outside target/address uses, paired CODE/DATA scopes, no crossing or DATA match,
and a conservative known-control graph. Numeric/offset/indirect/unresolved
control, raw-data targets, BRK/RTI, unknown CODE and retained source ASM decline.
The caller also excludes modules, loaders and fixed placements. Numeric KERNAL
calls conservatively decline; no ROM target allowlist is introduced. The phase
is after existing boolean folding and before the first CFG cleanup.

Independent QA found and reproduced an uppercase-JMP interior-entry bug in the
initial case-sensitive guard; corrected symbol counts and the full known-control
guard close it. The counterexample is excluded control evidence, not a successful
optimization comparison. Region/control integrity and ordinary compiled call
discipline remain premises, as in the existing branch-A pass.

Actual assembled graph proof: 65,536 Peddle pairs / 32,768 D-set pairs, covering
all 256 A values and all 64 physical flag combinations in both value polarities,
with carry live or killed by actual CFG. Exact AXYP/SP and all 64 KB RAM match
without masks, with both code images loaded identically. QA separately checks
65,536 symbolic cases; do not add them to CPU counts. The final guard preserves
the four canonical graph ASM/PRG files exactly, so it reuses existing native
proof with no new native executions. Native timing excludes the final top RTS.

Private actual core measurements before the final guard, whose canonical output
identity must be replayed before integration:

| Core source policy | PRG before → candidate | Cycles before → candidate |
| --- | ---: | ---: |
| Default | 4,332 → 4,304 | 552,730 → 551,620 |
| Scalars | 4,017 → 3,989 | 537,247 → 536,273 |
| Scratch | 4,343 → 4,315 | 551,662 → 550,273 |

Each core has five inverse shapes: 25 bytes saved plus three dead SEC bytes
removed by CFG. Six actual source profiles repeat all source assertions and
show 1,356 structural cycles saved in every policy. Layout adds 246 cycles in
default (boardFull BCC), adds 382 in scalar (380 indexed table page crossings
plus two BNE crossings), and removes 33 in scratch. These private profile
records use phase value 38 as a candidate label; they are not an accepted round
or full-corpus result. Final source/build/three-core identity and wider same-input
measurements are required before integration. No fresh VICE claim.

Reference lesson: Prog8's pinned optimize-branch rule removes conditional/JMP
detours; Oscar64's physical register/carry value tracking makes flag ownership
explicit. The primary cached sources/revisions were already read and pinned in
NEXT_HOT_OPTIMIZATION_STRATEGY.md. This is a new NMOS-specific derivation with
full endpoint proof, not a claim that either reference emits this exact sequence.
