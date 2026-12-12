# R213: stack register selection and widened byte bias

R212 (`aa1ed075…`) is the frozen baseline. R213 production source is integrated; final audit/install status is recorded in `NEXT_FEATURE_PLAN.md`. Main thread only; no commits/remotes. Existing source/refactor artifacts are unchanged.

## Implementation

`stack_register_packets.zig` selects an actually dead X/Y for bounded literal frame/pointer stores inside an A-save window. It keeps returned A in its actual register and removes the exact old PHA/PLA pair. If the old low-byte NZ refresh is live, ORA0 retains it. A second rule replaces TXA/INY/STA private-arena high-byte staging with INY/STX when the changed A dies before any real/source consumer. All actual writes, their order, frame/capacity/link/overflow state and real calls remain. Unknown source events, opaque/indexed effects inside packets, alternate entries, public/module/placement/image/hardware/arena observers and unproved bindings decline. Source-aware CFG demand and conservative closed rewritten entries prevent proofs from depending on deleted kills.

`stack_byte_bias.zig` replaces zero-high widened-byte addition's high ADC round trip with actual constant X plus low ADC carry. It keeps complete original AX results and original declared widths. High constants0..8 preserve the identity for NMOS decimal mode and invalid low BCD bytes; high9 declines. Live C/V/NZ and Y get real CLC/CLV/ORA0/TAY restores. A worst-case branch cost check declines slower TAY forms; a32-byte resident-image growth cap and image/branch/observer bounds apply. Internal carry labels use a separate namespace and do not perturb while/if label counters. No source/CLI setting is added.

All three rules require a declared private software-stack arena and verified SP/FP bindings. They retain original first-class memory, callconv and zero-page artifacts. Other existing passes already resolve the benchmark arena accesses to absolute RAM; the new work consumes those proofs without assuming names imply ownership.

## Final candidate measurements

Six of24 original profiles change;18 are exact controls, including static counterparts. These are eligible workload gains, not a compiler-wide percentage. All working-RAM, ZP, software-stack reservations/writes and peak hardware-stack budgets remain equal in these six profiles.

| Profile | PRG bytes | Protocol cycles |
|---|---:|---:|
| Stack leaf |253→254|1459815→1416967|
| Stack nested |365→359|3108151→2936951|
| Default-stack leaf |253→254|1459815→1416967|
| Default-stack nested |365→359|3108151→2936951|
| Stack XOR |369→370|2596038→2552428|
| Byte-stack nested |355→353|2801693→2715768|

The leaf/XOR recipes pay one PRG byte for speed. Nested word calls improve about5.5%; leaf about2.9%, XOR about1.7%, byte nested about3.1%. Across these separate images the changes total−11PRG bytes/−557631 protocol cycles.1382 fresh changed-profile calls and all per-case deltas show no regression.78 paired actual opcode/page traces reproduce saved metrics; retained-instruction execution frequencies are exact and retained cycle differences come only from separately reported page placement. Independent A/B/AB/C/full stages retain component and layout interactions; do not infer savings simply by adding opcode counts.

The348-image host corpus has9 changes totaling−32B/−4906cycles, including one new R212 stack fixture and existing mixed/stack argument cases. Source bytes remain unchanged; per-program size growth remains visible. Original R137/prior-round history is audited separately before install.

## Verification and boundaries

* Seven register-packet and five byte-bias unit tests, with a saved failing initial implementation and a focused existing bridge test updated to assert actual Y-based teardown. Its earlier checkpoint still verifies the original PHA/PLA bridge and real calls; nonliteral teardown keeps its spill.
*14 actual backend-selected/independently assembled packet shapes pass15,597,568 native pairs: full low-byte/X grids with16 C/D/I/V settings, every raw P supplement, derived remaining register/four SP contexts. Raw AXYP/SP endpoints, ordered actual operand/frame/pointer writes and live caller stack match. Only the exact old spill pair/free slot and documented free-slot RTS idle read can differ. Peddle direct PLA is checked at instruction boundaries. This is not an all-register/SP Cartesian theorem.
* Six independent original complete-CLI AST/frame inventories, complete type/width/offset/size cross-checks and whole-emission edit/demand certificates. All other source/publications/allocations/capacity/trap/call code is exact. Source CFG/read/kill checks include indexed address registers. Seven corrupt type/frame/public cases reject.
*479232 complete-source native pairs: five word/XOR profiles have all65536 seeds/count1 plus16 edges/all256 counts; byte nested has every seed/sample at count1 plus16 seed/sample edges/all256 counts. Every outside retained instruction, packet envelope and real call/return boundary compares raw CPU; complete actual typed source values/RAM carriers, ordered memory/IO/stack events, mapped allocations/external RAM and live caller stack agree. No CPU is supplied by shadows. Source tests are D-clear; the backend status grid separately covers decimal behavior.
*12 further independent source/native adverse cases include equal-valued wrong-source reads and a real balanced extra PHA/PLA pair. Both runtime mutants keep raw output/endpoint CPU equal but fail ordered events.
* Full prototype and production host233/571/9/109,1468 Zig/14 report/4 protocol tests and74 section fixtures. Final normal-IRQ VICE batch has56 oracle cases/16 steps across six changed stack images and two static counterparts.

VICE uses the original compiled PRG bodies at their original native addresses. A small external machine-code harness at$1000 sets declared SP/FP, supplies seven cases and calls the actual benchmark. Only the four-digit BASIC SYS target changes to start the harness; every original code/data byte is asserted exact. Recompiling a multi-case source main lost existing known-frame facts for nested cases, so that experiment is retained separately and no guard was weakened. VICE is a correctness gate; original profile images supply timing/size measurements.

Removed spill storage is ordinary dead hardware scratch. The source event monitor separately records documented JSR/RTS idle accesses to current free SP without treating that unconsumed byte as a return value. Actual live return bytes, return addresses/SP, all other hardware events, source values and data identities remain checked. No blanket hardware journal suppression or public ABI mask is introduced.

References inspected locally: pinned Oscar64 NativeCodeGenerator.cpp register-reference/call-preservation and store-register selection plus flag-refresh logic; Prog8 12.3.5 AsmOptimizer bytecode explicitly exposes push/pop cleanup, extra-register word-store and Y-modification analysis. No source implementation was copied. Source/JAR hashes and javap output belong in the final record.
