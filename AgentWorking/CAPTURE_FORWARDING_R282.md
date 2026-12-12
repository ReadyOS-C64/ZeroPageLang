# R282 · Forwarding a loop capture into its byte argument

Against [R281](BINARY_STRIDE_R281.md) at `5080a51`, both Tic-Tac-Toe
games save **324 cycles per redraw**, including the initial board. No
application, compiler options, public entry or ABI changed.

| Peddle domain | Pairs per program | Original cycles before → after | Reduction | Idiomatic cycles before → after | Reduction |
|---|---:|---:|---:|---:|---:|
| Board renderer | 4,608 | 76,239,764 → 74,746,772 | 1.96% | 76,861,844 → 75,368,852 | 1.94% |
| Startup to input | 32 | 794,592 → 784,224 | 1.30% | 791,552 → 781,184 | 1.31% |
| Keyboard and gameplay | 272 | 19,611,387 → 19,365,471 | 1.25% | 19,538,182 → 19,292,266 | 1.26% |
| Direct cell | 81,920 | 165,645,648 → 162,696,528 | 1.78% | 165,973,328 → 163,024,208 | 1.78% |
| Direct helpers | 741,347 | 56,341,651 unchanged | 0% | 56,435,554 unchanged | 0% |

Since R278 the combined changes save 1,014 cycles per board, 5.88% and
5.84% respectively, and 67 loaded bytes per game. The current original
is 7,451 PRG bytes, 7,449 loaded bytes and 243 static frame bytes. The
idiomatic program is 7,610 PRG bytes, 7,608 loaded bytes and 231 static
frame bytes. Both retain 18 scratch bytes, one runtime data byte and
the same hardware stack peaks. Keyboard timings use deterministic GETIN
input. These measurements compare unchanged ZeroPage programs against
their previous compiler builds.

## Implementation

Oscar64's [native value forwarding](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L3921)
checks register values and flag demand when removing loads. ZeroPage
applies that principle after the private word recurrence has been proved
and replayed. A store into the caller's capture leaves its value in A.
The next load simply reads back that byte for a second store to the
helper's argument. The first instruction of the inlined guard overwrites
N/Z before either flag can be read. This holds in both arithmetic modes.

Keep the two real stores, all source notes and the separate subsequent
load for the predicate. Require exact adjacent instructions with only
known retired-argument comments or blank lines in between. Keep the
original replay checks on object ownership, source and native control,
address exposure and aliasing. A changed capture, observer, label or
other intervening instruction disqualifies the forwarding.

Each absolute load costs four cycles. The games process nine pixels
in each of nine cells. Three unused bytes after the first unconditional
jump absorb the change to keep the seed, decimal JSR and continuation
at their original addresses. Only two private labels move. The two
affected relative branches are reassembled against their original targets.
The section maps are identical. Both PRGs exactly match the saved
[R281 assembly experiment](optimization/round281-capture-probe.json).

## Verification

The [machine record](optimization/round282-capture-forwarding.json)
contains the PRG and compiler fingerprints, case and cycle totals,
stack and RAM figures and VICE evidence. The
[replay](../docs/testing.md#replaying-the-r282-loop-capture-differential)
first reconstructs the expected PRGs. At the real loop entry it checks
both writes in order, the single removed read and the physical CPU state
after the common immediate load. It compares all remaining instructions
at their corresponding addresses, including the shifted branches, real
return bytes, IO effects and source boundaries.

Both fresh runs passed 1,656,358 application pairs, with no regression.
Each game executed 1,174,599 forwarded captures, including 368,640 in
decimal mode. The additional grid covered all 256 captured values under
64 flag combinations at both game addresses. The verifier rejected all
16 damaged instruction streams. All 14,708 cases across the eight static
and stack pairs tied on cycles, PRG, working RAM and hardware peak.

Only the games changed across the 41 survey inputs and 552 production
images. The same two games were the only changes among 362 host inputs.
All 356 timed fixtures and 853 module sidecars tied. For the 319 common
R137 sources, the development line remains down 7,067 PRG bytes and
130,532 host cycles, including provisional R274 work.

All 1,756 Zig tests passed under ReleaseSafe. Host coverage included 247
language successes, 571 expected compile failures, nine expected runtime
failures and 109 smoke tests. The 96 small demos, 74 section fixtures,
both spreadsheet builds, 30 Python tests and five report steps passed.
The two games passed 23 interactive VICE steps each without degradation.
The installed compiler reproduced all 45 selected PRGs, assembly files,
labels and normalized maps.

## Next experiments

The [shorter guard trial](optimization/round282-guard-probe.json) uses
the difference in carry after adding one to $99 in binary and decimal
modes. The binary path enters with carry clear and can also omit the
stride CLC. The decimal path restores A to $10 before the same JSR.
The temporary assemblies saved another 306 cycles to first input in
each game across 32 binary status inputs, with 16 C-clear decimal entry
states matching at the JSR per program. This trial is excluded from
the compiler figures and still needs complete execution checks.

Two [startup assembly experiments](optimization/round282-initialization-probes.json)
saved a full page each. Both removed 78 redundant loads or transfers
(136 bytes) and 19 duplicate pairs of private scratch stores (114 bytes).
A short indexed clearing loop recovered the last six bytes and saved 275
startup cycles. A better alternative used TXA for a known zero and five
immediate loads of previously initialized fields. It saved 318 cycles
while retaining all application stores in order. For each variant all
32 binary entry states matched the startup observations, with all 579
or 607 downstream labels exactly one page earlier. This preserves the
low byte of each address, but relocates active return payloads, pointer
values and writable storage. Prove the relocation and memory boundaries
before counting either result. Both trials are excluded above.
