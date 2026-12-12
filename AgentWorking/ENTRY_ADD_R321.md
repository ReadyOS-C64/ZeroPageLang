# R321 • Commute private word additions at function entry

Each row uses the same 224 inputs as [R318](ARGUMENT_COPY_R318.md).
The compiler matches the [R320 trial](optimization/round320-entry-trial.json)
byte for byte. Read the [full record](optimization/round321-entry-add.json)
for per-case deltas, source hashes, placements and controls.

| Workload | Parameters | PRG bytes | Peddle cycles | Fewer cycles | Working RAM | Hardware peak | Software write high water |
|---|---|---:|---:|---:|---:|---:|---:|
| Sum | Static | 298 → 292 | 3,063,712 → 2,807,968 | 8.35% | 21 | 8 | 0 |
| Sum | Stack | 346 → 343 | 3,634,304 → 3,506,432 | 3.52% | 13 | 9 | 14 |
| Expression | Static | 335 → 329 | 4,853,920 → 4,598,176 | 5.27% | 23 | 10 | 0 |
| Expression | Stack | 377 → 374 | 5,360,576 → 5,232,704 | 2.39% | 13 | 10 | 16 |

Each nonempty iteration makes three calls. Removing two absolute
loads per static call saves 24 cycles per iteration. For stack calls
removing one indexed load saves 12. Each row has 208 improvements
and 16 zero-trip ties. Working RAM, stack peaks, the 256-byte stack
reservation and zero-page usage stay fixed. Loaded RAM falls by the
same amount as file size.

## Proof at a private entry

[Oscar64 commutes operations when the accumulator already contains an operand](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L50201-L50210)
and [uses X and Y as sources for similar replacements](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L50282-L50299).
The [ZeroPage pass](../src/codegen/tass64/argument_copy.zig) checks
each incoming direct call against the typed caller and both formal
stores. A static call leaves the right word in A/X. Setting a child
frame pointer can change A, leaving X valid. Each stack call must
have a known frame and top, with both words on the expected page.

Keep every store and JSR. Add the left byte from memory wherever
the right byte is already available. CLC and the low-to-high carry
chain remain in place. ADC is symmetric in the addends even with
decimal correction and incoming carry. The resulting sum, carry,
overflow, sign and zero flags agree. X must be overwritten before
any other use. Bind each new ADC to the original load of the same
byte when rechecking access bounds, layout and page crossings.

The pass handles one eligible entry per image. Exports, modules,
inline assembly, uncertain incoming edges and unproved storage or
frame layouts are excluded. No public ABI change is required.

## Verification

* Across 26 profiles, 832 of 17,086 pairs improve and 16,254 tie.
  In a separate seven-placement sweep per stack workload, seven
  builds improve and seven are byte-identical across 3,136 runs.
* [Native comparison](../scripts/verify_argument_copy.py) with
  `--addition` checks the entry registers, actual read instructions,
  effective addresses, order, typed argument bytes, flags, frame
  contents, stack and timing in 284,544 pairs. This includes 4,608
  decimal-mode pairs. It rejects 32 damaged binaries. The R318 replay
  still passes. The static checker covers another 147,834 pairs.
* All 362 host fixtures and 853 module sidecars remain exact. The
  319 matching R137 sources retain the aggregate reduction of 10,267
  bytes and 136,532 cycles. The 552 production controls, including
  both Spreadsheet builds, and 45 installed images remain exact.
  The six-way division comparison is unchanged.
* Verification covers 1,816 Zig tests, 46 Python tests, the optimization
  report tests, 96 demos, 74 section checks and 234 normal IRQ VICE
  cases over 52 steps.

## Follow-up

The commuted expression leaves X equal to the right high byte even
after the first partial sum is pushed. A [second trial](optimization/round321-expression-probe.py)
deletes the subsequent LDX. The [two measurements](optimization/round321-expression-trial.json)
save three bytes and 12 cycles per iteration each. Check the lifetime
of N/Z and ensure the push cannot overlap either parameter.
