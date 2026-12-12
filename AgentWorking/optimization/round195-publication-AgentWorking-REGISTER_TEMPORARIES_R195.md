# Round195: register allocation for short arithmetic temporaries

The late backend can keep a saved low byte in Y while computing the high byte,
replacing PHA/PLA with TAY/TYA. Each eligible packet saves three cycles and one
temporary hardware-stack byte, with identical instruction widths.

| Same-source benchmark | PRG bytes | Aggregate Peddle cycles | Fewer cycles | Additional hardware-stack peak |
|---|---:|---:|---:|---:|
| Masked static | 282→282 | 1,328,105→1,263,785 | 4.843% | 7→6 B |
| Masked stack | 317→317 | 1,570,695→1,570,695 | 0% | 8→8 B |
| Retained stack XOR | 393→393 | 2,634,171→2,601,438 | 1.243% | 11→10 B |
| Direct static XOR | 269→269 | 1,252,635→1,154,436 | 7.839% | 7→6 B |
| Addition static | 281→281 | 1,381,705→1,285,225 | 6.983% | 7→6 B |

The original fourteen calling profiles and retained static XOR remain identical.
All twenty private profiles stay in the analysis. The matched masked pair still
contributes 450 sampled calls per compiler; both parameter conventions remain
visible, including the unchanged stack variant. Its high-byte software-frame
accesses need Y, so those packets cannot borrow it.

Resident working RAM, ZP use, software-stack written high-water and reserved
capacity stay equal. A lower hardware peak does not free a static or heap
allocation or shrink the reserved hardware page. The masked examples retain
26/24 B of working RAM; masked stack retains its 4 B written high-water inside
the 256 B reservation.

Every one of the 345 corpus images retains its PRG size. One mixed
stack-to-static bridge fixture saves six cycles through two eligible packets.
Complete instruction traces explain those cycles and every benchmark gain;
branch/indexed page effects contribute zero. Common 321 exact-input R137–195
totals are -5,789 bytes / -76,751 cycles. There is no new code/data size saving
this round and no broad application speedup claim.

The proof is local and interprocedural. The packet has no Y consumer, call,
label or source event inside it. Its first high-byte load/transfer overwrites
TAY's NZ before any flag reader, and TYA restores A/NZ exactly. Y must then be
unused until a real overwrite, or at a private return whose every actual caller
is proved safe. A least fixed point establishes those return facts. Read-free
cycles can close liveness, while every exit, read, join and unknown boundary is
still visited. Legacy value-removal queries keep their original cycle rule.

Explicit static/stack policies remain retention and ABI roots. They do not make
private caller-clobbered Y a declared return value. Public/module/placement,
image and hardware-observer guards remain in force. No source setting, function
signature, parameter width or allocation changes.

The stronger source verifier permits Y to differ only at individually bound
private RTS PCs with the independent all-caller proof. It keeps entry Y,
root/final Y, raw A/X/P/SP, every source Y event, complete logical words and read
points exact. New TAY definitions dominate the new TYA reads. Corrupting even a
physically unread formal high byte still fails. Existing exact hardware-cell
lifetime certificates remain; arbitrary register or hardware-page masking is
not used. Source and integer oracles remain separate from those certificates.

NMOS decimal ADC/SBC can leave NZ describing an intermediate A. The prior
temporary-pop pass now retains ORA #0 when adjusted-result NZ is live, rather
than inferring it from ADC/SBC alone. A genuine later NZ kill still allows
removal. The new all-status fixtures include a real flag consumer. Ordinary
source arithmetic proof domains remain D-clear; no saved source image grows.

Verification passed:

- 1,358 Zig tests, 14 report tests and 183 targeted tests.
- Full host suite: 230 language passes, 571 expected compile failures, nine
  expected runtime failures and 109 smoke cases; 74 section-marker checks.
- Six retained/masked source domains, freshly executed over 417,792 pairs:
  278,528 changed and 139,264 unchanged. Each covers every word seed/count one,
  plus sixteen edge seeds/all byte counts in four rotating SP contexts.
- 11,755,520 primitive pairs across twenty families. Each family covers every
  byte pair at eight flag edges plus 256 value samples at each other status,
  with four rotating SP contexts including wrap. This is not a full Cartesian
  product claim. Endpoint CPU, saved A/NZ, stack balance, actual hardware
  lifetimes and exact cycle savings are checked.
- Sixteen independent certificate negatives/five positive controls, and four
  runtime negatives, including missing return-Y/lifetime permissions, a corrupt
  full high snapshot and real extra PHP/PLP preserving raw CPU.
- Sixty benchmark traces and one complete changed-corpus trace.
- Four VICE steps across masked static and stack XOR, with normal interrupts
  and independent expected integer/XOR results.
- 103 module/placement PRGs and 818 module/disk sidecars remain identical.

Pinned Peddle still omits PLA's dummy-read callback. Its actual pop and all
exposed callbacks are checked; the missing physical bus cycle is outside the
claim. Vendored emulator code is unchanged.

Indicative Debug host compile medians rise about 0.3–0.5% for small static
examples and 2.1–3.5% for stack controls; the spreadsheet is effectively flat
(-0.06%). Alternating raw samples and the executed driver are retained. A copied
R193 setup-description sentence was corrected while preserving raw evidence;
background load was uncontrolled.

The measured R194 baseline is
`28e91d6d80e5bfb490c59723c0c2a55726ac6394be4a8560386363533ce8a2a6`.
The measured and installed R195 compiler is
`1b969792ceeb7bf97f1c767807ce6865fa886dfeb4c84ff494e7fed5bada8aa8`.
All sources are identical across those compiler comparisons. No competitor
re-ranking is claimed; this extends the existing Oscar64/Prog8-inspired temporary
and value-forwarding work with precise ZeroPage source/caller proofs.

The next measured target is known-byte propagation, such as retaining the
actual read in `LDA #0; ORA counter` while dropping its literal producer. Private
unused high-byte allocation is a separate larger RAM/size candidate requiring
per-byte source/storage proofs.

Immutable evidence:
[record](optimization/round195-register-temporaries.json),
[comparison](optimization/round195-comparison.md),
[patch](optimization/round195-implementation.patch),
[before](optimization/round195-before.jsonl),
[after](optimization/round195-after.jsonl),
[final audit](optimization/round195-final-audit.json).
