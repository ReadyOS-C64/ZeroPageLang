# R188: readonly private word-parameter coalescing

The primary static leaf benchmark now takes **955,525 aggregate cycles**, down
from1,041,285: **8.24% faster**, with its PRG238→230 bytes and resident working
RAM21→19 bytes. The same source-level parameter-copy technique improves the
original default-entry and expression-chain profiles too. Both calling
conventions remain in the measurements; stack profiles are unchanged.

| Original profile | PRG bytes R187→R188 | Aggregate cycles R187→R188 | Working RAM bytes |
| --- | ---: | ---: | ---: |
| Primary static leaf |238→230|1,041,285→955,525|21→19|
| Default-entry static leaf |212→204|1,160,925→1,075,165|17→15|
| Expression-chain static leaf |246→238|1,105,605→1,019,845|23→21|

Each saves85,760 instruction cycles over10,720 loop iterations. Default-entry
and expression-chain reductions are7.39% and7.76%. Each PRG loses six code bytes
(two absolute STA/STX instructions) and two allocated data bytes. Independent
zero/one/255-count stepping finds no branch or indexed-page timing effect in
any primary/default profile. ZP claims, software reservations/high water and
hardware-stack peaks remain equal. The other11 original profiles and six public
static/stack source controls have identical images. The detailed record retains
all14 original rows, cases and memory categories.

All344 prior corpus programs remain byte/cycle identical. The new paired XOR
control makes345 pairs; it is unchanged too. Its argument/body uses balanced
PHA/PLA, deliberately outside this increment's proof. Eight independently
precomputed assertions cover zero, small and maximal counts and overflow/bit
boundaries; both compilers pass. This control identifies the immediate next
extension without changing the original benchmark sources. The common321
R137–R188 corpus remains-5,486 B/-71,355cy; R188's measured gains belong to the
separate calling profiles. No competitor is rebuilt or ranked this round;
the pinned R185 comparison remains historical evidence.

## Implementation and limits

`readonly_parameter_alias.zig` runs after the final R187 register-copy pass.
The older one-parameter `leaf_coalescing.zig` retains its original gates.
The new mode identifies one complete private inline span, requires source
arithmetic with ordered scalar const bindings and a word return, and checks
static source parameter/local types. It admits private helpers beside an
unrelated explicitly static root, retaining the root and its ABI/frame.

The actual snapshot must be the canonical LDX caller_word+1; LDA caller_word;
STA formal_word; STX formal_word+1. The caller loads and every producer remain.
Every instruction from those loads through inline_end is checked: no alternate
entry, branch, call, stack operation, unknown address or mutation of either
caller byte can intervene. Other argument preparation and the complete helper
body are included. Every global formal reference is accounted for, including
symbolic/numeric aliases, address expressions and indexed bounds. The complete
ordinary-RAM word allocations must be unique and disjoint; no managed parameter
allocation or zero-page claim is remapped. Source bindings remain logical
snapshots even after the caller publishes its next value.

Only the two stores become existing typed virtual-parameter events. Actual
formal reads use the stable caller word. The exact canonical formal label/data
allocation becomes existing elided-parameter metadata plus a readonly-alias
record. No source or scratch control-label sequence changes. Public/exported,
configured callee, module/DLL/placement, code/image and physical-stack observation
boundaries remain guarded. This first mode is all-static, standalone and
straight-line; stack calls and balanced PHA/PLA windows decline.

## Verification

- 1,325 Zig tests and14 report tests pass. Full host:229 language passes,
571 compile failures,9 runtime failures and109 smoke cases. The new XOR control
adds one separately run passing language fixture under each compiler.
- 74 section fixtures pass; focused normal-interrupt VICE leaf test passes both
steps atFFFF/255 with an independent recurrence result.103 module/placement
PRGs and818 loader sidecars/disk artifacts remain identical.
- 208,896 fresh source pairs across the three changed profiles pass independent
integer oracles, raw A/X/Y/P/SP and call/return states, all source assignments/
snapshots and ordinary RAM. The same208,896 pairs run again with every hardware
stack byte and ordered stack-bus event checked; these are repeated domains.
- Unchanged source/protocol oracle transfers are counted separately. Two further
unchanged public controls replay131,072 pairs on the extended strong engine,
including the252-byte exact-fit software-stack prefix; these repeat covered
inputs and do not add optimization coverage or gains.
- 22 false alias premises and eight corrupted runtime read protocols are
rejected; one legal post-inline caller publication is accepted. Six stale
source protocols and an extra PHP/PLP hardware trace reject; eight hardware
identity categories pass.

The first native comparator correctly rejected a real old formal read because
its earlier unread-slot contract prohibited every selected-cell read. The
extension adds **exact actual absolute-read points**, only after independent
source/type/address/stability proof. Both engines check the actual byte against
the most recent logical parameter snapshot at every read, and compare the
ordered read events. Unregistered selected-cell reads still reject. Raw CPU,
source snapshots, ordinary RAM and hardware checks retain their existing
requirements; the verifier does not substitute a broad memory exception.
Test-only read labels assemble byte-identically. Missing old/new read points,
wrong snapshot bytes and wrong source cells fail in both engines.

Debug host compile medians for the small static examples are approximately
+0.24%,+3.51%,+1.20%; larger controls and stack medians are roughly-0.83% to+0.37%.
Alternating orders and raw samples are retained. These local wall times are
separate from target CPU improvements and include ordinary host variance.

Immutable compiler SHA: `ed58f08ea4943971175111c60ed6b562b516a4d6b7f34453ab048e82f87f23fc`.
[Complete record](optimization/round188-readonly-parameter-alias.json),
[before](optimization/round188-before.jsonl),
[after](optimization/round188-after.jsonl),
[implementation](optimization/round188-implementation.patch),
[additional verifier controls](optimization/round188-verifier-controls.json).
All21 source copies and independent verifier scripts are archived alongside it.
