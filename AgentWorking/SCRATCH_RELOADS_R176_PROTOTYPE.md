> Historical staging record: this prototype is now enabled and fully verified.
> See [the completed R176 result](SCRATCH_RELOADS_R176.md). The text below
> preserves the earlier pre-enrollment state and is not the current status.

# R176 scratch reload prototype — not enrolled

`src/codegen/tass64/scratch_reloads.zig` implements a narrowly bounded next pass:
an adjacent compiler-owned ordinary-RAM store followed by a same-register load
of the same resolved byte. Retain the store and allocation; delete the load only
if its N/Z die on every CFG continuation. Query the maximal removed-load set so
one disappearing N/Z kill cannot justify another. Intervening labels, source
events, register changes, unknown storage, indexed operands, ROM/MMIO, physical
stack/image observers and module/fixed placements decline. Exported arbitrary
inputs are eligible because the adjacent store proves the byte independently
of incoming values. No source calling-policy or ABI change is needed.

Eight focused optimization tests pass (nine Zig tests including the temporary
entry module). They cover all three registers, live flags/returns/snapshots,
all-path demand, removal-aware flags, aliases/entries/events, storage ownership,
ROM/MMIO/unknown geometry and code/stack observers.

Actual production-function prototype output, assembled from both frozen R175
public source example images, passes 131,072 fresh paired Peddle cases. Each
image loses exactly the one `LDX zeropage_shift_value+1` following its retained
STX; every other assembly character remains. An independent Python audit proves
the actual map-owned ordinary byte and C/N/Z CFG behavior. Both direct static
kernel entries average 49.5 → 45.5 cycles, with PRGs 124 → 121B / 319 → 316B.
The comparator checks an independent `2 * byte + 1` oracle, AX/Y/P/SP, all hardware
stack bytes and accesses, all ordinary RAM and mapped retained resident cells.

These are direct entries into the same parameter-only static kernel in each
image. They do **not** measure the software-stack bridge, whole main, source
initialization or all corpus programs. The minimal prototype native plan has
no typed-local/internal-call markers. They are required for full enrollment,
using the existing source-role verifier. Do not call these numbers a completed
R176 compiler improvement.

The production pipeline and root test imports are still unchanged, and the
installed compiler is still the fully verified R175
`fa74e60d508b46db6c83152b63afc46e2b5999adc5114aa5a481cda020690196`.
The prototype source/tests, driver, unit output and measurement proof are frozen
under `optimization/round176-prototype-*` and
[the prototype record](optimization/round176-scratch-reloads-prototype.json).

Next enrollment steps:

1. Add an independent exact-deletion/ownership audit to the typed source stream
   normalizer. Keep all source assignments, allocations and calls, and prove
   demanded N/Z rather than simply stripping load lines.
2. Extend the stronger public hardware verifier for moved image addresses. Only
   actual JSR-written return-byte pairs can normalize to their matching call
   event; validate their raw values/addresses, retain last-writer identity, and
   reset identities on PHA/PHP/other writes. Every other hardware byte and access
   stays physically exact. Never introduce a blanket inactive-stack mask. Add
   negative tests for invented return tokens and wrong stack writes.
3. Enroll after R175 shift rewriting, import tests, build and run complete gates.
   Preserve original 14 profiles plus both new public examples, caller-prefix,
   actual-main, exact-fit/overflow and module/placement controls. Recheck branch
   pages: shrinking code can move branches even when the local packet is faster.
4. Freeze full before/after size, performance and memory history with fresh and
   identity-transferred counts distinct; refresh NEXT after the round lands.
