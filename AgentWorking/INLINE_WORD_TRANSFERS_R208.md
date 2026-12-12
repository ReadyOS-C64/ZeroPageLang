# R208: cancel register transfers across a private inline argument

R207 `f2995958…` is the baseline. Verified R208 compiler is `8ad608ff08e270c34aa7638bd8c25263d7803082b34a17a0b6ff8798893fb69f`. The [complete record](optimization/round208-inline-word-transfers.json) retains 6,456 checked hashes, original/prior snapshots, source/code/driver archives and the implementation patch. All 98 preserved first-class source/refactor inputs remain exact. Main thread only.

| Profile | PRG bytes before → after | Protocol cycles before → after | Cycle reduction | Working RAM |
| --- | ---: | ---: | ---: | ---: |
| Primary static leaf | 202 → 199 | 947,425 → 883,105 | 6.789% | 13B, equal |
| Default-static leaf | 197 → 194 | 1,029,585 → 965,265 | 6.247% | 15B, equal |

Each affected iteration saves six cycles; count zero saves none. Both profiles save 64,320 cycles across their 225 protocol calls. They are two variants of the same leaf workload, not two independent algorithm families. All 22 other profiles, including every stack counterpart, remain exact. All 24 profiles remain in the performance/size/memory analysis. After measurements execute 450 changed calls freshly and transfer 5,206 cases through exact unchanged targets; all 5,656 before timings transfer through exact R207 images. Working allocations, source memory regions, timed/lifecycle ZP sets, software written/reserved usage and hardware peaks remain equal.

All 345 corpus programs remain exact; cumulative original 321 identical-input corpus reductions since R137 remain 6,125B/105,112 cycles. R207's preceding size/RAM gains remain independently recorded. No universal percentage or updated competitor ranking follows from these two leaf variants.

## Implementation and ABI distinction

`inline_word_transfers.zig` runs once at the end of the pipeline. An exact private pure inline packet previously moved the incoming high byte from A to X, restored the low byte from Y, published the complete A/X argument, then moved X back to A for a known high-byte-first immediate operation. Keep the actual complete word in Y/A instead. Remove only the first TAX/TYA and the callee TXA; change the two existing argument publications to actual low=Y/high=A. Retain the carry preparation, ADC/SBC, final TAX/TYA and every other instruction.

The final TAX/TYA restores identical raw A/X/Y/P/SP before following code. The source argument remains a complete u16. The one private logical inline entry specifies its actual typed source arguments; it is not an exported physical ABI prescribing transient A/X/flags. Every real call/root boundary, every other logical boundary and all retained code outside the packet retain exact raw CPU checks. No arbitrary register/status masks or CPU inputs from shadows are used.

Eligibility requires a complete two-byte elided original parameter, the last u16 formal, scalar-pure private source function, unique balanced inline site, exact logical caller, no other formal publications or physical references, and an exact straight-line packet with no intervening observer, instruction or label. The existing full layout/private image/hardware observer guard remains. Configured/exported/module/placement roots, mixed stack applications, inline assembly and unknown effects decline. No source syntax, public ABI, zero-page policy or compiler flag changes.

Oscar64's pinned `443e3232…` NativeCodeGenerator.cpp explicitly tracks TAX/TAY positions and joins transfer ranges with register/flag liveness, address-change and volatile guards (`JoinTAXARange` and surrounding code). This informed register transfer cancellation under an observation proof. It is not a claim that Oscar64 uses this exact ZeroPage packet or source metadata. Existing pinned Prog8 12.3.5 operand/assembly-stage references remain retained. No reference implementation was copied into the compiler.

## Verification and scope

- The pipeline source regression fails on R207 and passes on R208. It checks the actual first-class leaf source's complete u16 argument publications and preservation of the real stack call in its counterpart. Four new pass tests cover positive/idempotent/subtraction cases and rejection of wrong source kinds, roots, byte identities, allocation shapes, observers and control gaps.
- Independent full original frontend/loader inventories and exact assembler packet certificates cover both changed profiles. All original data sizes, contents and label offsets within sections remain equal; only three instruction bytes disappear.
- 139,264 fresh paired Peddle source executions cover every 16-bit seed/count one plus 16 edges/all byte counts for each profile. Independent integer outputs, actual complete source argument bytes and all ordered source/effective-data/nonpointer-write/hardware observations agree. Raw CPU agrees at every certified group entry/exit, every outside retained instruction, every physical call/root and every other logical boundary. Source domain is D-clear/four rotating SPs. The sole certified internal inline boundary retains actual complete source values and logical identity rather than a physical register ABI.
- 8,912,896 fresh generated backend pairs exercise ADC/SBC high constants 0/1/129/255. Each family tests every high/low word pair with all 16 C/D/I/V combinations, including invalid BCD, plus every high/status with an invertible low permutation. X is derived and SP rotates; this is not an all-register/status/SP Cartesian grid. Complete actual publications, raw return CPU/SP, hardware events and six-cycle savings agree. These manual packets test arbitrary backend inputs, separately from source integer semantics.
- 17 independent static corruptions, four runtime controls and eight backend controls reject. They include wrong formal identity with equal-valued bits, wrong real carriers, an incomplete word and extra actual PHA/PLA despite equal numerical result and raw CPU. Positive engines/images remain unchanged.
- 22 independent opcode/page traces and every changed protocol case attribute exactly six cycles per loop iteration to the three removed transfers. All retained opcode counts, branch/indexed page costs and hardware-opcode counts agree.
- 1,420 Zig tests, 14 report tests, four protocol tests, 74 section/assembler fixtures and the full host suite pass. All 103 module/placement PRGs and 818 module/disk sidecars remain exact. 369 exact prototype/production PRG/ASM/label/map bindings cover all 24 profiles and 345 corpus images.
- VICE passes 15 word oracle cases/six steps for primary static, default-static and actual stack leaf sources, with normal interrupts enabled. Both static variants save three bytes; the stack control remains exact.

The pinned Peddle PLA callback limit remains. No transistor/bus equivalence, broad pointer theorem or public ABI relaxation is claimed. No commit/reset/worktree/remote action occurred.

## Next measured target

A fresh census finds five profiles with two redundant loads immediately before a complete readonly aliased word argument is published, followed by LDX/LDA that kill those register values. The old formal already names stable caller RAM. A dedicated complete actual-RAM source publication and bounded producer-liveness proof could save six bytes/eight cycles per hit in those profiles. This is unimplemented. The immediate-LDX/TYA transfer variant has zero matches in the current matrix; do not prioritize it on speculation. See [next plan](NEXT_FEATURE_PLAN.md).
