# Round194: dead hardware temporaries

The backend removes closed balanced compiler temporary saves and neutral
high-byte register round trips. Both calling conventions improve on identical
sources compared with R193.

| Profile | PRG bytes | Aggregate Peddle cycles | Fewer cycles | Working RAM |
|---|---:|---:|---:|---:|
| Masked static | 292→282 | 1,617,545→1,328,105 | 17.894% | 26→26 B |
| Masked stack | 327→317 | 1,860,135→1,570,695 | 15.560% | 24→24 B |

Both save10 bytes and27 cycles per workload call. The other18 private profiles
remain identical: original/default/expression14 and retained parameter4.
Each compiler still measures450 sampled calls across the matched masked pair.
All20 private profiles remain in the analysis.

Six of345 corpus programs improve by24 code bytes and147 measured cycles:
three Oscar64-derived odd-constant multiplication configurations, two REU
materialization fixtures and an operator-precedence fixture. Complete traces
explain all147 cycles through actual deleted instructions, with zero branch or
indexed page contribution. Common321 exact-input R137–194 totals are
-5,789 bytes / -76,745 cycles.

No data allocation, software frame, ZP reservation or measured peak shrinks.
Masked stack still has a4-byte software-stack written high-water mark inside
its256-byte configured arena. Eliminating individual pushes does not guarantee
a lower program peak. Working RAM, written high-water and capacity stay distinct.

The pass accepts one-entry PHA/PLA packets with a register-only A-preserving
body or an exact neutral X/Y round trip. Labels, branches, calls, memory accesses,
SP observers and logical source events stop a packet. Existing image/private
frame, hardware observer, exported function, module and placement guards remain.
Every source publication, full word snapshot, store and allocation survives.

PLA sets NZ from A. If that flag result is live and not already available, the
pass replaces the pair with `ORA #0`: no size growth and five cycles saved.
All removed kills are closed before reverse liveness queries. A regression
covers consecutive saves, preventing one deleted pop from supplying another
deleted pop's flag fact. This fix changes the synthetic counterexample;
all365 saved target assemblies match the initial measured compiler exactly.

The hardware ABI already permits removing private compiler temporaries and
gives inactive bytes no stable content guarantee. The new strict proof engine
therefore tracks exact certified lifetimes rather than ignoring the hardware
page. Independently annotated, byte-identical assemblies bind old push/pop PCs
and the new logical endpoint. Each old packet must actually save and restore
the expected A at the expected SP/address. Only its free cell may differ after
the matched pop; a real write revokes that permission. A real stale read rejects.
All active bytes, other hardware events, source snapshots, raw call/return CPU,
ports, ordinary RAM and existing JSR return identities remain checked.

JSR/RTS/PLP perform known dummy reads at current free SP. Only the unused value
of those certified free-cell reads is normalized; the event and address remain.
Pinned Peddle exposes these reads but omits PLA's dummy-read callback. The actual
pop and flags are checked; verification does not claim that missing bus cycle.
Vendored Peddle code is unchanged.

Verification passed:

- 1,351 Zig tests and14 report tests;168 targeted module tests before removal
  of redundant discovery metadata, followed by the final full suite.
- Full host230 language passes/571 compile failures/9 runtime failures/109
  smoke;74 section-marker checks.
- 139,264 fresh source/oracle pairs plus139,264 additional strict hardware
  lifetime repeats, covering every word seed/count1 and16 edge seeds/all byte
  counts in four rotating SP contexts.
- 2,621,440 primitive pairs: every byte/status combination in each of four SP
  contexts, including wrap. Independent register/NZ/C oracle and hardware
  lifetime checks include the consecutive-kill regression.
- 23 independent certificate negatives/10 actual positive families;9 runtime
  lifetime negatives, including actual extra PHP/PLP preserving raw CPU.
- 60 benchmark and6 complete changed-corpus instruction traces.
- Four VICE steps across both masked conventions, with normal interrupts and
  an independent integer recurrence checking initialized FFFF/255 inputs.
- 103 module/placement PRGs and818 module/disk sidecars remain identical.

Compiler hashes:

- R193 measured baseline:
  `b68a3b410ee95944deae6a8cd1487c71bc2372d9c8677619815e64ccd84f984a`.
- Initial R194 measured checkpoint:
  `28e91d6d80e5bfb490c59723c0c2a55726ac6394be4a8560386363533ce8a2a6`.
- Final R194 after the removed-kill fix:
  `d6a18aa4a52c025de23ba31653b3556c4823fe97575ef6a602031417c9b489d2`.

The final executable reproduces every345 corpus and20 benchmark assembly
exactly. The synthetic regression runs on final production code; VICE uses
the final executable. Measurements retain their real checkpoint ID. Target
cycles exclude intercepted hooks and VIC/CIA/ROM timing. Host compilation
latency was not remeasured this round. No competitor ranking is claimed.

The temporary/value-forwarding techniques follow lessons from Oscar64 and
Prog8. The next costed target is replacing selected arithmetic hardware saves
with short Y-register loans where source-aware liveness proves Y dead.

Immutable evidence:
[record](optimization/round194-dead-hardware-temporaries.json),
[comparison](optimization/round194-comparison.md),
[patch](optimization/round194-implementation.patch),
[before](optimization/round194-before.jsonl),
[after](optimization/round194-after.jsonl),
[final audit](optimization/round194-final-audit.json).
