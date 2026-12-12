# R192: low physical reads with complete logical word parameters

The compiler can remove a private inlined word parameter's stores and allocation
when only its low byte is physically read and that byte equals a stable caller
byte. Its complete declared A/X value remains a logical source snapshot. The
formal high byte may differ from the caller high byte; it is never inferred from
the caller type or discarded because memory reads are absent. Full-word aliases
retain their stronger equality proof. No source syntax or ABI changes.

| Identical source, R191→R192 | PRG bytes | Protocol cycles | Working RAM |
| --- | ---: | ---: | ---: |
| Original primary static nested | 304→296 | 2,058,709→1,973,077 | 27→25 B |
| New matched masked/static | 309→301 | 1,853,385→1,767,625 | 28→26 B |
| New matched masked/stack | 336→336 | 2,010,215→2,010,215 | 24→24 B |

Primary nested improves 4.159% cycles; the new static profile improves 4.627%.
Each saves six code bytes and two allocated data bytes, exactly eight cycles per
executed call, with no net page effect. New profile rows use immutable R191/R192
binaries on identical sources and stay separate from older-source totals. Both
new examples share the graph and computation; workload_step changes its calling
convention, with a source-owned stack arena in the stack example. Their tagged
caller word retains the seed high byte; the masked argument has high zero.

The other 13 original primary/default/expression profiles, six public sources
and four retained parameter profiles are identical. Default-entry nested already
had no physical salt reads/stores and remains 293 B / 2,392,237 cycles / RAM 23.
The entire 345-program corpus is byte-identical. Common 321 exact-input R137–R192
corpus totals remain -5,538 B / -72,607 cycles. No corpus gain or new competitor
ranking is claimed. Both calling conventions remain measured; the R185 pinned
Oscar64/Prog8 comparison stays historical.

## Proof and verification

The new internal byte-alias marker explicitly certifies read_mask=1. Every
formal memory reference is globally audited; any high read, address escape,
unknown alias or mutation declines. The caller and formal must be typed, unique,
canonical, disjoint ordinary-RAM words. All-static/private/source ownership,
public/configured/module/DLL/placement and image/hardware-observer guards remain.
The complete caller word stays stable through later arguments and inline reads.

A literal-high LDX followed by the caller-low LDA proves low equality. Another
accepted producer is the complete retained LDX/LDA/PHA/TXA/AND-immediate/TAX/PLA
word-mask packet. Every instruction, hardware operation, raw flag producer and
formal A/X source event stays. No high value is reconstructed from caller memory.
Independent certificates bind actual old/new read addresses and the full
publication; existing full-word aliases retain mask three and both-phase proof.

- 1,340 Zig tests plus 14 report tests pass. Five new unit tests cover distinct
literal highs, retained mask packets, high-read rejection, incomplete producers,
mutations, privacy and allocation boundaries. Full host: 230 language passes,
571 compile failures, nine runtime failures and 109 smoke cases; 74 sections pass.
- 69,632 fresh original nested pairs plus 139,264 fresh new masked static/stack
pairs cover every word seed at count one and 16 edge seeds at every byte count
in four raw hardware-SP contexts. Each repeats in the unchanged strong engine.
Checks retain integer result oracles, raw A/X/Y/P/SP, actual calls/returns, typed
source snapshots and ordered reads, ordinary RAM, all 256 hardware bytes and
ordered stack-bus events. These use the existing D-clear source arithmetic ABI.
The new stack image is freshly executed despite equality because its new source
has no earlier oracle to transfer. Repeats are not new distinct input domains.
- Exact image/source/protocol transfers cover 6,328,320 unchanged private,
1,597,440 public and 278,528 retained parameter pairs. These are not fresh runs.
Retained aliases and saved-FP bridge points still receive actual binding checks.
- 44 false byte premises reject across literal-high and retained-mask profiles.
Twenty corrupted runtime protocols reject in unchanged core/strong engines:
missing old/new reads, wrong shadow byte/cell and a corrupted complete high-byte
snapshot. The last failure matters even though that high byte has no physical
read. Two later-caller-publication controls pass. Another 27 retained-stack/
protocol/bridge negatives reject with four positives; six stale protocols reject;
an extra PHP/PLP trace rejects and eight hardware identity categories pass.
- 54 paired primary/default/retained/masked traces plus 36 separate layout traces
check FFFF and zero/one/255 counts. Actual deleted STA/STX opcodes, addresses and
widths come from byte-identical annotation assembly. Every retained opcode count,
including PHA/PLA, agrees. The masked FFFF traces explicitly observe caller high
255 versus complete formal high zero; their publication and hardware mask
packet remain. Every sampled gain is eight cycles per call with no page gain.
- Two focused normal-interrupt VICE plans pass four steps, checking nested FFFF/
255 against 62459 and masked FFFF/255 against 125. All 103 module/placement PRGs
and 818 sidecars/disk images remain identical. ZP claims/access sets, software
reservations/high water and hardware peaks remain equal. New stack high water
stays four bytes within its 256-byte source-owned reservation.

Debug host compile medians vary +0.25% branch, -0.15% leaf and +0.36% nested in
ten alternating-order samples. Larger controls use three samples: spreadsheet
-0.98%, game -0.02%; stack controls -0.33% to +0.17%. Raw dispersion remains in
the record; these local host costs are separate from target CPU gains.

Compiler SHA: `526d774ac314b0498c62ec7926fb1e52b93b92cd84149cf380766bf2378a00dc`.
See [the immutable record](optimization/round192-byte-read-parameters.json),
[before](optimization/round192-before.jsonl),
[after](optimization/round192-after.jsonl) and
[implementation](optimization/round192-implementation.patch).
